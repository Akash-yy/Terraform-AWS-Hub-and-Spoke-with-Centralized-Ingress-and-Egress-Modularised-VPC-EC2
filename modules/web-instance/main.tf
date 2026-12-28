resource "aws_instance" "this" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  iam_instance_profile        = var.instance_profile_name
  associate_public_ip_address = false

  user_data                   = templatefile("${path.module}/templates/user-data.sh.tftpl", {
    spoke_name       = var.spoke_name
    application_port = var.application_port
  })
  user_data_replace_on_change = true

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tags                        = {
    Name  = "${var.name_prefix}-${var.spoke_name}-${var.instance_suffix}-web"
    Role  = "demo-web"
    Spoke = var.spoke_name
  }
}
