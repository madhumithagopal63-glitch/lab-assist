#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

command -v node >/dev/null || { echo "Node.js 20+ is required." >&2; exit 69; }
command -v python3 >/dev/null || { echo "Python 3 is required." >&2; exit 69; }
command -v terraform >/dev/null || { echo "Terraform is required for IaC validation." >&2; exit 69; }

node --test tests/tickets.test.js
python3 scripts/validate-assets.py
for file in scripts/*.sh; do bash -n "$file"; done

terraform -chdir=infra fmt -check -recursive
terraform -chdir=infra init -backend=false -input=false
terraform -chdir=infra validate
printf 'LOCAL_VALIDATION_OK\n'
