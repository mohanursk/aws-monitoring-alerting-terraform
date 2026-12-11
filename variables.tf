############################
# General
############################
variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "ap-south-1" # Mumbai
}

variable "project_name" {
  description = "Prefix used for resource names."
  type        = string
  default     = "monitoring-alerting"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)."
  type        = string
  default     = "dev"
}

############################
# Notifications
############################
variable "alert_emails" {
  description = "Email addresses that receive alerts. Each must confirm the SNS subscription from their inbox."
  type        = list(string)
  default     = []
}

variable "sms_phone_numbers" {
  description = "Phone numbers in E.164 format (+919876543210). Note: SMS to India requires DLT registration and new AWS accounts start in the SMS sandbox."
  type        = list(string)
  default     = []
}

variable "enable_slack" {
  description = "Create the Lambda function that forwards alerts to Slack."
  type        = bool
  default     = false
}

variable "slack_webhook_url" {
  description = "Slack incoming webhook URL. Required when enable_slack = true. Pass via TF_VAR_slack_webhook_url, never commit it."
  type        = string
  default     = ""
  sensitive   = true
}

############################
# What to monitor
############################
variable "create_demo_ec2" {
  description = "Create a small demo EC2 instance (with CloudWatch Agent) to monitor."
  type        = bool
  default     = true
}

variable "demo_instance_type" {
  description = "Instance type for the demo EC2 instance."
  type        = string
  default     = "t3.micro"
}

variable "existing_ec2_instances" {
  description = "Existing instances to monitor, as { name = instance_id }. Memory/disk alarms need the CloudWatch Agent installed on them."
  type        = map(string)
  default     = {}
}

variable "rds_instance_id" {
  description = "RDS DB instance identifier to monitor. Leave empty to skip RDS alarms."
  type        = string
  default     = ""
}

variable "alb_arn_suffix" {
  description = "ALB arn_suffix (e.g. app/my-alb/50dc6c495c0c9188) to monitor. Leave empty to skip ALB alarms."
  type        = string
  default     = ""
}

############################
# Thresholds
############################
variable "cpu_threshold_percent" {
  type    = number
  default = 80
}

variable "memory_threshold_percent" {
  type    = number
  default = 80
}

variable "disk_threshold_percent" {
  type    = number
  default = 85
}

variable "rds_free_storage_threshold_bytes" {
  type    = number
  default = 5368709120 # 5 GiB
}

variable "rds_connections_threshold" {
  type    = number
  default = 80
}

variable "alb_5xx_threshold" {
  description = "ALB-generated 5XX responses per 5 minutes."
  type        = number
  default     = 10
}

variable "alb_latency_threshold_seconds" {
  type    = number
  default = 2
}

variable "app_error_threshold" {
  description = "Number of ERROR log lines per 5 minutes that triggers an alarm."
  type        = number
  default     = 5
}

variable "log_retention_days" {
  type    = number
  default = 14
}
