# Antigravity Quota Refresh Email Trigger

This project monitors your local Antigravity quota lifecycle and sends an email to `sufiyan.sayed92@gmail.com` when your quota refreshes.

---

## 📁 Files in This Project
1. **[`config.ini`](file:///C:/Users/skamalud/OneDrive%20-%20Capgemini/Documents/Python-Project/Quota_trigger/config.ini)** - Contains email configuration and notification settings.
2. **[`notifier.py`](file:///C:/Users/skamalud/OneDrive%20-%20Capgemini/Documents/Python-Project/Quota_trigger/notifier.py)** - Core email sending engine using Gmail SMTP.
3. **[`monitor.py`](file:///C:/Users/skamalud/OneDrive%20-%20Capgemini/Documents/Python-Project/Quota_trigger/monitor.py)** - Real-time background daemon that detects `doRefreshQuota` events in Antigravity's local logs.
4. **[`timer_trigger.py`](file:///C:/Users/skamalud/OneDrive%20-%20Capgemini/Documents/Python-Project/Quota_trigger/timer_trigger.py)** - A 5-hour rolling countdown trigger (run whenever you finish a heavy session).

---

## 🔑 One-Time Setup: Generate a Google App Password
Since you are using a personal Gmail account (`sufiyan.sayed92@gmail.com`), Google requires a 16-character **App Password** for SMTP scripts:

1. Go to your **[Google Account Security](https://myaccount.google.com/security)** page.
2. Ensure **2-Step Verification** is turned ON.
3. Search for **App Passwords** (or visit: `https://myaccount.google.com/apppasswords`).
4. Enter an app name (e.g. `Antigravity Quota`) and click **Create**.
5. Copy the generated 16-character password (e.g. `abcd efgh ijkl mnop`).
6. Open **[`config.ini`](file:///C:/Users/skamalud/OneDrive%20-%20Capgemini/Documents/Python-Project/Quota_trigger/config.ini)** and paste it into `app_password`:
   ```ini
   app_password = "abcd efgh ijkl mnop"
   ```

---

## 🚀 How to Use

### 1. Instant Quota Email (PowerShell)
To fetch current quota metrics and dispatch an email instantly:
```powershell
.\send-instant-quota.ps1
```

### 2. Recurring Timer Loop (PowerShell)
To run a recurring timer loop that emails quota updates every 5 hours, custom hours, or weekly:
```powershell
# Default (every 5 hours)
.\start-quota-timer-loop.ps1

# Weekly recurring update (every 7 days / 168 hours)
.\start-quota-timer-loop.ps1 -Weekly

# Custom days (e.g., every 3 days)
.\start-quota-timer-loop.ps1 -Days 3

# Custom hours (e.g., every 2 hours)
.\start-quota-timer-loop.ps1 -Hours 2

# Send one instantly on start, then loop weekly
.\start-quota-timer-loop.ps1 -Weekly -SendOnStart
```

### 3. Real-Time Event Monitor
To listen continuously for Antigravity's quota reload events in the background:
```powershell
python "C:\Users\skamalud\OneDrive - Capgemini\Documents\Python-Project\Quota_trigger\monitor.py"
```
