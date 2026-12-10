# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-10

Initial release.

### Added

- `patch.yml`: a rolling patch in batches (`[1, "25%", "100%"]` by
  default), canary first, stopping at the first failed host
  (`max_fail_percentage: 0`).
- `check.yml`: pending updates and reboot status per host, installing
  nothing.
- `patch_facts` role: pending updates for apt and dnf, optional
  security-only scope, reboot detection (`dnf needs-restarting -r`,
  `/var/run/reboot-required`) and a package snapshot.
- `patch_precheck` role: a skip marker, free space on `/` and `/var`,
  required services and a health check before anything changes.
- `patch_apply` role: apt (`safe` or `dist`) and dnf upgrades, excludes
  (dnf `--exclude`, temporary dpkg holds on apt), reboot policy
  `if_needed`, `always` or `never`.
- `patch_verify` role: services, health URL and health command with
  retries, an optional soak and re-check, restore and post hooks.
- `patch_report` role: one JSON report per host, written on failure too.
- `scripts/patch-summary`: a run summary as a table or JSON, with exit
  codes for failed, missing and reboot-pending hosts.
- Hook examples: ALB/NLB deregister and register, systemd worker drain
  and start.
- Inventories: a static example and an EC2 dynamic inventory over SSM.
- Tests: real rollouts against Ubuntu 24.04, Debian 12, Rocky 9 and
  Amazon Linux 2023 containers, including a canary that fails and stops
  the rollout; unit tests for `patch-summary`.
- CI: syntax check, ansible-lint (production profile), yamllint,
  actionlint, shellcheck, unit tests, the container rollout, and a Trivy
  secret scan.
