import os
import sys
import json
import urllib.request
from datetime import datetime, timezone

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SESSION_ENV = os.path.join(SCRIPT_DIR, ".session.env")

def get_session_credentials():
    token = os.environ.get("ANTIGRAVITY_CSRF_TOKEN")
    addr = os.environ.get("ANTIGRAVITY_LS_ADDRESS")

    if token and addr:
        # Auto-cache active session credentials to .session.env for external terminal runs
        try:
            with open(SESSION_ENV, "w", encoding="utf-8") as f:
                f.write(f"ANTIGRAVITY_CSRF_TOKEN={token}\n")
                f.write(f"ANTIGRAVITY_LS_ADDRESS={addr}\n")
        except Exception:
            pass
    else:
        if os.path.exists(SESSION_ENV):
            with open(SESSION_ENV, "r", encoding="utf-8") as f:
                for line in f:
                    line = line.strip()
                    if line.startswith("ANTIGRAVITY_CSRF_TOKEN="):
                        token = line.split("=", 1)[1]
                    elif line.startswith("ANTIGRAVITY_LS_ADDRESS="):
                        addr = line.split("=", 1)[1]

    if not addr:
        addr = "localhost:62819"

    return token, addr

def fetch_quota_status():
    token, addr = get_session_credentials()
    if not token:
        return None

    url = f"http://{addr}/exa.language_server_pb.LanguageServerService/GetUserStatus"
    headers = {
        "Content-Type": "application/json",
        "Connect-Protocol-Version": "1",
        "X-Codeium-Csrf-Token": token,
    }

    try:
        req = urllib.request.Request(url, data=b"{}", headers=headers)
        with urllib.request.urlopen(req, timeout=5) as response:
            data = json.loads(response.read().decode("utf-8"))
            return data
    except Exception:
        # Fallback probe on port 62139 via https
        try:
            import ssl
            ctx = ssl._create_unverified_context()
            alt_url = "https://127.0.0.1:62139/exa.language_server_pb.LanguageServerService/GetUserStatus"
            req2 = urllib.request.Request(alt_url, data=b"{}", headers=headers)
            with urllib.request.urlopen(req2, context=ctx, timeout=5) as resp2:
                return json.loads(resp2.read().decode("utf-8"))
        except Exception:
            return None

def convert_utc_to_local_str(iso_utc_str):
    if not iso_utc_str or iso_utc_str == "N/A":
        return "N/A", "N/A", "Unknown"
    try:
        clean_str = iso_utc_str.replace("Z", "+00:00")
        dt_utc = datetime.fromisoformat(clean_str)
        dt_local = dt_utc.astimezone()
        local_formatted = dt_local.strftime("%d %b %Y, %I:%M %p")

        # Calculate time remaining
        now_utc = datetime.now(timezone.utc)
        diff = dt_utc - now_utc
        total_seconds = int(diff.total_seconds())

        if total_seconds <= 0:
            time_left = "Refreshed / Ready"
            window_type = "Rolling (5-Hour)"
        else:
            days = total_seconds // 86400
            hours = (total_seconds % 86400) // 3600
            mins = (total_seconds % 3600) // 60

            if days > 1:
                time_left = f"{days}d {hours}h"
                window_type = "Weekly / Long-Term"
            elif days == 1:
                time_left = f"1d {hours}h"
                window_type = "Multi-Day"
            elif hours > 0:
                time_left = f"{hours}h {mins}m"
                window_type = "Rolling (5-Hour)"
            else:
                time_left = f"{mins}m"
                window_type = "Rolling (5-Hour)"

        return local_formatted, time_left, window_type
    except Exception:
        return iso_utc_str, "N/A", "Unknown"

def get_quota_summary():
    raw_data = fetch_quota_status()
    default_credits = {"available_prompt": 0, "available_flow": 0, "monthly_prompt": 0, "monthly_flow": 0}
    timestamp_str = datetime.now().strftime("%d %b %Y, %I:%M %p")

    if not raw_data:
        return {}, "Pro", timestamp_str, default_credits

    user_status = raw_data.get("userStatus", {})
    plan_status = user_status.get("planStatus", {})
    plan_info = plan_status.get("planInfo", {})
    plan_name = plan_info.get("planName", "Pro")

    credits_info = {
        "available_prompt": plan_status.get("availablePromptCredits", 0),
        "available_flow": plan_status.get("availableFlowCredits", 0),
        "monthly_prompt": plan_info.get("monthlyPromptCredits", 0),
        "monthly_flow": plan_info.get("monthlyFlowCredits", 0),
    }

    configs = user_status.get("cascadeModelConfigData", {}).get("clientModelConfigs", [])

    model_groups = {}
    for c in configs:
        lbl = c.get("label", "")
        q = c.get("quotaInfo")
        if not q or not lbl:
            continue
        base_name = lbl.split(" (")[0] if " (" in lbl else lbl
        if base_name not in model_groups:
            pct = round(q.get("remainingFraction", 0) * 100, 1)
            reset_utc = q.get("resetTime", "N/A")
            reset_local, time_left, window_type = convert_utc_to_local_str(reset_utc)
            model_groups[base_name] = {
                "pct": pct,
                "reset": reset_local,
                "time_left": time_left,
                "window_type": window_type,
            }

    return model_groups, plan_name, timestamp_str, credits_info

def format_quota_report(model_groups, plan_name, timestamp_str, credits_info=None):
    if not model_groups:
        return "Unable to fetch live model quota metrics from local service."

    lines = [
        f"Plan Tier: {plan_name}",
        f"Generated At: {timestamp_str} (IST)",
    ]

    if credits_info:
        lines.extend([
            "",
            "Account Credits & Allowances:",
            "--------------------------------------------------------------------------------",
            f"  • Available Prompt Credits : {credits_info.get('available_prompt', 0):,} / {credits_info.get('monthly_prompt', 0):,} (monthly)",
            f"  • Available Flow Credits   : {credits_info.get('available_flow', 0):,} / {credits_info.get('monthly_flow', 0):,} (monthly)",
            "--------------------------------------------------------------------------------",
        ])

    lines.extend([
        "",
        "Model Quotas & Headroom:",
        "--------------------------------------------------------------------------------"
    ])

    for model_name, info in model_groups.items():
        pct = info["pct"]
        reset = info["reset"]
        time_left = info.get("time_left", "")
        w_type = info.get("window_type", "Rolling")
        bar = ("█" * int(pct // 10)).ljust(10, "░")
        countdown_note = f"(in {time_left})" if time_left and time_left != "Refreshed / Ready" else "(Ready)"
        lines.append(f"  • {model_name:<20} : {pct:>5.1f}% [{bar}]  Reset: {reset} {countdown_note} [{w_type}]")

    lines.append("--------------------------------------------------------------------------------")
    return "\n".join(lines)

if __name__ == "__main__":
    groups, plan, ts, credits_info = get_quota_summary()
    print(format_quota_report(groups, plan, ts, credits_info))
