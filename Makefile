# Usage:
#   make init  STACK=live/nonprod/me-central-1/01-network
#   make plan  STACK=live/nonprod/me-central-1/01-network
#   make apply STACK=live/nonprod/me-central-1/01-network
STACK ?=

.PHONY: check fmt init plan apply validate

check:
	@test -n "$(STACK)" || (echo "Set STACK=live/<env>/<region>/<stack>"; exit 1)

fmt:
	terraform fmt -recursive

init: check
	cd $(STACK) && terraform init -backend-config=../backend.hcl -input=false

validate: init
	cd $(STACK) && terraform validate

plan: init
	cd $(STACK) && terraform plan -input=false -out=tfplan

apply: check
	cd $(STACK) && terraform apply -input=false tfplan
