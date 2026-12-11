############################
# CloudWatch dashboard
############################
locals {
  dash_cpu  = [for k, id in local.ec2_instances : ["AWS/EC2", "CPUUtilization", "InstanceId", id, { label = k }]]
  dash_mem  = [for k, id in local.ec2_instances : ["CWAgent", "mem_used_percent", "InstanceId", id, { label = k }]]
  dash_disk = [for k, id in local.ec2_instances : ["CWAgent", "disk_used_percent", "InstanceId", id, "path", "/", { label = k }]]
  dash_net = concat(
    [for k, id in local.ec2_instances : ["AWS/EC2", "NetworkIn", "InstanceId", id, { label = "${k} in" }]],
    [for k, id in local.ec2_instances : ["AWS/EC2", "NetworkOut", "InstanceId", id, { label = "${k} out" }]],
  )

  dash_common = {
    view   = "timeSeries"
    region = var.aws_region
    period = 300
    stat   = "Average"
  }
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${local.name_prefix}-overview"

  dashboard_body = jsonencode({
    widgets = [
      {
        type       = "metric", x = 0, y = 0, width = 12, height = 6
        properties = merge(local.dash_common, { title = "EC2 CPU utilization (%)", metrics = local.dash_cpu })
      },
      {
        type       = "metric", x = 12, y = 0, width = 12, height = 6
        properties = merge(local.dash_common, { title = "EC2 memory used (%)", metrics = local.dash_mem })
      },
      {
        type       = "metric", x = 0, y = 6, width = 12, height = 6
        properties = merge(local.dash_common, { title = "EC2 disk used (%) - /", metrics = local.dash_disk })
      },
      {
        type       = "metric", x = 12, y = 6, width = 12, height = 6
        properties = merge(local.dash_common, { title = "EC2 network in/out (bytes)", metrics = local.dash_net, stat = "Sum" })
      },
      {
        type = "metric", x = 0, y = 12, width = 12, height = 6
        properties = merge(local.dash_common, {
          title   = "Application ERROR log lines",
          metrics = [["${var.project_name}/${var.environment}", "AppErrorCount"]],
          stat    = "Sum"
        })
      },
      {
        type = "alarm", x = 12, y = 12, width = 12, height = 6
        properties = {
          title = "Alarm status"
          alarms = concat(
            [for a in aws_cloudwatch_metric_alarm.ec2_cpu : a.arn],
            [for a in aws_cloudwatch_metric_alarm.ec2_memory : a.arn],
            [for a in aws_cloudwatch_metric_alarm.ec2_disk : a.arn],
            [for a in aws_cloudwatch_metric_alarm.ec2_status_check : a.arn],
            [aws_cloudwatch_metric_alarm.app_errors.arn],
          )
        }
      },
    ]
  })

  lifecycle {
    precondition {
      condition     = length(local.ec2_instances) > 0
      error_message = "Set create_demo_ec2 = true or provide existing_ec2_instances so there is something to monitor."
    }
  }
}
