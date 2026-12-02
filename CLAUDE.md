# ci-shared

Shared CI secrets setup for deploys from GitHub Actions to Vercel, Railway and a own server.
Only deploy access tokens are shared; per-project secrets stay in each repo's GitHub secrets.

## Design (decided)
- Source of truth: 1Password vault `ci-shared` (items: `vercel`/token, `railway`/token, `server`/private key).
- Service account `github-ci`, read-only on that vault. Its token = `OP_SERVICE_ACCOUNT_TOKEN`.
- Per GitHub org: one org secret `OP_SERVICE_ACCOUNT_TOKEN` (see scripts/rollout.sh, list orgs in orgs.txt).
- Workflows use the composite action `.github/actions/shared-secrets` (this repo must be public so other orgs can use it). Pin by tag/SHA.
- Secrets are NOT stored in Vercel: build in CI (`vercel build`, `vercel deploy --prebuilt`). Runtime secrets, if any, are passed per deployment or fetched by the app.
- Considered and rejected: Infisical (free tier 5 identities < number of orgs), Doppler (OIDC likely paid).
- Later option: 1Password Workload Identity (public preview) to drop the stored token.
- The service account token is kept in the admin's own vault (`ADMIN_VAULT`, default `Private`), item
  `github-ci service account` (field `credential`); `scripts/rollout.sh` reads it from there, so rotation =
  new token in that item + re-run.
- On GitHub Free, private repos cannot read org secrets (GitHub docs, "use secrets" page), so for a Free org
  rollout.sh also sets a repo secret in each private non-archived repo.
- Setup runs in a human terminal (op signin is interactive): `scripts/setup-1password.sh`, then
  `gh auth refresh -h github.com -s admin:org`, then `scripts/rollout.sh`.
- `orgs.txt` (the real target list) is gitignored; `orgs.example.txt` shows the format. This repo is public:
  machine/org specifics go to `CLAUDE.local.md` (excluded via `.git/info/exclude`).

## TODO
1. Create vault + service account in 1Password; fill orgs.txt; run rollout.sh.
2. Push this repo as public `ci-shared`, tag v1.
3. Test SSH key multiline handling on a test repo (fallback: base64).
4. Migrate each repo's deploy workflow using examples/deploy-vercel.yml.
5. Use separate service accounts per org if orgs are not equally trusted.

Never commit tokens. Never print secrets in logs.
