locals {
  availability_zones      = slice(data.aws_availability_zones.available.names, 0, 2)

  hub_public_subnets      = {
    for index, az in local.availability_zones : az => {
      cidr_block = var.hub_public_subnet_cidrs[index]
    }
  }

  hub_tgw_subnets         = {
    for index, az in local.availability_zones : az => {
      cidr_block = var.hub_tgw_subnet_cidrs[index]
    }
  }

  hub_public_subnet_cidrs = [for az in local.availability_zones : local.hub_public_subnets[az].cidr_block]
}
