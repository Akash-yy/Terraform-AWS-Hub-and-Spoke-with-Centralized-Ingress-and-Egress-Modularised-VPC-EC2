variable "name_prefix" {
  type = string
}

variable "spoke_name" {
  type = string
}

variable "instance_suffix" {
  type = string
}

variable "ami_id" {
  type = string
}

variable "instance_type" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "security_group_id" {
  type = string
}

variable "instance_profile_name" {
  type = string
}

variable "application_port" {
  type = number
}

variable "root_volume_size" {
  type = number
}
