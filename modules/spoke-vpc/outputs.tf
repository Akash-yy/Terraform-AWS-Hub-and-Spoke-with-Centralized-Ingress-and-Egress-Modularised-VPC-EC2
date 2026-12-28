output "vpc_id" {
  description = "ID of the Spoke VPC."
  value       = aws_vpc.this.id
}

output "app_subnet_ids" {
  description = "Map of Availability Zone to private application subnet ID."
  value       = { for az, subnet in aws_subnet.app : az => subnet.id }
  # Simple Expression: values(aws_subnet.app)[*].id
}

output "tgw_subnet_ids" {
  description = "Map of Availability Zone to TGW attachment subnet ID."
  value       = { for az, subnet in aws_subnet.tgw : az => subnet.id }
}

output "app_route_table_ids" {
  description = "Map of Availability Zone to private application route table ID."
  value       = { for az, route_table in aws_route_table.app : az => route_table.id }
}

output "tgw_route_table_ids" {
  description = "Map of Availability Zone to TGW attachment subnet route table ID."
  value       = { for az, route_table in aws_route_table.tgw : az => route_table.id }
}
