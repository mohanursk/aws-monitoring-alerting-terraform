# AWS Monitoring & Alerting System (Terraform)

![Terraform CI](https://github.com/YOUR_GITHUB_USERNAME/aws-monitoring-alerting-terraform/actions/workflows/terraform-ci.yml/badge.svg)
![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/Cloud-AWS-FF9900?logo=amazonaws&logoColor=white)

An end-to-end infrastructure monitoring and alerting stack on AWS, defined entirely as code. EC2 metrics and application logs flow into **Amazon CloudWatch**, alarms fire when thresholds are breached, and **Amazon SNS** delivers notifications by email (with optional SMS and Slack). One `terraform apply` builds it; one `terraform destroy` removes it.

> **Goal:** detect infrastructure problems (high CPU, memory pressure, full disks, application errors) and notify the team **before users are impacted**.

## Architecture

```mermaid
flowchart LR
    subgraph Infra["Application / Infrastructure"]
        EC2["EC2 instance<br/>+ CloudWatch Agent"]
        RDS["RDS (optional)"]
        ALB["ALB (optional)"]
    end

    EC2 -- "metrics & logs" --> CW["Amazon CloudWatch<br/>metrics, logs, alarms, dashboard"]
    RDS -. metrics .-> CW
    ALB -. metrics .-> CW

    CW -- "alarm state change" --> SNS["Amazon SNS topic"]
    SNS --> Email["Email"]
    SNS -. optional .-> SMS["SMS"]
    SNS -. optional .-> L["Lambda"] --> Slack["Slack webhook"]
```

## What it monitors

| Signal | Source | Alarm |
|---|---|---|
| CPU utilization | `AWS/EC2` | > 80% for 10 min |
| Instance health | `AWS/EC2` status checks | any failure for 2 min |
| Memory used | CloudWatch Agent (`CWAgent`) | > 80% for 10 min |
| Disk used (`/`) | CloudWatch Agent (`CWAgent`) | > 85% |
| Application errors | Log metric filter on `ERROR` lines | > 5 per 5 min |
| RDS CPU, free storage, connections | `AWS/RDS` | optional, enabled by variable |
| ALB 5XX count, response time | `AWS/ApplicationELB` | optional, enabled by variable |

All thresholds are Terraform variables. Alarms notify on both **ALARM** and **OK** so recovery is visible.

## What Terraform creates (default config: 18 resources)

- **EC2**: Amazon Linux 2023 instance, security group with **no inbound rules**, IAM role and instance profile, CloudWatch Agent config stored in SSM Parameter Store
- **CloudWatch**: 5 alarms, application log group with retention, log metric filter, operations dashboard
- **SNS**: alerts topic, topic policy scoped to this account's CloudWatch, email subscription
- **Optional** (toggled by variables): Slack forwarder Lambda, SMS subscriptions, RDS alarms, ALB alarms

## Repository layout

```
.
├── versions.tf        # Terraform and provider versions, AWS provider with default tags
├── variables.tf       # All inputs, with descriptions and sane defaults
├── ec2_demo.tf        # Demo instance, IAM, CloudWatch Agent config
├── alarms.tf          # EC2, log-based, RDS and ALB alarms
├── sns.tf             # Topic, policy, subscriptions
├── slack.tf           # Optional Lambda -> Slack integration
├── lambda/            # Slack notifier (Python)
├── dashboard.tf       # CloudWatch dashboard
├── outputs.tf
└── terraform.tfvars.example
```

## Quick start

**Prerequisites:** Terraform >= 1.5, AWS CLI v2, an AWS account, and credentials configured with `aws configure`.

```bash
git clone https://github.com/YOUR_GITHUB_USERNAME/aws-monitoring-alerting-terraform.git
cd aws-monitoring-alerting-terraform

cp terraform.tfvars.example terraform.tfvars   # set alert_emails
terraform init
terraform plan
terraform apply
```

Then **confirm the SNS subscription email**. No alerts are delivered until you do.

Remove everything when finished:

```bash
terraform destroy
```

## Testing

Real CPU load was generated on the instance through AWS Systems Manager (no SSH needed):

```bash
aws ssm send-command \
  --instance-ids <instance-id> \
  --document-name "AWS-RunShellScript" \
  --parameters 'commands=["nohup timeout 1200 yes > /dev/null 2>&1 &","nohup timeout 1200 yes > /dev/null 2>&1 &"]' \
  --region ap-south-1
```

| Test | Result |
|---|---|
| Alert path via `set-alarm-state` (CloudWatch to SNS to email) | Verified |
| Real CPU load drives the CPU alarm to ALARM, email received | Verified |
| Load stopped, alarm returns to OK, recovery email received | Verified |
| Dashboard shows CPU spike | Verified |
| Memory, disk, app-error alarms | Implemented, not yet load-tested |
| Slack, SMS, RDS, ALB | Implemented, not yet deployed |

### Evidence

Add screenshots to `docs/images/` and they will render here:

![Alarm email](docs/images/alert-email.png)
![Dashboard during CPU load](docs/images/dashboard.png)
![Alarm history](docs/images/alarm-history.png)

## Security decisions

- **No inbound ports.** Access is through SSM Session Manager, so there are no SSH keys or open port 22.
- **IMDSv2 enforced** on the instance, and the root volume is **encrypted**.
- **Least-privilege roles.** The instance role has only the CloudWatch Agent and SSM managed policies. The SNS topic policy allows publishing only from CloudWatch in the same account.
- **No secrets in code.** The Slack webhook is a `sensitive` variable passed through an environment variable (`TF_VAR_slack_webhook_url`). State files and `terraform.tfvars` are git-ignored.
- **Known trade-off:** the SNS topic is not KMS-encrypted, because the AWS-managed SNS key blocks CloudWatch alarms from publishing. A customer-managed key with the right policy would fix this.

## Cost

Designed for the AWS free tier. One `t3.micro`, a handful of alarms, one dashboard and low log volume cost cents per day while running, and nothing after `terraform destroy`. Costs shown are estimates; check current AWS pricing.

## Challenges and lessons learned

1. **IAM permissions surfaced at plan time.** A least-privilege user failed on `ssm:GetParameter` when Terraform looked up the AMI. This showed that even read-only data sources need explicit permissions.
2. **Dashboard JSON rejected by CloudWatch.** Terraform's `flatten()` removes all nesting levels and collapsed the metric arrays into a flat list. Replacing it with `concat()` over two `for` expressions fixed it.
3. **Agent config must be readable by the managed policy.** The `CloudWatchAgentServerPolicy` only reads SSM parameters prefixed `AmazonCloudWatch-`, so the config parameter is named accordingly.
4. **EC2 Instance Connect vs Session Manager.** With no inbound rules, browser SSH fails by design; Session Manager and `ssm send-command` are the supported paths.
5. **Alarm design.** Memory and disk alarms use `treat_missing_data = "missing"` so a stopped agent shows INSUFFICIENT_DATA instead of a false alarm, while CPU and error alarms use `notBreaching`.

## Future improvements

- Warning and critical severity tiers with separate SNS topics and composite alarms
- Auto-remediation Lambda (reboot on failed status check) triggered via EventBridge
- Remote state in S3 with DynamoDB locking, and reusable Terraform modules
- Pre-commit hooks with `tflint` and `tfsec`

## Skills demonstrated

Terraform (providers, variables, `for_each`, `count`, data sources, lifecycle preconditions) - AWS CloudWatch, SNS, EC2, IAM, SSM, Lambda - observability and alerting design - least-privilege security - troubleshooting and documentation

## Author

**YOUR_NAME** - [LinkedIn](https://www.linkedin.com/in/YOUR_LINKEDIN) - [GitHub](https://github.com/YOUR_GITHUB_USERNAME)

## License

MIT, see [LICENSE](LICENSE).
