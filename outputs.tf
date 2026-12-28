output "alb_dns_name" {
  description = "Public DNS name of the centralized Application Load Balancer."
  value       = aws_lb.hub.dns_name
}

output "alb_url" {
  description = "Base URL for the centralized ALB demo listener."
  value       = "http://${aws_lb.hub.dns_name}:${var.alb_listener_port}"
}

output "transit_gateway_id" {
  description = "ID of the central Transit Gateway."
  value       = aws_ec2_transit_gateway.main.id
}

output "hub_vpc_id" {
  description = "ID of the Hub VPC."
  value       = aws_vpc.hub.id
}

output "spoke1_vpc_id" {
  description = "ID of Spoke 1 VPC."
  value       = module.spoke1.vpc_id
}

output "spoke2_vpc_id" {
  description = "ID of Spoke 2 VPC."
  value       = module.spoke2.vpc_id
}

output "spoke1_instance_id" {
  description = "ID of the Spoke 1 demo EC2 instance."
  value       = module.spoke1_web.instance_id
}

output "spoke2_instance_id" {
  description = "ID of the Spoke 2 demo EC2 instance."
  value       = module.spoke2_web.instance_id
}

output "spoke1_instance_private_ip" {
  description = "Private IP of the Spoke 1 demo EC2 instance."
  value       = module.spoke1_web.private_ip
}

output "spoke2_instance_private_ip" {
  description = "Private IP of the Spoke 2 demo EC2 instance."
  value       = module.spoke2_web.private_ip
}
