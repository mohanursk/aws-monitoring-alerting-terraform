"""Forward CloudWatch alarm notifications (delivered via SNS) to a Slack webhook."""
import json
import os
import urllib.request

WEBHOOK_URL = os.environ["SLACK_WEBHOOK_URL"]

COLORS = {"ALARM": "#d92d20", "OK": "#12b76a", "INSUFFICIENT_DATA": "#f79009"}
EMOJI = {"ALARM": ":rotating_light:", "OK": ":white_check_mark:", "INSUFFICIENT_DATA": ":grey_question:"}


def build_payload(sns_message: str, subject: str) -> dict:
    try:
        alarm = json.loads(sns_message)
    except json.JSONDecodeError:
        # Not a CloudWatch alarm payload - send as plain text.
        return {"text": f"*{subject or 'Notification'}*\n{sns_message}"}

    state = alarm.get("NewStateValue", "UNKNOWN")
    name = alarm.get("AlarmName", "unknown-alarm")
    return {
        "attachments": [
            {
                "color": COLORS.get(state, "#667085"),
                "title": f"{EMOJI.get(state, '')} {name} is {state}",
                "text": alarm.get("NewStateReason", ""),
                "fields": [
                    {"title": "Description", "value": alarm.get("AlarmDescription") or "-", "short": False},
                    {"title": "Region", "value": alarm.get("Region", "-"), "short": True},
                    {"title": "Account", "value": alarm.get("AWSAccountId", "-"), "short": True},
                ],
            }
        ]
    }


def handler(event, context):
    for record in event.get("Records", []):
        sns = record["Sns"]
        payload = build_payload(sns.get("Message", ""), sns.get("Subject", ""))
        req = urllib.request.Request(
            WEBHOOK_URL,
            data=json.dumps(payload).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=5) as resp:
            print(f"Slack responded {resp.status}")
    return {"status": "ok"}
