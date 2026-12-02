# ci-shared

Shared deploy tokens (Vercel, Railway) for GitHub Actions, kept in one 1Password vault and read
by a read-only 1Password service account. Each GitHub org (or repo) holds only the service account
token as `OP_SERVICE_ACCOUNT_TOKEN`; the deploy tokens themselves live in 1Password.

## Setup by hand (no 1Password CLI login)

### 1. Vault and items (1Password app or 1password.com)

1. **New Vault** → name `ci-shared`.
2. In `ci-shared`, **New Item → API Credential**, title `vercel`. Paste the Vercel token
   (vercel.com/account/tokens) into the **credential** field. Save.
3. Same for title `railway` with a Railway token (railway.com/account/tokens).

Titles and the field name matter: workflows read `op://ci-shared/vercel/credential` and
`op://ci-shared/railway/credential`.

### 2. Service account (1password.com)

1. **Developer → Directory → Service Accounts** (or Developer → Infrastructure Secrets → *Create a
   Service Account*).
2. Name `github-ci`. Vault access: only `ci-shared`, permission **Read Items** only.
3. Create. The token (`ops_…`) is shown **once**: choose **Save in 1Password** and put it in your own
   vault (e.g. `Private`, item `github-ci service account`). It is needed again for every rollout or
   rotation.

### 3. Put the token into GitHub

```bash
gh auth refresh -h github.com -s admin:org    # once: org secrets need admin:org
cp orgs.example.txt orgs.txt                  # list your orgs / repos
./scripts/rollout.sh                          # paste the ops_… token at the hidden prompt
```

`rollout.sh` sets an org secret for each org and, on GitHub Free (where private repos cannot read
org secrets), a repo secret in every private non-archived repo. The token goes to `gh` over stdin,
never into a command line or the terminal. If the `op` CLI is installed it also checks, with the
service account token only, that the vault is readable (prints item titles, not values).

Re-run it to add new orgs/repos or after rotating the token.

## Use in a workflow

See [examples/deploy-vercel.yml](examples/deploy-vercel.yml):

```yaml
- uses: jfkz/ci-shared/.github/actions/shared-secrets@v1
  with:
    token: ${{ secrets.OP_SERVICE_ACCOUNT_TOKEN }}
# then $VERCEL_TOKEN and $RAILWAY_TOKEN are set (masked) for the next steps
```

If an org only allows its own actions, allow `jfkz/ci-shared/*` and `1password/load-secrets-action@*`
in the org's Settings → Actions → General.

## CLI alternative

`scripts/setup-1password.sh` does steps 1–2 with a signed-in `op` CLI (human account).
