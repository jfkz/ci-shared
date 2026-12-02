# ci-shared

Shared CI secrets setup for deploys from GitHub Actions to Vercel, Railway and a own server.
Only deploy access tokens are shared; per-project secrets stay in each repo's GitHub secrets.

## Design (decided)
- Source of truth: 1Password vault `ci-shared` (API Credential items `vercel`, `railway`, field `credential`; `server`/private key later).
- Service account `github-ci`, read-only on that vault. Its token = `OP_SERVICE_ACCOUNT_TOKEN`.
- Per GitHub org: one org secret `OP_SERVICE_ACCOUNT_TOKEN` (see scripts/rollout.sh, list orgs in orgs.txt).
- Workflows use the composite action `.github/actions/shared-secrets` (this repo must be public so other orgs can use it). Pin by tag/SHA.
- Secrets are NOT stored in Vercel: build in CI (`vercel build`, `vercel deploy --prebuilt`). Runtime secrets, if any, are passed per deployment or fetched by the app.
- Considered and rejected: Infisical (free tier 5 identities < number of orgs), Doppler (OIDC likely paid).
- Later option: 1Password Workload Identity (public preview) to drop the stored token.
- Setup is done by hand in the 1Password app / 1password.com (the user does not want to sign in to the
  personal account in the CLI) — steps in README.md. The service account token is saved in the user's own
  vault; `scripts/rollout.sh` asks for it at a hidden prompt (no `op` login), so rotation = new token + re-run.
- On GitHub Free, private repos cannot read org secrets (GitHub docs, "use secrets" page), so for a Free org
  rollout.sh also sets a repo secret in each private non-archived repo.
- Then: `gh auth refresh -h github.com -s admin:org`, `scripts/rollout.sh`. `scripts/setup-1password.sh` is an
  optional CLI alternative for the 1Password part.
- `orgs.txt` (the real target list) is gitignored; `orgs.example.txt` shows the format. This repo is public:
  machine/org specifics go to `CLAUDE.local.md` (excluded via `.git/info/exclude`).

## TODO
1. User: create vault, items and service account by hand (README.md); run rollout.sh.
2. Test SSH key multiline handling on a test repo (fallback: base64).
3. Migrate each repo's deploy workflow using examples/deploy-vercel.yml.
4. Use separate service accounts per org if orgs are not equally trusted.

Never commit tokens. Never print secrets in logs.
