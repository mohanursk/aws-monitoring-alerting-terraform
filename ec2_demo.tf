############################
# Demo EC2 instance with CloudWatch Agent
# (memory, disk and app-log collection)
############################
locals {
  name_prefix   = "${var.project_name}-${var.environment}"
  app_log_group = "/${var.project_name}/${var.environment}/app"
}

data "aws_ssm_parameter" "al2023_ami" {
  count = var.create_demo_ec2 ? 1 : 0
  name  = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_vpc" "default" {
  count   = var.create_demo_ec2 ? 1 : 0
  default = true
}

# --- CloudWatch Agent configuration, stored in SSM Parameter Store ---
resource "aws_ssm_parameter" "cw_agent_config" {
  count = var.create_demo_ec2 ? 1 : 0
  # Must start with "AmazonCloudWatch-" so the managed CloudWatchAgentServerPolicy can read it.
  name = "AmazonCloudWatch-${local.name_prefix}-agent-config"
  type = "String"

  value = jsonencode({
    agent = {
      metrics_collection_interval = 60
      run_as_user                 = "root"
    }
    metrics = {
      namespace = "CWAgent"
      append_dimensions = {
        InstanceId = "$${aws:InstanceId}"
      }
      # Roll metrics up so alarms can use simple dimensions.
      aggregation_dimensions = [["InstanceId"], ["InstanceId", "path"]]
      metrics_collected = {
        mem = {
          measurement = ["mem_used_percent"]
        }
        disk = {
          measurement = ["used_percent"]
          resources   = ["/"]
        }
      }
    }
    logs = {
      logs_collected = {
        files = {
          collect_list = [
            {
              file_path       = "/var/log/app.log"
              log_group_name  = local.app_log_group
              log_stream_name = "{instance_id}"
            }
          ]
        }
      }
    }
  })
}

# --- IAM: SSM Session Manager + CloudWatch Agent ---
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "demo" {
  count              = var.create_demo_ec2 ? 1 : 0
  name               = "${local.name_prefix}-demo-ec2"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "demo_cw_agent" {
  count      = var.create_demo_ec2 ? 1 : 0
  role       = aws_iam_role.demo[0].name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy_attachment" "demo_ssm" {
  count      = var.create_demo_ec2 ? 1 : 0
  role       = aws_iam_role.demo[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "demo" {
  count = var.create_demo_ec2 ? 1 : 0
  name  = "${local.name_prefix}-demo-ec2"
  role  = aws_iam_role.demo[0].name
}

# --- Security group: no inbound at all (use SSM Session Manager instead of SSH) ---
resource "aws_security_group" "demo" {
  count       = var.create_demo_ec2 ? 1 : 0
  name        = "${local.name_prefix}-demo-ec2"
  description = "Demo instance - no inbound, all outbound"
  vpc_id      = data.aws_vpc.default[0].id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "demo" {
  count                  = var.create_demo_ec2 ? 1 : 0
  ami                    = data.aws_ssm_parameter.al2023_ami[0].value
  instance_type          = var.demo_instance_type
  iam_instance_profile   = aws_iam_instance_profile.demo[0].name
  vpc_security_group_ids = [aws_security_group.demo[0].id]
  monitoring             = true # 1-minute EC2 basic metrics

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = <<-EOF
    #!/bin/bash
    set -euxo pipefail
    dnf install -y amazon-cloudwatch-agent
    touch /var/log/app.log && chmod 644 /var/log/app.log
    /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
      -a fetch-config -m ec2 -s -c ssm:${aws_ssm_parameter.cw_agent_config[0].name}
  EOF

  user_data_replace_on_change = true

  tags = {
    Name = "${local.name_prefix}-demo"
  }

  depends_on = [
    aws_iam_role_policy_attachment.demo_cw_agent,
    aws_iam_role_policy_attachment.demo_ssm,
  ]
}
