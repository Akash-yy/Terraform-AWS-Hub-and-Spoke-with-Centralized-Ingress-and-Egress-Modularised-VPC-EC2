module "spoke1" {
  source             = "./modules/spoke-vpc"
  project_name       = var.project_name
  spoke_name         = "spoke1"
  vpc_cidr           = var.spoke1_vpc_cidr
  availability_zones = local.availability_zones
  app_subnet_cidrs   = var.spoke1_app_subnet_cidrs
  tgw_subnet_cidrs   = var.spoke1_tgw_subnet_cidrs
}

module "spoke2" {
  source             = "./modules/spoke-vpc"
  project_name       = var.project_name
  spoke_name         = "spoke2"
  vpc_cidr           = var.spoke2_vpc_cidr
  availability_zones = local.availability_zones
  app_subnet_cidrs   = var.spoke2_app_subnet_cidrs
  tgw_subnet_cidrs   = var.spoke2_tgw_subnet_cidrs
}
