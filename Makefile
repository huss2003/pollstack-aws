# Wrapper around the Terraform commands for infra/.
# Use DIR=bootstrap to run a target against the state bucket instead.

TF  ?= terraform
DIR ?= infra

.PHONY: help fmt validate plan apply destroy

help:
	@echo "Targets: fmt validate plan apply destroy   (DIR=$(DIR))"

fmt:
	$(TF) fmt -recursive

validate:
	$(TF) fmt -check -recursive
	$(TF) -chdir=bootstrap init -backend=false -input=false
	$(TF) -chdir=bootstrap validate
	$(TF) -chdir=infra init -backend=false -input=false
	$(TF) -chdir=infra validate

plan:
	$(TF) -chdir=$(DIR) plan

apply:
	$(TF) -chdir=$(DIR) apply

destroy:
	$(TF) -chdir=$(DIR) destroy
	@echo "Now run scripts/destroy-check.sh to confirm nothing is still billed."
