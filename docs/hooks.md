# Hooks

Three optional task files, set per group or host:

| Variable | Runs | Typical use |
|---|---|---|
| `patch_pre_hook` | after pre-checks, before patching | Drain: deregister from a load balancer, stop a worker |
| `patch_restore_hook` | after patching and any reboot, before health checks | Start what the pre hook stopped |
| `patch_post_hook` | after the host passed its health checks | Put it back: register with the load balancer |

Paths are relative to the repository root, or absolute. A hook is a plain
Ansible task file (a list of tasks), included with `include_tasks`. It
sees every variable the host has.

If a hook fails, the host fails, its report says which hook task failed,
and the rollout stops like any other failure. A host that fails after the
pre hook but before the post hook stays drained. That is deliberate:
better out of the pool than serving errors.

## Load balancer (ALB or NLB)

`hooks/examples/alb-deregister.yml` and `alb-register.yml` call the AWS
CLI on the controller.

```yaml
# group_vars/web.yml
patch_pre_hook: hooks/examples/alb-deregister.yml
patch_post_hook: hooks/examples/alb-register.yml
patch_alb_target_group_arns:
  - arn:aws:elasticloadbalancing:eu-west-1:111122223333:targetgroup/web/0123456789abcdef
patch_alb_instance_id: "{{ instance_id }}"   # set by the aws_ec2 inventory
```

The controller's credentials need:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DrainAndRestore",
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:DeregisterTargets",
        "elasticloadbalancing:RegisterTargets"
      ],
      "Resource": "arn:aws:elasticloadbalancing:eu-west-1:111122223333:targetgroup/web/*"
    },
    {
      "Sid": "WaitForHealth",
      "Effect": "Allow",
      "Action": "elasticloadbalancing:DescribeTargetHealth",
      "Resource": "*"
    }
  ]
}
```

`DescribeTargetHealth` does not support resource-level permissions, hence
the `*`.

Deregistration waits for the target group's deregistration delay (300
seconds by default). Lower it on the target group if your requests are
short; this kit does not change it.

With the canary at 1 host and a 4-host pool, you lose 25% of capacity
while it patches. Make sure the rest can carry the load, or add a host
first.

## Queue workers

```yaml
# group_vars/workers.yml
patch_required_services: [app-worker]
patch_pre_hook: hooks/examples/systemd-drain.yml
patch_restore_hook: hooks/examples/systemd-start.yml
patch_drain_unit: app-worker
patch_drain_timeout: 600
```

The drain hook stops the unit and waits up to `patch_drain_timeout`
seconds. That only drains if the worker finishes its current job on
SIGTERM, and if the unit's `TimeoutStopSec` is long enough; otherwise
systemd kills it mid-job. Check both before relying on it.

## Writing your own

Keep hooks idempotent: a re-run after a failure runs them again. Use
`delegate_to: localhost` and `become: false` for anything that should run
on the controller with its credentials. Do not put secrets in hook files;
use Ansible Vault or your cloud's credential chain.
