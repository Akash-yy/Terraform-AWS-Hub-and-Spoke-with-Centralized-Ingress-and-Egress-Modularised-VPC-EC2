#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

for command in aws jq; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "ERROR: Required command not found: $command" >&2
    exit 1
  fi
done

REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-ap-south-1}}"
PROJECT_SLUG="${PROJECT_SLUG:-aws-hub-spoke}"
ACCOUNT_ID="$(aws sts get-caller-identity --region "$REGION" --query Account --output text)"
BUCKET="${TF_STATE_BUCKET:-${PROJECT_SLUG}-tfstate-${ACCOUNT_ID}-${REGION}}"

if [[ ! "$ACCOUNT_ID" =~ ^[0-9]{12}$ ]]; then
  echo "ERROR: Unable to determine a 12-digit AWS account ID." >&2
  exit 1
fi
if [[ ! "$BUCKET" =~ ^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$ ]]; then
  echo "ERROR: Invalid S3 bucket name: $BUCKET" >&2
  exit 1
fi

printf 'AWS account: %s\nRegion: %s\nState bucket: %s\n' "$ACCOUNT_ID" "$REGION" "$BUCKET"

if aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null 2>&1; then
  echo "S3 bucket already exists and is accessible. Checking its region."
  LOCATION="$(aws s3api get-bucket-location --bucket "$BUCKET" --query LocationConstraint --output text --region "$REGION")"
  if [[ "$LOCATION" == "None" ]]; then LOCATION="us-east-1"; fi
  if [[ "$LOCATION" != "$REGION" ]]; then
    echo "ERROR: Existing bucket is in $LOCATION, not requested region $REGION." >&2
    exit 1
  fi
else
  echo "Creating S3 state bucket..."
  if [[ "$REGION" == "us-east-1" ]]; then
    aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null
  else
    aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
      --create-bucket-configuration "LocationConstraint=$REGION" >/dev/null
  fi
fi

aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled \
  --region "$REGION"
aws s3api put-bucket-ownership-controls --bucket "$BUCKET" --ownership-controls 'Rules=[{ObjectOwnership=BucketOwnerEnforced}]' \
  --region "$REGION"
aws s3api put-public-access-block --bucket "$BUCKET" \
  --public-access-block-configuration 'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true' \
  --region "$REGION"
aws s3api put-bucket-encryption --bucket "$BUCKET" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}' \
  --region "$REGION"

POLICY_FILE="$(mktemp)"
POLICY_ERROR_FILE="$(mktemp)"
trap 'rm -f "$POLICY_FILE" "$POLICY_ERROR_FILE"' EXIT

# Preserve existing bucket-policy statements. Add or replace only our HTTPS-only
# guardrail so rerunning this script does not erase other bucket permissions.
if EXISTING_POLICY="$(aws s3api get-bucket-policy --bucket "$BUCKET" --query Policy --output text --region "$REGION" 2>"$POLICY_ERROR_FILE")"; then
  printf '%s\n' "$EXISTING_POLICY" | jq --arg bucket "$BUCKET" '
    .Version = (.Version // "2012-10-17")
    | .Statement = (
        (if (.Statement | type) == "array" then .Statement
         elif (.Statement | type) == "object" then [.Statement]
         else [] end)
        | map(select(.Sid != "DenyInsecureTransport"))
        + [{
            Sid: "DenyInsecureTransport",
            Effect: "Deny",
            Principal: "*",
            Action: "s3:*",
            Resource: [("arn:aws:s3:::" + $bucket), ("arn:aws:s3:::" + $bucket + "/*")],
            Condition: {Bool: {"aws:SecureTransport": "false"}}
          }]
      )
  ' > "$POLICY_FILE"
else
  if grep -q "NoSuchBucketPolicy" "$POLICY_ERROR_FILE"; then
    jq -n --arg bucket "$BUCKET" '{
      Version: "2012-10-17",
      Statement: [{
        Sid: "DenyInsecureTransport",
        Effect: "Deny",
        Principal: "*",
        Action: "s3:*",
        Resource: [("arn:aws:s3:::" + $bucket), ("arn:aws:s3:::" + $bucket + "/*")],
        Condition: {Bool: {"aws:SecureTransport": "false"}}
      }]
    }' > "$POLICY_FILE"
  else
    cat "$POLICY_ERROR_FILE" >&2
    echo "ERROR: Could not read the existing bucket policy. Grant s3:GetBucketPolicy; refusing to overwrite an unreadable policy." >&2
    exit 1
  fi
fi

aws s3api put-bucket-policy --bucket "$BUCKET" --policy "file://$POLICY_FILE" --region "$REGION"

umask 077
cat > backend.hcl <<EOF
bucket       = "$BUCKET"
key          = "${PROJECT_SLUG}/terraform.tfstate"
region       = "$REGION"
encrypt      = true
use_lockfile = true
EOF
chmod 600 backend.hcl

cat <<EOF

S3 backend is ready. Generated: $ROOT_DIR/backend.hcl
Next: copy terraform.tfvars.example to terraform.tfvars, edit alb_ingress_cidr,
then run: terraform init -backend-config=backend.hcl
EOF
