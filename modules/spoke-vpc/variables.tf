variable "project_name" {
  description = "Project prefix used in resource names."
  type        = string
}

variable "spoke_name" {
  description = "Unique short name for this Spoke."
  type        = string
}

variable "vpc_cidr" {
  description = "IPv4 CIDR for this Spoke VPC."
  type        = string
  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "vpc_cidr must be a valid IPv4 CIDR."
  }
}

variable "availability_zones" {
  description = "Two Availability Zones in which to create Spoke subnets."
  type        = list(string)
  validation {
    condition     = length(var.availability_zones) == 2
    error_message = "Exactly two Availability Zones are required."
  }
}

variable "app_subnet_cidrs" {
  description = "One private application subnet CIDR per Availability Zone."
  type        = list(string)
  validation {
    condition     = length(var.app_subnet_cidrs) == 2 && alltrue([for cidr in var.app_subnet_cidrs : can(cidrnetmask(cidr))])
    error_message = "Provide exactly two valid application subnet CIDRs."
  }
}

variable "tgw_subnet_cidrs" {
  description = "One TGW attachment subnet CIDR per Availability Zone."
  type        = list(string)
  validation {
    condition     = length(var.tgw_subnet_cidrs) == 2 && alltrue([for cidr in var.tgw_subnet_cidrs : can(cidrnetmask(cidr))])
    error_message = "Provide exactly two valid TGW subnet CIDRs."
  }
}
