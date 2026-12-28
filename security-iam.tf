resource "aws_security_group" "alb" {
  name        = "${var.project_name}-alb-sg"
  description = "Allow approved clients to reach the ALB and ALB traffic to Spoke targets."
  vpc_id      = aws_vpc.hub.id

  ingress {
    description = "HTTP listener from approved client CIDR"
    from_port   = var.alb_listener_port
    to_port     = var.alb_listener_port
    protocol    = "tcp"
    cidr_blocks = [var.alb_ingress_cidr]
  }
  egress {
    description = "Application traffic to Spoke 1"
    from_port   = var.application_port
    to_port     = var.application_port
    protocol    = "tcp"
    cidr_blocks = [var.spoke1_vpc_cidr]
  }
  egress {
    description = "Application traffic to Spoke 2"
    from_port   = var.application_port
    to_port     = var.application_port
    protocol    = "tcp"
    cidr_blocks = [var.spoke2_vpc_cidr]
  }
  tags        = { Name = "${var.project_name}-alb-sg" }
}

resource "aws_security_group" "spoke1_web" {
  name        = "${var.project_name}-spoke1-web-sg"
  description = "Application port reachable only from Hub ALB subnet CIDRs."
  vpc_id      = module.spoke1.vpc_id
  ingress {
    description = "Application traffic from Hub ALB subnets"
    from_port   = var.application_port
    to_port     = var.application_port
    protocol    = "tcp"
    cidr_blocks = local.hub_public_subnet_cidrs
  }
  egress {
    description = "HTTPS to SSM and package repositories through centralized NAT"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags        = { Name = "${var.project_name}-spoke1-web-sg" }
}

resource "aws_security_group" "spoke2_web" {
  name        = "${var.project_name}-spoke2-web-sg"
  description = "Application port reachable only from Hub ALB subnet CIDRs."
  vpc_id      = module.spoke2.vpc_id
  ingress {
    description = "Application traffic from Hub ALB subnets"
    from_port   = var.application_port
    to_port     = var.application_port
    protocol    = "tcp"
    cidr_blocks = local.hub_public_subnet_cidrs
  }
  egress {
    description = "HTTPS to SSM and package repositories through centralized NAT"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags        = { Name = "${var.project_name}-spoke2-web-sg" }
}

resource "aws_iam_role" "ec2_ssm" {
  name               = "${var.project_name}-ec2-ssm-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags               = { Name = "${var.project_name}-ec2-ssm-role" }
}

resource "aws_iam_role_policy_attachment" "ec2_ssm" {
  role       = aws_iam_role.ec2_ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2_ssm" {
  name = "${var.project_name}-ec2-ssm-profile"
  role = aws_iam_role.ec2_ssm.name
}
