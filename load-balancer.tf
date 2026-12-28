resource "aws_lb" "hub" {
  name                       = "${var.project_name}-alb"
  internal                   = false
  load_balancer_type         = "application"
  ip_address_type            = "ipv4"
  subnets                    = [for az in local.availability_zones : aws_subnet.hub_public[az].id]
  security_groups            = [aws_security_group.alb.id]
  drop_invalid_header_fields = true
  enable_deletion_protection = false
  tags                       = { Name = "${var.project_name}-alb" }
}

# ALB and target groups are in the Hub VPC. The IP targets are private RFC1918
# addresses in the remote Spoke VPCs and are reached through the Transit Gateway.
resource "aws_lb_target_group" "spoke1" {
  name        = "${var.project_name}-s1-tg"
  port        = var.application_port
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = aws_vpc.hub.id

  health_check {
    enabled             = true
    protocol            = "HTTP"
    port                = "traffic-port"
    path                = "/"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = { Name = "${var.project_name}-spoke1-tg" }
}

resource "aws_lb_target_group" "spoke2" {
  name        = "${var.project_name}-s2-tg"
  port        = var.application_port
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = aws_vpc.hub.id

  health_check {
    enabled             = true
    protocol            = "HTTP"
    port                = "traffic-port"
    path                = "/"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = { Name = "${var.project_name}-spoke2-tg" }
}

# Remote Spoke IP targets are outside the Hub target-group VPC scope. For
# these IP targets, AWS requires availability_zone = "all".
resource "aws_lb_target_group_attachment" "spoke1" {
  target_group_arn  = aws_lb_target_group.spoke1.arn
  target_id         = module.spoke1_web.private_ip
  port              = var.application_port
  availability_zone = "all"
}

resource "aws_lb_target_group_attachment" "spoke2" {
  target_group_arn  = aws_lb_target_group.spoke2.arn
  target_id         = module.spoke2_web.private_ip
  port              = var.application_port
  availability_zone = "all"
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.hub.arn
  port              = var.alb_listener_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.spoke1.arn
  }
}

resource "aws_lb_listener_rule" "spoke2_path" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 20

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.spoke2.arn
  }

  condition {
    path_pattern {
      values = ["/spoke2", "/spoke2/*"]
    }
  }
}
