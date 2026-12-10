# ansible-patch-rollouts

Ansible playbooks that patch a Linux fleet the way you would by hand on a
good day: one canary host first, then batches, each host health-checked
before the next batch starts, rebooted only when the OS says it needs it.
The first host that does not come back healthy stops the rollout.

Works on apt and dnf hosts: Ubuntu, Debian, RHEL/Rocky/Alma 8 and 9, Amazon
Linux 2023. Over SSH, or over SSM Session Manager with no inbound ports.

Every host gets a JSON record of what changed, whether it rebooted, and
how it ended. `scripts/patch-summary` turns a run into a table and an exit
code you can alert on.

## What this is not

- **Not a scheduler.** It runs when you run it: by hand, from cron, from a
  CI job. Pick the window yourself.
- **Not a vulnerability scanner.** "Security" scope means what your
  distribution marks as a security update, nothing more. It does not know
  about CVEs in software you installed outside the package manager.
- **Not for containers or Kubernetes nodes you should replace instead.**
  If your hosts come from an AMI or an autoscaling group, rebuild the image
  and roll the group. Patch in place only what you cannot replace.
- **Not a rollback tool.** apt and dnf cannot reliably undo an upgrade.
  The canary and the halt are how this kit limits damage. Snapshots before
  patching are on you (see [`docs/limitations.md`](docs/limitations.md)).

## Know this first

**Halting stops the next batch, not the current one.** Ansible patches a
whole batch in parallel. If the batch is 25% of your fleet and the patch
breaks your app, 25% of your fleet is broken before the rollout stops.
Keep the canary at 1 and the early batches small. See
[`docs/design.md`](docs/design.md).

## Getting started

You need ansible-core 2.16+ on the machine that runs the playbooks, and
Python 3 plus sudo on every host.

```sh
git clone https://github.com/jetonecloud/ansible-patch-rollouts.git
cd ansible-patch-rollouts
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt

# 1. Describe your fleet (inventories/local/ is git-ignored)
cp -r inventories/example inventories/local
$EDITOR inventories/local/hosts.yml inventories/local/group_vars/*.yml

# 2. See what would change. Installs nothing, reboots nothing.
make check INVENTORY=inventories/local/hosts.yml

# 3. Patch one tier, canary first
make patch INVENTORY=inventories/local/hosts.yml LIMIT=workers

# 4. Read the result
scripts/patch-summary reports/<run_id>
```

On EC2 with SSM instead of SSH, use
[`inventories/aws-ec2/`](inventories/aws-ec2/aws_ec2.yml) and run
`make init` first to install `amazon.aws`.

## How a rollout runs

For each batch (default `[1, "25%", "100%"]`), on every host in it:

1. **Pre-check.** Skip the host if `/etc/patch-rollouts/skip` exists. Fail
   it, before changing anything, if `/` or `/var` is short on space, a
   required service is not running, or the health check already fails.
2. **Pre hook.** Your task file, e.g. take the host out of the load
   balancer ([`hooks/examples/`](hooks/examples/)).
3. **Patch.** `apt upgrade` or `dnf upgrade`, optionally security-only,
   with your excludes held back.
4. **Reboot** if `dnf needs-restarting -r` or `/var/run/reboot-required`
   says so (policy: `if_needed`, `always` or `never`).
5. **Restore hook**, then **health checks** with retries: services running,
   health URL answers, health command exits 0. Optional soak and re-check.
6. **Post hook.** E.g. put the host back in the load balancer.
7. **Report.** `reports/<run_id>/<host>.json`, written on success *and*
   on failure.

A failed host fails the batch. With `patch_max_fail_percentage: 0` (the
default) no further batch starts.

## Settings

Batch settings are read before any host is contacted, so set them in
[`playbooks/vars/rollout.yml`](playbooks/vars/rollout.yml) or with `-e`,
not in inventory:

| Variable | Default | What it does |
|---|---|---|
| `patch_serial` | `[1, "25%", "100%"]` | Batch sizes. The first is the canary. The last repeats. |
| `patch_max_fail_percentage` | `0` | Share of a batch that may fail before the rollout stops. |
| `patch_target` | `patch_targets` | Inventory group or pattern to patch. Narrow with `--limit`. |
| `patch_order` | `inventory` | `inventory`, `sorted`, `reverse_inventory`, `reverse_sorted`, `shuffle`. |

Per-host settings go in inventory `group_vars` or `host_vars`:

