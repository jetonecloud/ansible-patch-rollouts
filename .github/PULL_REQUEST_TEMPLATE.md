## What this changes

<!-- One or two sentences. The "why" matters more than the "what". -->

## Why

<!-- For apt, dnf or reboot behaviour, link the distribution or Ansible
documentation page. -->

## Checklist

- [ ] Nothing loosened by default (canary first, max_fail_percentage 0,
      reboot only if needed, unhealthy hosts are not patched)
- [ ] Works on both apt and dnf hosts, or says clearly where it does not
- [ ] New variables have a default and a comment in `defaults/main.yml`
- [ ] Docs updated in this PR (README, `docs/` if a decision or limit changed)
- [ ] A container test or unit test covers it

## What I tested

- [ ] `make lint` / `make test`
- [ ] `make test-containers`
- [ ] Ran against real hosts — which distributions:
