SHELL := /bin/bash

PLAYBOOKS := playbooks/patch.yml playbooks/check.yml
INVENTORY ?= inventories/example/hosts.yml
LIMIT     ?= all

.PHONY: help init check-syntax lint test test-unit test-containers check patch clean

help:
	@echo "Targets:"
	@echo "  init             - install collections from collections/requirements.yml"
	@echo "  check-syntax     - ansible-playbook --syntax-check on every playbook"
	@echo "  lint             - ansible-lint, yamllint, actionlint (if installed)"
	@echo "  test             - test-unit + check-syntax (no hosts, no cloud)"
	@echo "  test-unit        - pytest for scripts/"
	@echo "  test-containers  - real rollout against Ubuntu, Debian, Rocky and AL2023 containers (needs docker)"
	@echo "  check            - read-only: pending updates and reboot status per host"
	@echo "  patch            - run the rollout (LIMIT=<pattern>)"
	@echo "  clean            - remove reports and caches"
	@echo ""
	@echo "Variables: INVENTORY=$(INVENTORY)  LIMIT=$(LIMIT)"

init:
	ansible-galaxy collection install -r collections/requirements.yml -p collections

check-syntax:
	@set -e; for p in $(PLAYBOOKS) tests/containers/site.yml; do \
	  echo "== syntax $$p"; \
	  ansible-playbook -i $(INVENTORY) --syntax-check $$p; \
	done

lint:
	ansible-lint
	yamllint .
	@command -v actionlint >/dev/null 2>&1 \
	  && actionlint \
	  || echo "actionlint not installed, skipping"
	@command -v shellcheck >/dev/null 2>&1 \
	  && shellcheck --severity=warning tests/containers/*.sh \
	  || echo "shellcheck not installed, skipping"

test: test-unit check-syntax

test-unit:
	python3 -m pytest -q tests/unit

# Starts throwaway containers, patches them for real, then removes them.
test-containers:
	bash tests/containers/run.sh

check:
	ansible-playbook -i $(INVENTORY) --limit '$(LIMIT)' playbooks/check.yml

patch:
	$(eval RUN_ID := $(shell date -u +%Y%m%dT%H%M%SZ))
	ansible-playbook -i $(INVENTORY) --limit '$(LIMIT)' -e patch_run_id=$(RUN_ID) playbooks/patch.yml
	@echo "Summary: scripts/patch-summary reports/$(RUN_ID)"

clean:
	rm -rf reports .cache .pytest_cache
	find . -type d -name '__pycache__' -prune -exec rm -rf {} +
