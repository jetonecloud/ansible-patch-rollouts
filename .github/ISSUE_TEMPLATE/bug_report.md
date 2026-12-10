---
name: Bug report
about: Something does not work as documented
title: ""
labels: bug
assignees: ""
---

## What happened

<!-- Include the failing task name and its error, and the host's JSON
report from reports/<run_id>/ if there is one. Redact host names. -->

## What you expected

## Which part

- [ ] `patch.yml` / batching and halting
- [ ] `check.yml`
- [ ] `patch_facts` (pending updates, reboot detection)
- [ ] `patch_apply` (apt / dnf, excludes, reboot)
- [ ] `patch_verify` (health checks, hooks)
- [ ] `patch_report` / `scripts/patch-summary`
- [ ] Hook examples or inventories
- [ ] Documentation
- [ ] CI

## Environment

- ansible-core version:
- Controller OS:
- Target distribution and version:
- Connection (ssh, aws_ssm, other):

## Checked already

- [ ] This is not one of the documented limitations in
      [`docs/limitations.md`](../../docs/limitations.md)
