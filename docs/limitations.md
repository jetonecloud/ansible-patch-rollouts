# Limitations

## A batch fails together

Hosts in one batch are patched in parallel. The halt stops the next
batch, not the hosts already in progress. Keep early batches small.

## No rollback

apt and dnf cannot reliably undo an upgrade (`dnf history undo` exists,
but fails when the old versions are no longer in the repositories, which
is usual). The kit limits damage with the canary and the halt; it does
not repair it.

**Workaround:** take an EBS snapshot (or your platform's equivalent) in a
`patch_pre_hook`, or rely on replacing the host from an image.

## The health check is only as good as yours

The kit can tell that a service is running and that an endpoint returns
200. It cannot tell that your app is subtly wrong. A shallow `/healthz`
that always returns 200 makes the canary useless. Point
`patch_health_url` at a check that exercises the dependencies that
patching can break (TLS libraries, database drivers).

## Containers cannot reboot

The container test suite runs with `patch_reboot_policy: never`. Reboots
are exercised only on real hosts. See [`testing.md`](testing.md).

## apt excludes are exact names

`patch_exclude` on apt holds packages by exact name. `linux-image-*`
does not work; list the packages, or hold them permanently with
`apt-mark hold` (the kit leaves existing holds alone).

## Security scope depends on the distribution's metadata

dnf repositories without advisory metadata contribute no security
updates. On apt, a package is "security" only if its new version comes
from the security pocket; a fix that lands only in `-updates` is not.

## Services that need a restart without a reboot

After a library update, running processes keep the old library mapped
until restarted. With `patch_reboot_policy: if_needed`, the kit reboots
only when the OS says a reboot is needed, not when a service restart
would do. `dnf needs-restarting -s` and `needrestart` (on apt) list those
services.

**Workaround:** restart them in a `patch_restore_hook`, or use
`patch_reboot_policy: always` for hosts where a reboot is cheap.

## Long package-manager locks

If unattended-upgrades or a cloud-init run holds the apt or dnf lock,
the kit waits `patch_lock_timeout` seconds (300) and then fails the host.
That stops the rollout. Disable automatic updates on hosts this kit
manages, or schedule around them.

## SSM connection

The `aws_ssm` connection needs an S3 bucket for file transfer and the
Session Manager plugin on the controller. It is slower than SSH: expect
several seconds per task per host. After a reboot the host must
re-register with SSM before Ansible can reconnect, which adds a minute or
two; raise `patch_reboot_timeout` if hosts are slow to boot.
