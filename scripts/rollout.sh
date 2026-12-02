#!/usr/bin/env bash
# Puts OP_SERVICE_ACCOUNT_TOKEN into every target listed in orgs.txt (format: orgs.example.txt):
#   <org>              -> org secret (visibility all). On GitHub Free private repos cannot
#                         read org secrets, so for a Free org the secret is also set in every
#                         private, non-archived repo of that org.
#   repo:<owner/name>  -> repo secret (personal accounts have no org secrets)
#
# The service account token is pasted at a hidden prompt (copy it from 1Password) and passed
# to gh over stdin: it never lands in a command line, shell history or the terminal.
# No 1Password login in the CLI is needed. Safe to re-run (also how to rotate the token).
#
# Usage: ./scripts/rollout.sh
# Needs gh scope admin:org for org secrets: gh auth refresh -h github.com -s admin:org
set -euo pipefail
LIST="$(dirname "$0")/../orgs.txt"
[ -f "$LIST" ] || { echo "no orgs.txt (see orgs.example.txt)" >&2; exit 1; }

read -rsp "Service account token (ops_..., input hidden): " TOKEN; echo
[[ $TOKEN == ops_* ]] || { echo "does not look like a service account token (ops_...)" >&2; exit 1; }

# Optional check: the token can read the ci-shared vault. Uses only the service account,
# not your own 1Password account; prints item titles, never values.
if command -v op >/dev/null; then
  OP_SERVICE_ACCOUNT_TOKEN=$TOKEN op item list --vault ci-shared --format json </dev/null \
    | jq -r '"service account sees: " + ([.[].title] | join(", "))' \
    || { echo "token cannot read vault ci-shared" >&2; exit 1; }
fi

set_repo() {
  echo "   repo $1"
  printf '%s' "$TOKEN" | gh secret set OP_SERVICE_ACCOUNT_TOKEN --repo "$1"
}

while read -r target _ <&3; do
  case "$target" in ''|'#'*) continue ;; esac
  if [[ $target == repo:* ]]; then
    echo "-> ${target}"
    set_repo "${target#repo:}"
    continue
  fi
  plan=$(gh api "orgs/$target" --jq '.plan.name // "unknown"' </dev/null)
  echo "-> org $target (plan: $plan)"
  printf '%s' "$TOKEN" | gh secret set OP_SERVICE_ACCOUNT_TOKEN --org "$target" --visibility all
  if [ "$plan" = free ]; then
    gh repo list "$target" --visibility private --no-archived --limit 1000 \
      --json nameWithOwner -q '.[].nameWithOwner' </dev/null \
      | while read -r repo; do set_repo "$repo"; done
  fi
done 3< "$LIST"
unset TOKEN
