#!/usr/bin/env bash
# Patch real containers with the real playbooks, then check the reports.
#
#   bash tests/containers/run.sh            # all images
#   KEEP=1 bash tests/containers/run.sh     # leave containers running
#
# Containers cannot reboot, so the rollout runs with
# patch_reboot_policy=never and the tests assert that a needed reboot is
# reported as pending instead. Reboots are covered in docs/testing.md.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
prefix="apr-test"

# name=image. The first host is the canary.
hosts=(
  "ubuntu2404=ubuntu:24.04"
  "debian12=debian:12"
  "rocky9=rockylinux/rockylinux:9"
  "al2023=amazonlinux:2023"
  "ubuntuskip=ubuntu:24.04"
)

command -v docker >/dev/null || { echo "docker is required" >&2; exit 2; }
command -v ansible-playbook >/dev/null || { echo "ansible-playbook is required" >&2; exit 2; }

work="$(mktemp -d)"
cleanup() {
  if [[ "${KEEP:-0}" != "1" ]]; then
    for h in "${hosts[@]}"; do docker rm -f "$prefix-${h%%=*}" >/dev/null 2>&1 || true; done
  fi
  [[ "${KEEP:-0}" == "1" ]] && echo "kept $work" || rm -rf "$work"
}
trap cleanup EXIT

cd "$root"
if ! ansible-galaxy collection list community.docker -p collections 2>/dev/null | grep -q community.docker; then
  ansible-galaxy collection install "community.docker:>=3.10.0,<5.0.0" -p collections
fi

{
  echo "all:"
  echo "  children:"
  echo "    patch_targets:"
  echo "      hosts:"
  for h in "${hosts[@]}"; do
    name="${h%%=*}"
    echo "        ${name}:"
    echo "          ansible_host: $prefix-$name"
  done
  echo "      vars:"
  echo "        ansible_connection: community.docker.docker"
  echo "        ansible_become: false"
  echo "        ansible_python_interpreter: /usr/bin/python3"
} > "$work/hosts.yml"

for h in "${hosts[@]}"; do
  name="${h%%=*}"; image="${h#*=}"
  docker rm -f "$prefix-$name" >/dev/null 2>&1 || true
  docker run -d --name "$prefix-$name" "$image" sleep infinity >/dev/null
  echo "started $prefix-$name ($image)"
done
docker exec "$prefix-ubuntuskip" sh -c 'mkdir -p /etc/patch-rollouts && touch /etc/patch-rollouts/skip'

ansible-playbook -i "$work/hosts.yml" tests/containers/site.yml \
  -e "patch_report_dir=$work/reports" \
  -e "test_work_dir=$work"

echo
echo "== rollout summary"
"$root/scripts/patch-summary" "$work/reports/rollout"
echo
echo "container tests passed"
