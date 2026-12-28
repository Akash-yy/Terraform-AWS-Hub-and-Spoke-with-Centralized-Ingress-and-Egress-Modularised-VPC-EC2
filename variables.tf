variable "aws_region" {
  description = "AWS region in which to deploy the lab."
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Short project prefix used in resource names."
  type        = string
  default     = "hub-spoke-lab"
  validation {
    condition     = length(var.project_name) <= 20 && can(regex("^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$", var.project_name))
    error_message = "project_name must be 1-20 characters, start and end with a letter or number, and contain only letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment tag applied to supported resources."
  type        = string
  default     = "DEV"
}

variable "hub_vpc_cidr" {
  description = "IPv4 CIDR for the central Hub VPC."
  type        = string
  default     = "10.0.0.0/16"
  validation {
    condition     = can(cidrnetmask(var.hub_vpc_cidr))
    error_message = "hub_vpc_cidr must be a valid IPv4 CIDR."
  }
}

variable "hub_public_subnet_cidrs" {
  description = "Two public subnet CIDRs, one per selected Availability Zone."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
  validation {
    condition     = length(var.hub_public_subnet_cidrs) == 2 && alltrue([for cidr in var.hub_public_subnet_cidrs : can(cidrnetmask(cidr))])
    error_message = "Provide exactly two valid IPv4 CIDRs for Hub public subnets."
  }
}

variable "hub_tgw_subnet_cidrs" {
  description = "Two private TGW attachment subnet CIDRs, one per selected Availability Zone."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
  validation {
    condition     = length(var.hub_tgw_subnet_cidrs) == 2 && alltrue([for cidr in var.hub_tgw_subnet_cidrs : can(cidrnetmask(cidr))])
    error_message = "Provide exactly two valid IPv4 CIDRs for Hub TGW subnets."
  }
}

variable "spoke1_vpc_cidr" {
  description = "IPv4 CIDR for Spoke 1 VPC."
  type        = string
  default     = "10.1.0.0/16"
  validation {
    condition     = can(cidrnetmask(var.spoke1_vpc_cidr))
    error_message = "spoke1_vpc_cidr must be a valid IPv4 CIDR."
  }
}

variable "spoke1_app_subnet_cidrs" {
  description = "Two private application subnet CIDRs for Spoke 1."
  type        = list(string)
  default     = ["10.1.1.0/24", "10.1.2.0/24"]
}

variable "spoke1_tgw_subnet_cidrs" {
  description = "Two TGW attachment subnet CIDRs for Spoke 1."
  type        = list(string)
  default     = ["10.1.11.0/24", "10.1.12.0/24"]
}

variable "spoke2_vpc_cidr" {
  description = "IPv4 CIDR for Spoke 2 VPC."
  type        = string
  default     = "10.2.0.0/16"
  validation {
    condition     = can(cidrnetmask(var.spoke2_vpc_cidr))
    error_message = "spoke2_vpc_cidr must be a valid IPv4 CIDR."
  }
}

variable "spoke2_app_subnet_cidrs" {
  description = "Two private application subnet CIDRs for Spoke 2."
  type        = list(string)
  default     = ["10.2.1.0/24", "10.2.2.0/24"]
}

variable "spoke2_tgw_subnet_cidrs" {
  description = "Two TGW attachment subnet CIDRs for Spoke 2."
  type        = list(string)
  default     = ["10.2.11.0/24", "10.2.12.0/24"]
}

variable "alb_ingress_cidr" {
  description = "Public client CIDR allowed to reach the ALB. Use your public IPv4 address with /32."
  type        = string
  validation {
    condition     = can(cidrnetmask(var.alb_ingress_cidr))
    error_message = "alb_ingress_cidr must be a valid IPv4 CIDR, preferably your public IP with /32."
  }
}

variable "alb_listener_port" {
  description = "Client-facing HTTP listener port on the ALB."
  type        = number
  default     = 8080
  validation {
    condition     = var.alb_listener_port >= 1 && var.alb_listener_port <= 65535
    error_message = "alb_listener_port must be between 1 and 65535."
  }
}

variable "application_port" {
  description = "HTTP port used by EC2 application services and ALB target groups."
  type        = number
  default     = 8080
  validation {
    condition     = var.application_port >= 1024 && var.application_port <= 65535
    error_message = "application_port must be an unprivileged TCP port between 1024 and 65535."
  }
}

variable "instance_type" {
  description = "EC2 instance type used in each Spoke."
  type        = string
  default     = "t3.micro"
}

variable "root_volume_size" {
  description = "Encrypted gp3 root volume size in GiB for each demo EC2 instance."
  type        = number
  default     = 8
  validation {
    condition     = var.root_volume_size >= 8 && var.root_volume_size <= 100
    error_message = "root_volume_size must be between 8 and 100 GiB."
  }
}

variable "ami_ssm_parameter_name" {
  description = "Public SSM parameter containing the current Amazon Linux 2023 x86_64 AMI ID."
  type        = string
  default     = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}
