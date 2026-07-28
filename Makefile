###############################################################################
# Makefile - developer convenience targets for the Secure Snowflake Data Platform
###############################################################################
.PHONY: help install test lint sast quality tf-fmt tf-validate checkov \
        ingest-dryrun dbt-build deploy clean

ENV ?= dev

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
	  awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

install: ## Install ingestion + dev dependencies
	pip install -r ingestion/requirements.txt bandit ruff checkov

test: ## Run Python unit tests
	cd ingestion && pytest tests/ -v --cov=. --cov-report=term-missing

lint: ## Lint Python with ruff
	cd ingestion && ruff check .

sast: ## Static security analysis with bandit
	cd ingestion && bandit -r . -x ./tests -ll

quality: lint sast test ## Run all Python quality gates

tf-fmt: ## Check Terraform formatting
	cd terraform && terraform fmt -check -recursive

tf-validate: ## Validate Terraform config
	cd terraform && terraform init -backend=false && terraform validate

checkov: ## Scan Terraform for misconfigurations
	checkov -d terraform --framework terraform --compact

ingest-dryrun: ## Run the ingestion quality gate against sample data (no load)
	cd ingestion && python main.py --source sample_data/customer_transactions.csv --dry-run

dbt-build: ## Build dbt models for $(ENV)
	./scripts/run_dbt.sh $(ENV)

deploy: ## Full platform deploy to $(ENV)
	./scripts/deploy.sh $(ENV)

clean: ## Remove caches and build artifacts
	find . -type d -name '__pycache__' -exec rm -rf {} + 2>/dev/null || true
	rm -rf ingestion/.pytest_cache dbt/target dbt/dbt_packages
