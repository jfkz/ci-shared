#!/usr/bin/env bash
# Puts OP_SERVICE_ACCOUNT_TOKEN into every target listed in orgs.txt (format: orgs.example.txt):
#   <org>              -> org secret (visibility all). On GitHub Free private repos cannot
#                         read org secrets, so for a Free org the secret is also set in every
#                         private, non-archived repo of that org.
#   repo:<owner/name>  -> repo secret (personal accounts have no org secrets)
# The token is read from 1Password (needs `op` signed in to the account that owns it) and
# passed to gh over stdin, never in a command line. Safe to re-run (also how to rotate).
#
# Usage: ADMIN_VAULT=Private ./scripts/rollout.sh
# Needs gh scope admin:org for org secrets: gh auth refresh -h github.com -s admin:org
set -euo pipefail
ADMIN_VAULT=${ADMIN_VAULT:-Private}
REF="op://$ADMIN_VAULT/github-ci service account/credential"

op read "$REF" >/dev/null || { echo "cannot read $REF (op signin?)" >&2; exit 1; }

set_repo() {
  echo "   repo $1"
  op read -n "$REF" </dev/null | gh secret set OP_SERVICE_ACCOUNT_TOKEN --repo "$1"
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
  op read -n "$REF" </dev/null | gh secret set OP_SERVICE_ACCOUNT_TOKEN --org "$target" --visibility all
  if [ "$plan" = free ]; then
    gh repo list "$target" --visibility private --no-archived --limit 1000 \
      --json nameWithOwner -q '.[].nameWithOwner' </dev/null \
      | while read -r repo; do set_repo "$repo"; done
  fi
done 3< "$(dirname "$0")/../orgs.txt"