| Variable | Default | What it does |
|---|---|---|
| `patch_scope` | `all` | `all`, or `security` for security advisories only. |
| `patch_exclude` | `[]` | Packages never upgraded. Globs on dnf; exact names on apt. |
| `patch_reboot_policy` | `if_needed` | `if_needed`, `always` (after any change) or `never` (report as pending). |
| `patch_reboot_timeout` | `900` | Seconds to wait for a host to come back. |
| `patch_apt_upgrade` | `safe` | `safe` never removes packages; `dist` may. |
| `patch_min_free_mb` | `1024` | Free space needed on `/` and `/var`. |
| `patch_required_services` | `[]` | systemd units that must be running before and after. |
| `patch_health_url` | `""` | URL fetched from the host itself; must return `patch_health_status`. |
| `patch_health_status` | `[200]` | Accepted HTTP status codes. |
| `patch_health_command` | `""` | Command run on the host; must exit 0. |
| `patch_health_retries` / `patch_health_delay` | `30` / `10` | How long a host gets to become healthy (5 minutes by default). |
| `patch_require_healthy_before` | `true` | Refuse to patch a host whose health check already fails. |
| `patch_soak_seconds` | `0` | Wait this long after a batch is healthy, then check again. |
| `patch_pre_hook` / `patch_restore_hook` / `patch_post_hook` | `""` | Task files run before patching, after patching, and once healthy. See [`docs/hooks.md`](docs/hooks.md). |
| `patch_skip_marker` | `/etc/patch-rollouts/skip` | A host with this file is skipped. |
| `patch_install_helpers` | `true` | Install `dnf-plugins-core` (and `unattended-upgrades` for security scope on apt). |
| `patch_lock_timeout` | `300` | Seconds to wait for another apt/dnf run to finish. |
| `patch_refresh_cache` | `true` | Refresh package metadata first. `false` makes `check.yml` strictly read-only. |
| `patch_report_dir` | `reports/` | Where reports go, on the controller. |
| `patch_run_id` | UTC date | Folder name for a run. `make patch` sets a timestamp. |

## The report

```json
{
  "host": "web-2.internal.example.com",
  "status": "ok",
  "pending_before": 11,
  "pending_after": 0,
  "changed_count": 11,
  "changed_packages": [{"name": "openssl", "from": "3.0.13-0ubuntu3.4", "to": "3.0.13-0ubuntu3.5"}],
  "reboot_required": true,
  "rebooted": true,
  "reboot_pending": false,
  "kernel_before": "6.8.0-45-generic",
  "kernel_after": "6.8.0-49-generic",
  "failed_task": null,
  "error": null
}
```

`status` is `ok`, `skipped`, `failed` or `check`. Reports hold host names
and package versions: `reports/` is git-ignored, keep it that way.

```sh
scripts/patch-summary reports/20261210T090000Z                         # table
scripts/patch-summary reports/20261210T090000Z --json                  # for tooling
scripts/patch-summary reports/20261210T090000Z --expect fleet.txt      # a host with no report counts as failed
scripts/patch-summary reports/20261210T090000Z --fail-on-reboot-pending
```

Exit codes: `0` all good, `1` a host failed or is missing, `2` bad input,
`3` a reboot is still pending (only with the flag).

## What's inside

| Path | What it is |
|---|---|
| `playbooks/patch.yml` | The rollout. |
| `playbooks/check.yml` | Read-only: pending updates and reboot status. |
| `roles/patch_facts` | Pending updates, reboot detection, package snapshot. Read-only. |
| `roles/patch_precheck` | Skip marker, disk, services, health before touching anything. |
| `roles/patch_apply` | apt/dnf upgrade, excludes, reboot decision. |
| `roles/patch_verify` | Health checks with retries, soak, hooks. |
| `roles/patch_report` | Per-host JSON report. |
| `hooks/examples/` | ALB deregister/register, systemd worker drain/start. |
| `inventories/` | A static example and an EC2 + SSM dynamic inventory. |
| `scripts/patch-summary` | Run summary and exit code. No dependencies beyond Python 3. |
| `tests/` | Real rollouts against Ubuntu, Debian, Rocky and AL2023 containers; unit tests. |

## Cost

Nothing to run. On EC2 with SSM, the `aws_ssm` connection moves files
through an S3 bucket you own; that is cents a month. The real cost is
maintenance windows: a rollout of `N` hosts with reboots takes roughly
`batches × (patch time + reboot + health wait)`.

## Docs

- [`docs/design.md`](docs/design.md): how it works and why
- [`docs/hooks.md`](docs/hooks.md): load balancer draining, workers, writing your own hooks
- [`docs/limitations.md`](docs/limitations.md): what it cannot do, with workarounds
- [`docs/testing.md`](docs/testing.md): what the tests prove and what they do not

## More

[CONTRIBUTING.md](CONTRIBUTING.md) · [SECURITY.md](SECURITY.md) ·
[CHANGELOG.md](CHANGELOG.md) · Apache-2.0, see [LICENSE](LICENSE).

Maintained by [Jet1](https://jetonecloud.com), a managed DevOps team.
[Book a 20-minute call](https://jetonecloud.com/book).
