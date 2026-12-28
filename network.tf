resource "aws_vpc" "hub" {
  cidr_block           = var.hub_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = {
    Name = "${var.project_name}-hub-vpc"
    Role = "hub"
  }
}

resource "aws_internet_gateway" "hub" {
  vpc_id = aws_vpc.hub.id
  tags   = { Name = "${var.project_name}-hub-igw" }
}

resource "aws_subnet" "hub_public" {
  for_each                = local.hub_public_subnets
  vpc_id                  = aws_vpc.hub.id
  availability_zone       = each.key
  cidr_block              = each.value.cidr_block
  map_public_ip_on_launch = true
  tags                    = {
    Name = "${var.project_name}-hub-public-${each.key}"
    Tier = "public"
  }
}

resource "aws_subnet" "hub_tgw" {
  for_each                = local.hub_tgw_subnets
  vpc_id                  = aws_vpc.hub.id
  availability_zone       = each.key
  cidr_block              = each.value.cidr_block
  map_public_ip_on_launch = false
  tags                    = {
    Name = "${var.project_name}-hub-tgw-${each.key}"
    Tier = "transit-gateway-attachment"
  }
}

resource "aws_route_table" "hub_public" {
  vpc_id = aws_vpc.hub.id
  tags   = { Name = "${var.project_name}-hub-public-rt" }
}

resource "aws_route_table_association" "hub_public" {
  for_each       = aws_subnet.hub_public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.hub_public.id
}

resource "aws_route" "hub_public_default_to_igw" {
  route_table_id         = aws_route_table.hub_public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.hub.id
}

resource "aws_route_table" "hub_tgw" {
  vpc_id = aws_vpc.hub.id
  tags   = { Name = "${var.project_name}-hub-tgw-rt" }
}

resource "aws_route_table_association" "hub_tgw" {
  for_each       = aws_subnet.hub_tgw
  subnet_id      = each.value.id
  route_table_id = aws_route_table.hub_tgw.id
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${var.project_name}-hub-nat-eip" }
}

#The EIP provides a stable public IPv4 address for outbound connections.

resource "aws_nat_gateway" "hub" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.hub_public[local.availability_zones[0]].id
  depends_on    = [aws_internet_gateway.hub]
  tags          = { Name = "${var.project_name}-hub-nat" }
}

resource "aws_route" "hub_tgw_default_to_nat" {
  route_table_id         = aws_route_table.hub_tgw.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.hub.id
}
