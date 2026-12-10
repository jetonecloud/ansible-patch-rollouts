# Security Policy

## Supported versions

This project ships as Ansible source, not as a running service. Security
fixes land on `main` and are called out in [CHANGELOG.md](CHANGELOG.md).
Pull the fix before your next rollout.

## Reporting a vulnerability

**Please do not open a public GitHub issue for a security vulnerability.**

Preferred: GitHub's private vulnerability reporting for this repository
(**Security** tab → **Report a vulnerability**).

Alternative: email **security@usejetone.com** with a description, its
impact, steps to reproduce, and any suggested fix.

We aim to acknowledge within 5 business days and to agree a disclosure
timeline with you before any public write-up.

## What counts as a security issue here

**In scope:**

- A task that, with default settings, runs on the controller with sudo,
  or runs something on a host that the variables did not ask for.
- Credentials, tokens or health-check secrets ending up in reports, logs
  or CI artefacts.
- A way for a package name, host name or other inventory value to inject
  shell commands (every command in the roles uses `argv` for this reason).
- An apt hold or dnf exclude that is silently not applied, so a package
  you excluded gets upgraded.
- A CI change that lets a pull request reach credentials.

**Out of scope** (please use regular issues):

- Limitations documented in [docs/limitations.md](docs/limitations.md).
- Settings you loosened from the defaults.
- Vulnerabilities in the packages being installed. Report those to your
  distribution.

## What you are responsible for

- **Who can run the playbooks.** Whoever can run `patch.yml` can run
  anything as root on every host in the inventory. Treat the controller
  and its SSH keys or AWS credentials accordingly.
- **Hooks.** They run with the controller's credentials. Scope those
  credentials to what the hooks need (see [docs/hooks.md](docs/hooks.md)).
- **Reports.** They list host names and installed package versions,
  which is a map of what to attack. `reports/` is git-ignored; keep it
  out of public places.
- **Package sources.** The kit installs whatever your configured
  repositories serve. Keep GPG checking on.

## Our own security posture

- **No credentials in CI.** `validate.yml` has `contents: read` and no
  `id-token`. The container job patches containers on the runner itself.
- **GitHub Actions are pinned by commit SHA**, with the version in a
  trailing comment.
- **Trivy is pinned and checksum-verified** before it runs.
- **Collections are pinned** with an upper bound in
  `collections/requirements.yml`.
