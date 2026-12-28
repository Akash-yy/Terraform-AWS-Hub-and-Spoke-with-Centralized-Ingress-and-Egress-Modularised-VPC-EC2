from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
def read(path):
    return (ROOT / path).read_text(encoding="utf-8")

class TerraformTopologyTests(unittest.TestCase):
    def test_s3_is_the_only_configured_backend(self):
        backend = read("backend.tf")
        self.assertIn('backend "s3" {}', backend)
        self.assertNotIn('backend "local"', backend)
        script = read("scripts/bootstrap-backend.sh")
        self.assertIn("use_lockfile = true", script)
        self.assertIn("Status=Enabled", script)

    def test_two_spoke_network_modules(self):
        config = read("spoke-vpcs.tf")
        self.assertIn('module "spoke1"', config)
        self.assertIn('module "spoke2"', config)
        self.assertEqual(config.count('"./modules/spoke-vpc"'), 2)

    def test_spoke_module_outputs(self):
        outputs = read("modules/spoke-vpc/outputs.tf")
        for name in ["vpc_id", "app_subnet_ids", "tgw_subnet_ids", "app_route_table_ids"]:
            self.assertIn(f'output "{name}"', outputs)

    def test_tgw_has_three_attachments_associations_and_propagations(self):
        tgw = read("transit-gateway.tf")
        for name in ["hub", "spoke1", "spoke2"]:
            self.assertIn(f'resource "aws_ec2_transit_gateway_vpc_attachment" "{name}"', tgw)
            self.assertIn(f'resource "aws_ec2_transit_gateway_route_table_association" "{name}"', tgw)
            self.assertIn(f'resource "aws_ec2_transit_gateway_route_table_propagation" "{name}"', tgw)
        self.assertIn('destination_cidr_block         = "0.0.0.0/0"', tgw)

    def test_spoke_and_hub_routes_exist(self):
        tgw = read("transit-gateway.tf")
        for name in ["spoke1_default_to_tgw", "spoke2_default_to_tgw", "hub_public_to_spoke1", "hub_public_to_spoke2"]:
            self.assertIn(f'resource "aws_route" "{name}"', tgw)

    def test_alb_ip_targets_are_remote_spoke_addresses(self):
        alb = read("load-balancer.tf")
        self.assertEqual(alb.count('target_type = "ip"'), 2)
        self.assertEqual(alb.count('vpc_id      = aws_vpc.hub.id'), 2)
        self.assertIn('target_id         = module.spoke1_web.private_ip', alb)
        self.assertIn('target_id         = module.spoke2_web.private_ip', alb)
        self.assertEqual(len(re.findall(r'^\s*availability_zone\s*=\s*"all"', alb, re.MULTILINE)), 2)

    def test_cross_vpc_target_groups_are_in_hub_and_register_remote_ips_as_all(self):
        alb = read("load-balancer.tf")
        self.assertEqual(alb.count('vpc_id      = aws_vpc.hub.id'), 2)
        self.assertEqual(len(re.findall(r'^\s*availability_zone\s*=\s*"all"', alb, re.MULTILINE)), 2)
        self.assertIn('target_type = "ip"', alb)
        self.assertIn('target_id         = module.spoke1_web.private_ip', alb)
        self.assertIn('target_id         = module.spoke2_web.private_ip', alb)

    def test_listener_application_and_security_ports_use_variables(self):
        alb, security, template = read("load-balancer.tf"), read("security-iam.tf"), read("modules/web-instance/templates/user-data.sh.tftpl")
        self.assertIn('port              = var.alb_listener_port', alb)
        self.assertIn('port        = var.application_port', alb)
        self.assertIn('from_port   = var.application_port', security)
        self.assertIn('http.server ${application_port}', template)
        compute = read("compute.tf")
        self.assertIn('instance_suffix       = "app"', compute)
        self.assertNotIn('for_each', compute)
        self.assertIn('variable "instance_suffix"', read("modules/web-instance/variables.tf"))

    def test_instances_are_private_and_ssm_enabled(self):
        ec2, iam = read("modules/web-instance/main.tf"), read("security-iam.tf")
        self.assertIn('associate_public_ip_address = false', ec2)
        self.assertIn('http_tokens                 = "required"', ec2)
        self.assertIn('AmazonSSMManagedInstanceCore', iam)

    def test_alb_has_two_az_public_subnets(self):
        alb, local = read("load-balancer.tf"), read("locals.tf")
        self.assertIn('aws_subnet.hub_public[az].id', alb)
        self.assertIn('slice(data.aws_availability_zones.available.names, 0, 2)', local)

    def test_one_cost_conscious_ec2_target_per_spoke_is_registered_in_all_zones(self):
        compute = read("compute.tf")
        alb = read("load-balancer.tf")
        self.assertEqual(compute.count('module "spoke'), 2)
        self.assertEqual(compute.count('source                = "./modules/web-instance"'), 2)
        self.assertEqual(len(re.findall(r'^\s*availability_zone\s*=\s*"all"', alb, re.MULTILINE)), 2)

    def test_alb_ingress_has_no_open_default(self):
        variables = read("variables.tf")
        block = variables.split('variable "alb_ingress_cidr"', 1)[1].split('\n}', 1)[0]
        self.assertNotIn('default     = "0.0.0.0/0"', block)

    def test_spoke2_path_rule_has_matching_static_content(self):
        alb = read("load-balancer.tf")
        user_data = read("modules/web-instance/templates/user-data.sh.tftpl")
        readme = read("README.md")
        self.assertIn('values = ["/spoke2", "/spoke2/*"]', alb)
        self.assertIn('install -d -o ec2-user -g ec2-user /opt/hub-spoke-web/spoke2', user_data)
        self.assertIn('cp /opt/hub-spoke-web/index.html /opt/hub-spoke-web/spoke2/index.html', user_data)
        self.assertIn('alb_dns_name):8080/spoke2/', readme)

    def test_s3_backend_bootstrap_checks_bucket_region_explicitly(self):
        script = read("scripts/bootstrap-backend.sh")
        self.assertIn('backend "s3" {}', read("backend.tf"))
        self.assertIn('get-bucket-location --bucket "$BUCKET" --query LocationConstraint --output text --region "$REGION"', script)
        self.assertIn('use_lockfile = true', script)
        self.assertIn('put-bucket-versioning', script)
        self.assertIn('put-bucket-encryption', script)

if __name__ == "__main__":
    unittest.main()
