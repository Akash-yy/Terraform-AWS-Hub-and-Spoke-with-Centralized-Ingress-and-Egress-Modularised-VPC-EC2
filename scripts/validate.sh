#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
if ! command -v terraform >/dev/null 2>&1; then
  echo "ERROR: Terraform CLI is required (>= 1.10.0)." >&2
  exit 1
fi
terraform fmt -check -recursive
# Validation-only initialization; deployment must initialize with backend.hcl.
terraform init -backend=false -input=false
terraform validate
python3 -m unittest discover -s tests -v
