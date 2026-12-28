resource "aws_ec2_transit_gateway" "main" {
  description                     = "Central Hub-and-Spoke Transit Gateway"
  amazon_side_asn                 = 64512
  auto_accept_shared_attachments  = "disable"
  default_route_table_association = "disable"
  default_route_table_propagation = "disable"
  dns_support                     = "enable"
  vpn_ecmp_support                = "enable"
  tags                            = { Name = "${var.project_name}-tgw" }
}

resource "aws_ec2_transit_gateway_route_table" "main" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id
  tags               = { Name = "${var.project_name}-tgw-rt" }
}

resource "aws_ec2_transit_gateway_vpc_attachment" "hub" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id
  vpc_id             = aws_vpc.hub.id
  subnet_ids         = [for subnet in values(aws_subnet.hub_tgw) : subnet.id]
  tags               = { Name = "${var.project_name}-hub-attachment" }
}
resource "aws_ec2_transit_gateway_vpc_attachment" "spoke1" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id
  vpc_id             = module.spoke1.vpc_id
  subnet_ids         = values(module.spoke1.tgw_subnet_ids)
  tags               = { Name = "${var.project_name}-spoke1-attachment" }
}
resource "aws_ec2_transit_gateway_vpc_attachment" "spoke2" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id
  vpc_id             = module.spoke2.vpc_id
  subnet_ids         = values(module.spoke2.tgw_subnet_ids)
  tags               = { Name = "${var.project_name}-spoke2-attachment" }
}

resource "aws_ec2_transit_gateway_route_table_association" "hub" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.hub.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.main.id
}
resource "aws_ec2_transit_gateway_route_table_association" "spoke1" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.spoke1.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.main.id
}
resource "aws_ec2_transit_gateway_route_table_association" "spoke2" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.spoke2.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.main.id
}

resource "aws_ec2_transit_gateway_route_table_propagation" "hub" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.hub.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.main.id
}
resource "aws_ec2_transit_gateway_route_table_propagation" "spoke1" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.spoke1.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.main.id
}
resource "aws_ec2_transit_gateway_route_table_propagation" "spoke2" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.spoke2.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.main.id
}

# Spoke-originated internet traffic is sent to the Hub attachment.
resource "aws_ec2_transit_gateway_route" "default_to_hub" {
  destination_cidr_block         = "0.0.0.0/0"
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.hub.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.main.id
}

resource "aws_route" "spoke1_default_to_tgw" {
  for_each               = module.spoke1.app_route_table_ids
  route_table_id         = each.value
  destination_cidr_block = "0.0.0.0/0"
  transit_gateway_id     = aws_ec2_transit_gateway.main.id
}
resource "aws_route" "spoke2_default_to_tgw" {
  for_each               = module.spoke2.app_route_table_ids
  route_table_id         = each.value
  destination_cidr_block = "0.0.0.0/0"
  transit_gateway_id     = aws_ec2_transit_gateway.main.id
}

# Hub public and NAT subnets need routes to private Spoke CIDRs via TGW.
resource "aws_route" "hub_public_to_spoke1" {
  route_table_id         = aws_route_table.hub_public.id
  destination_cidr_block = var.spoke1_vpc_cidr
  transit_gateway_id     = aws_ec2_transit_gateway.main.id
}
resource "aws_route" "hub_public_to_spoke2" {
  route_table_id         = aws_route_table.hub_public.id
  destination_cidr_block = var.spoke2_vpc_cidr
  transit_gateway_id     = aws_ec2_transit_gateway.main.id
}
