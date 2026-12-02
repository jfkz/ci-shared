#!/usr/bin/env bash
# Optional: CLI path. The manual path (1Password app, no CLI login) is in README.md.
# One-time setup of the 1Password side:
#   vault `ci-shared` + items vercel/credential, railway/credential
#   service account `github-ci` (read-only on that vault)
#   its token saved into $ADMIN_VAULT (item `github-ci service account`) so rollout.sh can reuse it.
#
# Usage:  eval "$(op signin --account <shorthand>)"   # a human account, not a service account
#         ADMIN_VAULT=Private ./scripts/setup-1password.sh
#
# Secrets never go into a command line or the terminal: they are read with `read -s`
# and passed to `op` over stdin.
set -euo pipefail
VAULT=ci-shared
SA_NAME=github-ci
ADMIN_VAULT=${ADMIN_VAULT:-Private}
SA_ITEM="github-ci service account"

op whoami >/dev/null || { echo "Sign in first: eval \"\$(op signin)\"" >&2; exit 1; }
[ -n "${OP_SERVICE_ACCOUNT_TOKEN:-}" ] && { echo "Unset OP_SERVICE_ACCOUNT_TOKEN: setup needs a human account" >&2; exit 1; }

if op vault get "$VAULT" >/dev/null 2>&1; then
  echo "vault $VAULT: exists"
else
  op vault create "$VAULT" --description "Deploy tokens shared by GitHub Actions" >/dev/null
  echo "vault $VAULT: created"
fi

# make_token_item <title> <prompt>
make_token_item() {
  local title=$1 prompt=$2 val
  if op item get "$title" --vault "$VAULT" >/dev/null 2>&1; then
    echo "item $VAULT/$title: exists (edit it in the app to change the token)"
    return
  fi
  read -rsp "$prompt (empty = skip): " val; echo
  [ -z "$val" ] && { echo "item $VAULT/$title: skipped"; return; }
  printf '%s' "$val" | jq -Rs --arg t "$title" \
    '{title:$t, category:"API_CREDENTIAL", fields:[{id:"credential",label:"credential",type:"CONCEALED",value:.}]}' \
    | op item create --vault "$VAULT" - >/dev/null
  unset val
  echo "item $VAULT/$title: created"
}
make_token_item vercel  "Vercel token (vercel.com/account/tokens)"
make_token_item railway "Railway token (railway.com/account/tokens, account or team token)"

if op item get "$SA_ITEM" --vault "$ADMIN_VAULT" >/dev/null 2>&1; then
  echo "service account token: already saved in $ADMIN_VAULT/$SA_ITEM, not creating a new one"
else
  # The token is shown only once: pipe it straight into an item, never to the terminal.
  op service-account create "$SA_NAME" --vault "$VAULT:read_items" --raw \
    | jq -Rs --arg t "$SA_ITEM" \
      '{title:$t, category:"API_CREDENTIAL", fields:[{id:"credential",label:"credential",type:"CONCEALED",value:(.|rtrimstr("\n"))}]}' \
    | op item create --vault "$ADMIN_VAULT" - >/dev/null
  echo "service account $SA_NAME: created, token saved in $ADMIN_VAULT/$SA_ITEM"
fi

# Check the service account can read the vault (prints nothing secret).
OP_SERVICE_ACCOUNT_TOKEN=$(op read "op://$ADMIN_VAULT/$SA_ITEM/credential") \
  op item list --vault "$VAULT" --format json | jq -r '"service account sees: " + ([.[].title] | join(", "))'

echo "Next: ./scripts/rollout.sh"
