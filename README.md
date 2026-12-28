# AWS Hub-and-Spoke with Centralized Ingress and Egress (Terraform + S3 backend)

A learning lab with one central Hub VPC and two private Spoke VPCs. The Hub provides public ALB ingress and NAT-based centralized egress. The two Spokes are provisioned through a reusable `spoke-vpc` module; EC2 workloads use a reusable `web-instance` module. This is an educational centralized-ingress design, not a universal production recommendation: AWS Networking Best Practices generally prefers decentralized ingress for many new workload patterns.

> **S3 backend only.** The root configuration declares an S3 backend and does not fall back to local state. Create the state bucket before `terraform init` using the supplied AWS CLI bootstrap script.

## Architecture

```text
                         INTERNET
                            |
                  +---------+---------+
                  |                   |
                 IGW             Public ALB :8080
                  |                   |
             NAT Gateway          ALB target groups
                  |                   |
            Hub TGW subnets           |
                  |                   |
              TRANSIT GATEWAY --------+
                 /       \\
                /         \\
           SPOKE 1        SPOKE 2
           VPC            VPC
           |              |
          EC2            EC2
        (private)      (private)
         :8080          :8080
```

See [`docs/architecture.md`](docs/architecture.md) for traffic flows and route tables.

## Repository layout

```text
.
├── backend.tf
├── versions.tf / providers.tf
├── variables.tf / data.tf / locals.tf
├── network.tf / spoke-vpcs.tf / transit-gateway.tf
├── security-iam.tf / compute.tf / load-balancer.tf / outputs.tf
├── modules/
│   ├── spoke-vpc/
│   └── web-instance/
├── scripts/bootstrap-backend.sh
└── docs/architecture.md
```

## Prerequisites

- Terraform CLI >= 1.10.0 (CI checks with 1.17.3).
- AWS CLI v2 and `jq` for the backend bootstrap script.
- Python 3 for the repository's static tests.
- AWS credentials through the normal credential chain (AWS CLI profile/SSO, environment, or instance role).
- At least two available AZs in the chosen region.
- A sandbox account with permissions for the state bucket and infrastructure resources.
- Review current regional pricing. NAT Gateway, Transit Gateway attachments/processing, ALB, EC2/EBS and public IPv4 can incur charges.

## 1. Configure AWS identity

For a named profile:

```bash
export AWS_PROFILE=my-sandbox
export AWS_REGION=ap-south-1
aws sts get-caller-identity
```

Do not place access keys in Terraform files, backend configuration, or tfvars.

## 2. Create the S3 backend bucket

The S3 bucket must exist before Terraform can initialize its own S3 backend. This is a bootstrap step performed with AWS CLI to avoid the circular dependency of Terraform needing a backend bucket before it can initialize.

```bash
chmod +x scripts/bootstrap-backend.sh
./scripts/bootstrap-backend.sh
```

The script creates (or applies protections to) an account/region-specific bucket and enables:

- S3 versioning for state recovery.
- SSE-S3 (AES256) default encryption.
- S3 Block Public Access.
- Bucket-owner-enforced object ownership.
- A bucket policy denying insecure HTTP transport.

It writes an ignored local `backend.hcl`. The S3 backend uses native S3 lockfiles (`use_lockfile = true`); no DynamoDB table is needed.

Use a custom globally unique bucket name if needed:

```bash
export TF_STATE_BUCKET=my-globally-unique-state-bucket
./scripts/bootstrap-backend.sh
```

The bootstrap identity needs permissions to create/configure the bucket and write its bucket policy.

## 3. Configure the ALB source CIDR

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` and replace the documentation-only value with your public IPv4 address and `/32`, for example:

```hcl
alb_ingress_cidr = "49.36.12.34/32"
```

Do not leave the example address. Avoid `0.0.0.0/0` except for a brief controlled test.

## 4. Initialize, format, validate and plan

```bash
terraform init -backend-config=backend.hcl
terraform fmt -recursive
terraform validate
terraform plan -out=tfplan
```

The first successful `terraform init` creates `.terraform.lock.hcl`. Commit it so future engineers and CI use the same selected provider version and checksums:

```bash
git add .terraform.lock.hcl
git commit -m "Lock Terraform provider dependencies"
```

Review the plan before applying:

```bash
terraform apply tfplan
```

The default plan contains one Hub VPC, two Spoke VPCs, two Hub public subnets, two Hub TGW subnets, four subnets in each Spoke, one Transit Gateway, one NAT Gateway, one ALB, and two EC2 instances (one per Spoke, in the first selected AZ). Each target group is in the Hub VPC and registers its remote private Spoke IP with `availability_zone = "all"`, making that remote target available to the ALB from all enabled zones. This keeps the lab smaller and cheaper; it does not provide application-instance HA within a Spoke.

## 5. Test ingress

The public ALB listener and the backend demo services both use TCP 8080.

```bash
# Default listener action -> Spoke 1
curl -i "http://$(terraform output -raw alb_dns_name):8080/"

