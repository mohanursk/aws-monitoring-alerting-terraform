output "sns_topic_arn" {
  description = "SNS topic receiving all alarm notifications."
  value       = aws_sns_topic.alerts.arn
}

output "dashboard_url" {
  description = "CloudWatch dashboard."
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
}

output "demo_instance_id" {
  description = "Demo EC2 instance ID (connect with SSM Session Manager)."
  value       = var.create_demo_ec2 ? aws_instance.demo[0].id : null
}

output "monitored_instances" {
  value = local.ec2_instances
}

output "app_log_group" {
  value = aws_cloudwatch_log_group.app.name
}
