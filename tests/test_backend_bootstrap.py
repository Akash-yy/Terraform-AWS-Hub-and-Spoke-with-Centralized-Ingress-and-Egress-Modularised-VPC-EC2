from pathlib import Path
import os
import stat
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts" / "bootstrap-backend.sh"

MOCK_AWS = r'''#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_AWS_LOG"
case "$1 $2" in
  "sts get-caller-identity")
    printf '%s\n' "$MOCK_ACCOUNT"
    ;;
  "s3api head-bucket")
    [[ "$MOCK_BUCKET_EXISTS" == "true" ]]
    ;;
  "s3api get-bucket-location")
    [[ " $* " == *" --region $MOCK_REGION "* ]]
    printf '%s\n' "$MOCK_BUCKET_LOCATION"
    ;;
  "s3api get-bucket-policy")
    if [[ -n "${MOCK_EXISTING_POLICY:-}" ]]; then
      printf '%s\n' "$MOCK_EXISTING_POLICY"
    else
      echo "An error occurred (NoSuchBucketPolicy) when calling the GetBucketPolicy operation: The bucket policy does not exist" >&2
      exit 1
    fi
    ;;
  "s3api create-bucket")
    if [[ "$MOCK_REGION" != "us-east-1" ]]; then
      [[ " $* " == *" LocationConstraint=$MOCK_REGION "* ]]
    fi
    ;;
  "s3api put-bucket-policy")
    for arg in "$@"; do
      case "$arg" in
        file://*)
          POLICY_FILE="${arg#file://}"
          test -s "$POLICY_FILE"
          grep -q 'aws:SecureTransport' "$POLICY_FILE"
          if [[ -n "${MOCK_POLICY_RESULT:-}" ]]; then
            cp "$POLICY_FILE" "$MOCK_POLICY_RESULT"
          fi
          ;;
      esac
    done
    ;;
esac
'''


class BackendBootstrapScriptTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.temp_path = Path(self.temp.name)
        self.fake_bin = self.temp_path / "bin"
        self.fake_bin.mkdir()
        fake_aws = self.fake_bin / "aws"
        fake_aws.write_text(MOCK_AWS, encoding="utf-8")
        fake_aws.chmod(0o755)
        self.log = self.temp_path / "aws.log"
        self.backend_file = ROOT / "backend.hcl"
        self.backend_file.unlink(missing_ok=True)

    def tearDown(self):
        self.backend_file.unlink(missing_ok=True)
        self.temp.cleanup()

    def run_script(
        self,
        region,
        bucket_exists,
        bucket_location="ap-south-1",
        existing_policy="",
    ):
        env = os.environ.copy()
        env.update({
            "PATH": f"{self.fake_bin}:/usr/bin:/bin",
            "MOCK_AWS_LOG": str(self.log),
            "MOCK_ACCOUNT": "123456789012",
            "MOCK_BUCKET_EXISTS": "true" if bucket_exists else "false",
            "MOCK_REGION": region,
            "MOCK_BUCKET_LOCATION": bucket_location,
            "MOCK_EXISTING_POLICY": existing_policy,
            "MOCK_POLICY_RESULT": str(self.temp_path / "resulting-policy.json"),
            "AWS_REGION": region,
            "PROJECT_SLUG": "aws-hub-spoke-test",
        })
        return subprocess.run(
            ["bash", str(SCRIPT)],
            cwd=ROOT,
            env=env,
            text=True,
            capture_output=True,
            check=False,
        )

    def test_existing_bucket_is_checked_and_backend_file_is_generated(self):
        existing_policy = (
            '{"Version":"2012-10-17","Statement":[{'
            '"Sid":"KeepExistingAllow","Effect":"Allow",'
            '"Principal":{"AWS":"arn:aws:iam::123456789012:role/example"},'
            '"Action":"s3:GetObject","Resource":"arn:aws:s3:::example-bucket/*"}]}'
        )
        result = self.run_script(
            "ap-south-1", bucket_exists=True, existing_policy=existing_policy
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        backend = self.backend_file.read_text(encoding="utf-8")
        self.assertIn('bucket       = "aws-hub-spoke-test-tfstate-123456789012-ap-south-1"', backend)
        self.assertIn('use_lockfile = true', backend)
        self.assertIn('key          = "aws-hub-spoke-test/terraform.tfstate"', backend)
        self.assertEqual(stat.S_IMODE(self.backend_file.stat().st_mode), 0o600)
        log = self.log.read_text(encoding="utf-8")
        self.assertIn("s3api get-bucket-location", log)
        self.assertIn("--region ap-south-1", log)
        self.assertIn("s3api put-bucket-versioning", log)
        self.assertIn("s3api put-bucket-encryption", log)
        self.assertIn("s3api get-bucket-policy", log)
        self.assertIn("s3api put-bucket-policy", log)
        resulting_policy = (self.temp_path / "resulting-policy.json").read_text(encoding="utf-8")
        self.assertIn("KeepExistingAllow", resulting_policy)
        self.assertIn("DenyInsecureTransport", resulting_policy)

    def test_new_us_east_1_bucket_uses_correct_create_bucket_form(self):
        result = self.run_script("us-east-1", bucket_exists=False, bucket_location="None")
        self.assertEqual(result.returncode, 0, result.stderr)
        log = self.log.read_text(encoding="utf-8")
        create_line = next(line for line in log.splitlines() if line.startswith("s3api create-bucket"))
        self.assertNotIn("create-bucket-configuration", create_line)
        self.assertNotIn("s3api get-bucket-location", log)
        self.assertIn('region       = "us-east-1"', self.backend_file.read_text(encoding="utf-8"))
        resulting_policy = (self.temp_path / "resulting-policy.json").read_text(encoding="utf-8")
        self.assertIn("DenyInsecureTransport", resulting_policy)


if __name__ == "__main__":
    unittest.main()
