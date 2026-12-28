# Architecture and routing

## Design context

This repository deliberately demonstrates centralized ingress through a shared Hub ALB and TGW so the routing path is visible. It is not a blanket recommendation for production: AWS Networking Best Practices often prefers decentralized ingress with per-workload entry points and centrally managed edge protection. Choose centralized ingress only when shared ownership, inspection or connectivity requirements justify its additional routing and failure-domain complexity.

## Components

- Hub VPC (`10.0.0.0/16`): two public ALB/NAT subnets and two private Transit Gateway attachment subnets.
- Spoke 1 VPC (`10.1.0.0/16`): two private application subnets and two dedicated TGW attachment subnets.
- Spoke 2 VPC (`10.2.0.0/16`): two private application subnets and two dedicated TGW attachment subnets.
- One Transit Gateway with one custom TGW route table.
- One public Application Load Balancer listening on TCP 8080.
- One private EC2 instance per Spoke in the first selected AZ, running Python HTTP on TCP 8080. Each remote IP target is registered with `availability_zone = "all"` because it is outside the Hub target-group VPC scope. This keeps the lab cost-conscious but does not provide per-Spoke compute HA.
- One public NAT Gateway in the first Hub AZ to reduce lab costs.

## Centralized ingress

1. Client connects to the public Hub ALB on TCP 8080.
2. `/` is forwarded to the Spoke 1 target group; `/spoke2` and `/spoke2/*` go to Spoke 2.
3. Both target groups are created in the Hub VPC, the same VPC as the ALB. They use `target_type = "ip"` and register private RFC1918 EC2 IPs from their respective Spoke VPCs.
4. Because those IPs are outside the target group's Hub VPC scope, target registrations use `availability_zone = "all"`. The lab uses one EC2 instance per Spoke to limit cost; the single instance is reachable through the ALB from all enabled ALB zones but is not an HA compute fleet.
5. Hub public subnet route tables send Spoke CIDRs to the TGW.
6. The TGW route table has propagated routes for the Hub and both Spokes.
7. Spoke application subnet route tables send return traffic for the Hub VPC through the TGW.

## Centralized egress

1. EC2 sends internet-bound traffic to the TGW using the application subnet's `0.0.0.0/0` route.
2. The TGW route table sends the default route to the Hub attachment.
3. The Hub TGW attachment subnet route table sends `0.0.0.0/0` to the NAT Gateway.
4. NAT translates the source address and sends traffic through the Hub IGW.
5. The NAT subnet uses the Hub public route table, which has more-specific routes for Spoke CIDRs back through the TGW. This provides the return path after NAT translation.

## Routing table summary

| Location | Destination | Target |
|---|---|---|
| Spoke application RT | `0.0.0.0/0` | TGW |
| TGW route table | Spoke 1 CIDR | Spoke 1 attachment (propagated) |
| TGW route table | Spoke 2 CIDR | Spoke 2 attachment (propagated) |
| TGW route table | Hub CIDR | Hub attachment (propagated) |
| TGW route table | `0.0.0.0/0` | Hub attachment (static) |
| Hub TGW attachment RT | `0.0.0.0/0` | NAT Gateway |
| Hub public/NAT RT | Spoke 1 CIDR | TGW |
| Hub public/NAT RT | Spoke 2 CIDR | TGW |
| Hub public/NAT RT | `0.0.0.0/0` | IGW |

## Limitations

- One NAT Gateway is a deliberate lab cost compromise and a single-AZ egress dependency; it is not a production HA pattern.
- Each target group has one remote IP target registered with `availability_zone = "all"`. The lab has one EC2 per Spoke and no Auto Scaling Group or automated instance replacement; this is a cost-conscious routing demo, not a production HA application platform.
- All three TGW attachments share one TGW route table and propagate routes into it. Direct Spoke-to-Spoke routing is therefore possible at the TGW layer. Workload security groups still restrict the demo application ingress. Use separate TGW route tables and blackhole/inspection routes for strict Spoke isolation.
- HTTP is used for learning. Use HTTPS, ACM certificates, WAF and a production security design for a real service.
- IP target registration is static to each EC2 private IP. Dynamic fleets need target-registration automation or a workload-local load balancer.