# Path rule -> Spoke 2
curl -i "http://$(terraform output -raw alb_dns_name):8080/spoke2/"
```

Expected response bodies include `Hello from spoke1` and `Hello from spoke2`. Allow time for EC2 user data and ALB health checks. If a target stays unhealthy, inspect EC2 system log / cloud-init output and target health reason codes.

## 6. Destroy lab resources

```bash
terraform destroy
```

The state bucket is intentionally separate and is not destroyed by this stack. Keep it until the state history is no longer needed; delete it separately only after confirming that no Terraform state depends on it.

## Backend permissions

Scope permissions to the state bucket and key where possible. The Terraform execution identity needs, at minimum:

- `s3:ListBucket` and `s3:GetBucketLocation` on the state bucket (restrict list access to the state prefix where possible).
- `s3:GetObject` and `s3:PutObject` on the state object.
- `s3:GetObject`, `s3:PutObject`, and `s3:DeleteObject` on the `.tflock` object.

The bootstrap identity also needs `s3:CreateBucket`, `s3:ListBucket` / `s3:GetBucketLocation` for checking an existing bucket, `s3:GetBucketPolicy` / `s3:PutBucketPolicy` to preserve and update policy statements, `s3:PutBucketVersioning`, `s3:PutBucketOwnershipControls`, `s3:PutPublicAccessBlock`, `s3:PutEncryptionConfiguration`, and `sts:GetCallerIdentity`.

## Infrastructure permissions

The deployment role needs permissions for VPC/subnet/route/IGW/EIP/NAT, Transit Gateway/attachments/associations/propagations/routes, EC2/EBS, security groups, IAM roles/policies/instance profiles, ELBv2 resources, SSM parameter reads, and describe/tag operations. Prefer a scoped deployment role over long-lived administrator credentials.

## Cost and design limitations

- One NAT Gateway is used to reduce cost; it is a single-AZ egress dependency and may incur cross-AZ data transfer charges.
- One EC2 instance runs in each Spoke (in the first selected AZ). The ALB registers each remote private IP with `availability_zone = "all"`, as required for IP targets outside the target group's VPC scope. There is no Auto Scaling Group or automated target registration; instance failure removes that Spoke's application availability.
- One TGW route table is used for learning. Spoke-to-Spoke routes are propagated; use multiple TGW route tables for strict isolation.
- The ALB and targets use HTTP. Use HTTPS/ACM and a production security design for real workloads.
- EC2 has no public IP and no SSH ingress. SSM Agent is preinstalled on AL2023 and uses the instance profile; SSM requires outbound HTTPS through the centralized NAT path.
- NAT Gateway and TGW costs are not generally covered by EC2 free-tier allowances. Check account-specific credits and prices before deploying.

## Validation

See [`VALIDATION-REPORT.md`](VALIDATION-REPORT.md) for the checks actually run in the repository build environment and the checks that still require Terraform CLI and your AWS account. No real AWS deployment is claimed.

`scripts/validate.sh` performs `terraform fmt -check -recursive`, `terraform init -backend=false` for provider initialization only, `terraform validate`, and the static repository tests. The GitHub Actions workflow runs the same checks on pushes and pull requests.

`terraform validate` does not prove AWS credentials, quotas, current AMI availability, route propagation or live traffic. A real S3-backed `terraform plan` and controlled deployment are required to verify the resources in your account.

## Official references

- [Terraform S3 backend and native lockfiles](https://developer.hashicorp.com/terraform/language/backend/s3)
- [AWS Transit Gateway VPC attachments and route requirements](https://docs.aws.amazon.com/vpc/latest/tgw/tgw-vpc-attachments.html)
- [How AWS Transit Gateway routing works](https://docs.aws.amazon.com/vpc/latest/tgw/how-transit-gateways-work.html)
- [AWS centralized ingress ALB with EC2 IP targets](https://docs.aws.amazon.com/en_us/elasticloadbalancing/latest/userguide/application-load-balancers.html)
- [ALB target groups and IP target ranges](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-target-groups.html)
- [Register ALB targets and Availability Zone requirements](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-register-targets.html)
- [ALB subnet requirements](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/application-load-balancers.html)
- [Amazon Linux 2023 SSM Agent](https://docs.aws.amazon.com/systems-manager/latest/userguide/ami-preinstalled-agent.html)
- [Terraform AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
