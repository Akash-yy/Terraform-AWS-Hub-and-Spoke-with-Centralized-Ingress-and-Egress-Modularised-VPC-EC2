# Validation report

Generated: 2026-12-28

## Scope

This report records checks actually performed against this repository in the build environment. It distinguishes local/static checks from Terraform CLI and AWS-account validation.

## Passed checks

- `bash -n scripts/bootstrap-backend.sh`: passed.
- `bash -n scripts/validate.sh`: passed.
- `python3 -m unittest discover -s tests -v`: **16 tests passed**.
- Backend bootstrap tests used a mocked AWS CLI and verified:
  - existing-bucket region checking;
  - new-bucket creation syntax in `us-east-1` and a regional bucket;
  - S3 backend configuration generation, project-specific state key and file permissions;
  - versioning and encryption configuration calls;
  - preservation of an existing bucket-policy Allow statement while adding the HTTPS-only Deny statement.
- CIDR checks: three VPC CIDRs are non-overlapping; all 12 subnet CIDRs are valid, contained in their parent VPC, and non-overlapping.
- Static module checks: root, `spoke-vpc`, and `web-instance` variable references match their declarations; local module source directories and expected module outputs exist; old root-level Spoke resource addresses are absent.
- HCL structural check: braces, brackets, parentheses, quoted strings and comments are balanced in all 21 `.tf` files. **This is not a full HCL parser or `terraform validate`.**
- User-data template was rendered for both `spoke1` and `spoke2`; `bash -n` passed for both rendered scripts.
- Local HTTP simulation using the same directory layout returned the expected page for `/` and `/spoke2/`.

## Not run

The build environment did not have Terraform CLI, AWS CLI, AWS credentials, or working outbound DNS/network access for installing those CLIs. Therefore the following were **not** run:

- `terraform fmt -check -recursive`
- `terraform init -backend-config=backend.hcl`
- `terraform validate`
- `terraform plan`
- S3 bucket creation against a real AWS account
- `terraform apply` or a live AWS ingress/egress/health-check test

Do not interpret the passed static tests as proof of a successful AWS deployment. The included GitHub Actions workflow runs Terraform formatting, backend-disabled initialization, validation and the repository tests after the code is pushed to GitHub. A real S3-backed plan and controlled deployment are still required in your AWS account.

## Expected resources

With the example inputs, the plan is intended to create:

- 1 Hub VPC and 2 Spoke VPCs;
- 2 Hub public subnets and 2 Hub TGW attachment subnets;
- 4 subnets in each Spoke (2 application and 2 TGW attachment subnets);
- 1 Transit Gateway, 3 VPC attachments and a custom TGW route table;
- 1 public ALB with 2 IP target groups;
- 1 NAT Gateway and 1 Elastic IP;
- 2 private EC2 instances (one per Spoke), using SSM rather than SSH;
- IAM role/instance profile, security groups, route tables and routes.

The target groups are in the Hub VPC, the same VPC as the ALB. Their targets are private RFC1918 IP addresses from the Spoke VPCs and are registered with `availability_zone = "all"` because they are outside the target group's VPC scope.
