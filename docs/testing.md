# Testing

## What runs, and where

| Suite | Command | Needs | Proves |
|---|---|---|---|
| Lint | `make lint` | Python venv | ansible-lint (production profile), yamllint, actionlint, shellcheck |
| Syntax | `make check-syntax` | Python venv | Every playbook parses |
| Unit | `make test-unit` | pytest | `scripts/patch-summary` exit codes and output |
| Containers | `make test-containers` | Docker | A real rollout on Ubuntu 24.04, Debian 12, Rocky 9 and Amazon Linux 2023 |

CI runs all four on every pull request. None of them needs cloud
credentials.

## The container suite

`tests/containers/run.sh` starts five throwaway containers and connects
to them with `community.docker.docker`, then:

1. **Check.** Runs `check.yml`. Every host reports `status: check`, no
   package changed, and the pending list matches its count.
2. **Rollout.** Runs `patch.yml` with batches `[1, 4]`. Every host that
   had pending updates changed packages, nothing is left pending, the
   report's package list matches its count, and the host with
   `/etc/patch-rollouts/skip` was skipped and left alone.
3. **Halt.** Runs `patch.yml` again with a health command that always
   fails. The canary patches, fails its health check, and is reported
   `failed` at "Wait for the health command". No other host gets a
   report, which proves the second batch never started. `patch-summary`
   exits 1.

It patches against live distribution mirrors, so a mirror outage fails
the job. Re-run before debugging.

## What it does not prove

- **Reboots.** Containers cannot reboot, so the suite runs with
  `patch_reboot_policy: never` and asserts that a needed reboot is
  reported as pending. Before a release that changes reboot behaviour,
  run against a real VM per distribution:

  ```sh
  make patch INVENTORY=inventories/local/hosts.yml LIMIT=test-vms
  ```

- **systemd service checks.** The containers have no systemd, so
  `patch_required_services` is exercised only on real hosts.
- **Hooks.** The ALB hooks call AWS; they are linted but not run in CI.
