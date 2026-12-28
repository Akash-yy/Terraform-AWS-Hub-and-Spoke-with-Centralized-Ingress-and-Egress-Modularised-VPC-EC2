module "spoke1_web" {
  source                = "./modules/web-instance"
  name_prefix           = var.project_name
  spoke_name            = "spoke1"
  instance_suffix       = "app"
  ami_id                = data.aws_ssm_parameter.al2023_ami.value
  instance_type         = var.instance_type
  subnet_id             = module.spoke1.app_subnet_ids[local.availability_zones[0]]
  security_group_id     = aws_security_group.spoke1_web.id
  instance_profile_name = aws_iam_instance_profile.ec2_ssm.name
  application_port      = var.application_port
  root_volume_size      = var.root_volume_size

  # Wait for the Spoke network, TGW, centralized egress and SSM permissions
  # before cloud-init installs Python and starts the demo service.
  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.spoke1,
    aws_ec2_transit_gateway_route_table_association.hub,
    aws_ec2_transit_gateway_route_table_association.spoke1,
    aws_ec2_transit_gateway_route_table_propagation.hub,
    aws_ec2_transit_gateway_route_table_propagation.spoke1,
    aws_ec2_transit_gateway_route.default_to_hub,
    aws_route.spoke1_default_to_tgw,
    aws_route.hub_public_to_spoke1,
    aws_route.hub_tgw_default_to_nat,
    aws_route.hub_public_default_to_igw,
    aws_iam_role_policy_attachment.ec2_ssm
  ]
}

module "spoke2_web" {
  source                = "./modules/web-instance"
  name_prefix           = var.project_name
  spoke_name            = "spoke2"
  instance_suffix       = "app"
  ami_id                = data.aws_ssm_parameter.al2023_ami.value
  instance_type         = var.instance_type
  subnet_id             = module.spoke2.app_subnet_ids[local.availability_zones[0]]
  security_group_id     = aws_security_group.spoke2_web.id
  instance_profile_name = aws_iam_instance_profile.ec2_ssm.name
  application_port      = var.application_port
  root_volume_size      = var.root_volume_size

  depends_on = [
    aws_ec2_transit_gateway_vpc_attachment.spoke2,
    aws_ec2_transit_gateway_route_table_association.hub,
    aws_ec2_transit_gateway_route_table_association.spoke2,
    aws_ec2_transit_gateway_route_table_propagation.hub,
    aws_ec2_transit_gateway_route_table_propagation.spoke2,
    aws_ec2_transit_gateway_route.default_to_hub,
    aws_route.spoke2_default_to_tgw,
    aws_route.hub_public_to_spoke2,
    aws_route.hub_tgw_default_to_nat,
    aws_route.hub_public_default_to_igw,
    aws_iam_role_policy_attachment.ec2_ssm
  ]
}
