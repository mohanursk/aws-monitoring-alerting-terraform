############################
# Slack notifier (SNS -> Lambda -> Slack webhook)
############################
data "archive_file" "slack" {
  count       = var.enable_slack ? 1 : 0
  type        = "zip"
  source_file = "${path.module}/lambda/slack_notifier.py"
  output_path = "${path.module}/build/slack_notifier.zip"
}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "slack" {
  count              = var.enable_slack ? 1 : 0
  name               = "${var.project_name}-${var.environment}-slack-notifier"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

resource "aws_iam_role_policy_attachment" "slack_logs" {
  count      = var.enable_slack ? 1 : 0
  role       = aws_iam_role.slack[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_lambda_function" "slack" {
  count            = var.enable_slack ? 1 : 0
  function_name    = "${var.project_name}-${var.environment}-slack-notifier"
  role             = aws_iam_role.slack[0].arn
  handler          = "slack_notifier.handler"
  runtime          = "python3.12"
  timeout          = 10
  filename         = data.archive_file.slack[0].output_path
  source_code_hash = data.archive_file.slack[0].output_base64sha256

  environment {
    variables = {
      SLACK_WEBHOOK_URL = var.slack_webhook_url
    }
  }

  lifecycle {
    precondition {
      condition     = var.slack_webhook_url != ""
      error_message = "slack_webhook_url must be set when enable_slack = true."
    }
  }
}

resource "aws_lambda_permission" "sns_invoke_slack" {
  count         = var.enable_slack ? 1 : 0
  statement_id  = "AllowExecutionFromSNS"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.slack[0].function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alerts.arn
}
