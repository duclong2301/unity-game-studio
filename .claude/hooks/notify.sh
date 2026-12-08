#!/usr/bin/env bash
# Notification hook — fires when Claude Code sends a notification
# Shows a desktop notification: macOS (osascript), Linux (notify-send), Windows (PowerShell)

# Read notification JSON from stdin
INPUT=$(cat)

# Extract message — try jq first, fall back to grep
if command -v jq &>/dev/null; then
  MESSAGE=$(echo "$INPUT" | jq -r '.message // empty' 2>/dev/null)
fi
if [ -z "$MESSAGE" ]; then
  MESSAGE=$(echo "$INPUT" | grep -oE '"message":"[^"]*"' | sed 's/"message":"//;s/"//')
fi
if [ -z "$MESSAGE" ]; then
  MESSAGE="Claude Code needs your attention"
fi

MESSAGE_SHORT=$(printf '%s' "$MESSAGE" | head -c 200)

case "$(uname -s 2>/dev/null)" in
  Darwin)
    # Escape backslashes and double quotes for AppleScript string embedding
    MESSAGE_AS=$(printf '%s' "$MESSAGE_SHORT" | sed 's/\\/\\\\/g; s/"/\\"/g')
    osascript -e "display notification \"$MESSAGE_AS\" with title \"Claude Code\"" >/dev/null 2>&1 &
    ;;
  Linux)
    command -v notify-send &>/dev/null && notify-send "Claude Code" "$MESSAGE_SHORT" >/dev/null 2>&1 &
    ;;
  MINGW*|MSYS*|CYGWIN*)
    # Escape single quotes for PowerShell string embedding
    MESSAGE_PS=$(printf '%s' "$MESSAGE_SHORT" | sed "s/'/''/g")
    powershell.exe -NonInteractive -WindowStyle Hidden -Command "
      Add-Type -AssemblyName System.Windows.Forms
      \$notify = New-Object System.Windows.Forms.NotifyIcon
      \$notify.Icon = [System.Drawing.SystemIcons]::Information
      \$notify.BalloonTipTitle = 'Claude Code'
      \$notify.BalloonTipText = '$MESSAGE_PS'
      \$notify.Visible = \$true
      \$notify.ShowBalloonTip(5000)
      Start-Sleep -Seconds 6
      \$notify.Dispose()
    " 2>/dev/null &
    ;;
esac

echo "Notification: $MESSAGE_SHORT"
exit 0
