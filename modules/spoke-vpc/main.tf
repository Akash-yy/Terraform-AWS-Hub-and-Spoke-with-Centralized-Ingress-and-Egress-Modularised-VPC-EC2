locals {
  subnet_config = {
    for index, az in var.availability_zones : az => {
      app_cidr = var.app_subnet_cidrs[index]
      tgw_cidr = var.tgw_subnet_cidrs[index]
    }
  }
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = {
    Name = "${var.project_name}-${var.spoke_name}-vpc"
    Role = "spoke"
  }
}

resource "aws_subnet" "app" {
  for_each                = local.subnet_config
  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.key
  cidr_block              = each.value.app_cidr
  map_public_ip_on_launch = false
  tags                    = {
    Name = "${var.project_name}-${var.spoke_name}-app-${each.key}"
    Tier = "private-app"
  }
}

resource "aws_subnet" "tgw" {
  for_each                = local.subnet_config
  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.key
  cidr_block              = each.value.tgw_cidr
  map_public_ip_on_launch = false
  tags                    = {
    Name = "${var.project_name}-${var.spoke_name}-tgw-${each.key}"
    Tier = "transit-gateway-attachment"
  }
}

resource "aws_route_table" "app" {
  for_each = local.subnet_config
  vpc_id   = aws_vpc.this.id
  tags     = { Name = "${var.project_name}-${var.spoke_name}-app-rt-${each.key}" }
}

resource "aws_route_table_association" "app" {
  for_each       = aws_subnet.app
  subnet_id      = each.value.id
  route_table_id = aws_route_table.app[each.key].id
}

# TGW attachment subnets use a separate RT. The VPC local route delivers
# packets from the TGW attachment ENI to application subnets in this VPC.
resource "aws_route_table" "tgw" {
  for_each = local.subnet_config
  vpc_id   = aws_vpc.this.id
  tags     = { Name = "${var.project_name}-${var.spoke_name}-tgw-rt-${each.key}" }
}

resource "aws_route_table_association" "tgw" {
  for_each       = aws_subnet.tgw
  subnet_id      = each.value.id
  route_table_id = aws_route_table.tgw[each.key].id
}
