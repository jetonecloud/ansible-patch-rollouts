# Contributing

Thanks for considering a contribution. People run these playbooks against
production fleets. Please weigh changes accordingly.

## Ground rules

- **Never loosen a default.** The canary stays at one host,
  `patch_max_fail_percentage` stays at 0, reboots stay `if_needed`, an
  unhealthy host is not patched. A riskier setting goes behind a variable
  whose comment says what you give up.

- **apt and dnf both, or say so.** A feature that works on one package
  manager only is fine, as long as the variable comment, the README and
  `docs/limitations.md` say which.

- **Check documentation, don't rely on memory.** apt, dnf, systemd and
  Ansible module behaviour changes between versions. Link the page in the
  PR.

- **Be honest about limits.** If something cannot be done safely, say so
  in `docs/limitations.md`, with the workaround.

- **ansible.builtin only in the roles.** Collections are for the optional
  pieces (inventory, connection, tests). The roles must run on a bare
  ansible-core.

- **No backslashes in Jinja regexes.** ansible-core versions unescape
  them differently. Use character classes (`[.]`, `[^ ]`) instead.

## Development

```sh
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt

make lint             # ansible-lint, yamllint, actionlint, shellcheck
make test             # unit tests + syntax checks
make test-containers  # real rollout against containers (needs Docker)
```

The container suite cannot reboot. If you touched reboot behaviour, run
against a real VM per distribution and say so in the PR. See
[`docs/testing.md`](docs/testing.md).

## Pull requests

1. **One concern per PR.**
2. **Update the docs in the same PR**: README tables, role
   `defaults/main.yml` comments, and `docs/` if a decision or limit
   changed.
3. **Add or update a test**: a container scenario for behaviour, a unit
   test for `scripts/`.
4. **Say what you tested against.**
5. **CI must pass.** `validate.yml` needs no credentials and never will.

### Commit messages

[Conventional Commits](https://www.conventionalcommits.org/):
`feat:`, `fix:`, `docs:`, `test:`, `ci:`, `chore:`. Say what changed and
why.

## Good first contributions

- **SUSE (zypper)** support in `patch_facts` and `patch_apply`.
- **A snapshot hook**: an EBS snapshot of the root volume before
  patching, with a retention tag.
- **`needrestart` integration** on apt to restart services after library
  updates without a reboot.
- **A Slack or webhook notifier** that posts `patch-summary --json`.
- **A reboot test** on a VM runner.

## Reporting bugs vs. security issues

Regular bugs: open a GitHub issue.

Security issues, such as a hook that leaks credentials into reports or
logs, or a way for inventory data to run arbitrary commands on the
controller: see [SECURITY.md](SECURITY.md). Please do not open a public
issue.
