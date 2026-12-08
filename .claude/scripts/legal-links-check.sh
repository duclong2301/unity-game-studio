#!/usr/bin/env bash
# Check that a Unity game links a Privacy Policy and Terms in-app, and that the links are alive.
# Usage: bash .claude/scripts/legal-links-check.sh <unity-project-dir> [--store <privacy-url-declared-on-store>]
# Scans Assets/ (.cs, .prefab, .asset, .json) for URLs assigned to privacy/terms keys, then requests each URL.
# Exit 0 = both privacy and terms found and every URL returns 2xx/3xx · 1 = missing/empty/dead/mismatch · 2 = bad arguments.
# Part of .claude/docs/publish-process.md §2 (pre-flight).
set -uo pipefail
proj="${1:-}"; shift || true
store=""
[[ "${1:-}" == "--store" ]] && store="${2:-}"
[[ -d "$proj/Assets" ]] || { echo "usage: $0 <unity project dir> [--store <url>]" >&2; exit 2; }

# Fast fixed-string prefilter first (Assets/ can be hundreds of MB), then the regex on those files only.
cands=$(grep -rIlis -F -e privacy -e terms -e tos_url -e eula --include='*.cs' --include='*.prefab' --include='*.asset' \
  --include='*.json' "$proj/Assets" 2>/dev/null | grep -v -e '/Plugins/' -e '/ExternalDependencyManager/' -e '/Firebase/' -e '/GoogleMobileAds/')
scan() {  # $1 = regex for the key name → prints unique URLs found next to that key
  [[ -z "$cands" ]] && return
  tr '\n' '\0' <<< "$cands" | xargs -0 grep -hoiE \
    "($1)[A-Za-z_]*\"?[[:space:]]*[:=][[:space:]]*\"?https?://[^\"' ,;)]+" 2>/dev/null \
    | grep -oE 'https?://[^"'"'"' ,;)]+' | sort -u
}
priv=$(scan 'privacy_?policy_?url|privacyurl|privacy_url|policyurl')
terms=$(scan 'terms_?url|termsofuse_?url|terms_?of_?service_?url|tos_?url|eula_?url')

fail=0
check() {  # $1 label, $2 urls
  if [[ -z "$2" ]]; then echo "❌ $1: no URL found in Assets/ (not linked, or empty)"; fail=1; return; fi
  while read -r u; do
    code=$(curl -s -o /dev/null -w '%{http_code}' -L --max-time 15 "$u")
    if [[ "$code" =~ ^[23] ]]; then echo "✅ $1: $u ($code)"; else echo "❌ $1: $u returned $code"; fail=1; fi
  done <<< "$2"
}
check "Privacy Policy" "$priv"
check "Terms" "$terms"
if [[ -n "$store" ]]; then
  if grep -qxF "$store" <<< "$priv"; then echo "✅ Store privacy URL matches the in-app URL"
  else echo "⚠️  Store privacy URL ($store) differs from the in-app URL"; fail=1; fi
fi
echo "Reminder: open the game and tap the Privacy/Terms buttons in Settings — this script only reads configuration."
exit $fail
