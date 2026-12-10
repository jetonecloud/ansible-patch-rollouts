# Design

## The goal

Patch a fleet without a human watching every host, and without letting a
bad update take down more than one host before someone notices.

## Batches and the canary

`patch.yml` is a single play with `serial` set to `patch_serial`
(default `[1, "25%", "100%"]`). Ansible runs every task on every host in
a batch, then moves to the next batch. The first batch is one host: the
canary. If it fails, nothing else is touched.

`max_fail_percentage` (default `0`) is what stops the rollout. Ansible
checks it at the end of each batch. Any failed host above the threshold
ends the play, and the remaining batches never start.

The catch: hosts inside one batch run in parallel. A 25% batch is 25% of
your fleet patched at once. Pick batch sizes for the blast radius you can
live with, not for speed. For a web tier of 8 behind a load balancer,
`[1, 1, 2, 4]` is reasonable. For a primary/replica pair, run them in
separate invocations with `--limit`.

## Why every host gets a report, even on failure

The play wraps the work in `block`/`rescue`/`always`. The rescue records
which task failed and the error; `always` writes the report. A final task
re-raises the failure, so `max_fail_percentage` still sees it. Without
the rescue, a failed host would stop executing before its report is
written, and the record you need most would be the one missing.

## Read state, change, read state again

`patch_facts` is the only role that looks at packages. It runs before
the change (to decide whether there is anything to do and to snapshot
versions) and again after (to see what is left and whether a reboot is
now needed). The report's `changed_packages` is the diff of the two
snapshots, so it shows what actually changed, not what the package
manager said it would do. It includes helper packages this kit installed
(`dnf-plugins-core`) and new dependencies.

## Reboot detection

- **dnf:** `dnf needs-restarting -r`, from `dnf-plugins-core`. It
  compares the boot time with the install time of the kernel, glibc,
  systemd and a few other core packages. `patch_install_helpers` (on by
  default) installs the plugin. Without it, the fallback is "the newest
  installed kernel is not the running one", which misses glibc and
  systemd updates.
- **apt:** `/var/run/reboot-required`, which Debian and Ubuntu packages
  create in their postinst scripts when they need a reboot.

`if_needed` reboots on that signal only. `always` reboots after any run
that changed a package. `never` leaves it to you and marks the host
`reboot_pending` in the report.

## Security-only scope

- **dnf:** `dnf upgrade --security`, using the advisory metadata the
  repositories publish. RHEL, Rocky, Alma and Amazon Linux publish it.
  Some third-party repositories do not, and their packages are then never
  considered security updates.
- **apt:** `unattended-upgrade`, which installs only from the origins
  allowed in `/etc/apt/apt.conf.d/50unattended-upgrades`. By default that
  is the distribution's security pocket. The pending list for `check.yml`
  is the set of packages whose new version comes from a pocket whose name
  contains "security".

## Excludes

dnf takes `--exclude` per run, so `patch_exclude` is passed straight
through, globs included. apt has no per-run exclude. The kit puts each
listed package on `dpkg` hold for the run and releases it afterwards, in
an `always` block so a failed run still releases it. Packages that were
already on hold before the run are left on hold. apt holds need exact
package names.

## Health checks run on the host

`patch_health_url` is fetched by the host itself (`ansible.builtin.uri`
runs on the target), so `http://127.0.0.1:8080/healthz` checks the local
app without opening it to the network. The load balancer's view is
checked by the `alb-register.yml` hook, which waits for the target to be
in service.

## No global become

`ansible.cfg` does not turn on `become`. The playbooks ask for it, and
the steps that run on the controller (writing reports, AWS CLI calls in
hooks) explicitly do not. Your controller's sudo is never involved.
