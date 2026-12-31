SHELL := /bin/bash
.DEFAULT_GOAL := help

TF_DIRS := infra/bootstrap infra/envs/dev

.PHONY: help fmt validate test-tf scan-iac lint-ci scan-secrets check-all

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'

fmt: ## Check Terraform formatting across infra/
	terraform fmt -check -recursive -diff infra/

validate: ## Initialize (no backend) and validate Terraform roots
	@for dir in $(TF_DIRS); do \
		echo "==> Validating $$dir"; \
		terraform -chdir=$$dir init -backend=false -input=false >/dev/null && \
		terraform -chdir=$$dir validate; \
	done

test-tf: ## Run offline Terraform tests (mocked AWS provider)
	terraform -chdir=infra/envs/dev init -backend=false -input=false >/dev/null
	terraform -chdir=infra/envs/dev test

scan-iac: ## Run Trivy and Checkov static IaC security scans
	trivy config --exit-code 1 --severity HIGH,CRITICAL infra/
	checkov -d infra/ --framework terraform --compact --quiet

lint-ci: ## Lint and security-audit GitHub Actions workflows
	actionlint
	zizmor --persona=auditor .github/workflows/

scan-secrets: ## Scan git history and workspace for hardcoded secrets
	gitleaks detect --source . --redact --verbose

check-all: fmt validate test-tf scan-iac lint-ci scan-secrets ## Run full local CI equivalent
