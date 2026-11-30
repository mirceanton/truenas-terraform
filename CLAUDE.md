# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

Personal TrueNAS server configuration, managed as Infrastructure-as-Code with OpenTofu and orchestrated by
Terragrunt, deployed GitOps-style via GitHub Actions.

## Tooling

All CLI tools (opentofu, terragrunt, task, gh, glow, actionlint, yamlfmt, awscli, uv, node) are pinned via
[mise](https://mise.jdx.dev) — run `mise install` once before working in this repo. CI invokes commands through
`mise exec --`.

## Commands

Run via [Task](https://taskfile.dev) (`Taskfile.yaml` includes `.taskfiles/lint.yaml` as `lint` and
`.taskfiles/terragrunt.yaml` as `tg`):

- `task lint` (aliases `fix`, `all`) — runs actionlint, yamlfmt, and `terragrunt hcl format`, auto-fixing issues.
- `task lint:check` — same checks in check-only mode (no modifications); this is what CI runs.
- `task tg:plan` — `terragrunt run --all -- plan` across every unit, then renders a per-unit summary table via
  `.github/scripts/generate-comment.py` and prints it with `glow`.
- `task tg:apply` — same as above but `apply -auto-approve`.

There is no application code or test suite here — validation is linting plus `terragrunt plan`.

## Architecture

Two top-level trees implement a standard Terragrunt module/live split:

- **`terraform/`** — reusable OpenTofu modules. Modules define providers and input variables only; they contain no
  environment-specific values. `terraform/truenas` configures the official
  [`truenas/truenas`](https://search.opentofu.org/provider/truenas/truenas/latest) provider, which talks to the
  TrueNAS WebSocket API (`wss://<host>/api/current`) with an API key (no SSH). It manages the NAS itself: pools
  (data sources), datasets, periodic snapshot and scrub tasks, SMB/NFS shares and service configs, the
  the sharing services (iSCSI and SSH are kept off), the Backblaze B2 cloud sync credential and tasks, local users and
  groups, an ACL template, SMART test cron jobs, the fan speed init script, system/SSH/NTP settings, the UI certificate
  and its ACME authenticator, and outgoing mail. Network interfaces and pools stay manual. Datasets, users, groups and
  the certificate carry `prevent_destroy`. The repository is public: keep personal details out of it.
- **`infrastructure/`** — Terragrunt "units": live configurations that wire a module from `terraform/` to real
  values and remote state. `infrastructure/truenas` is currently the only unit.

TrueNAS apps are not managed here: they moved to the Kubernetes "utils" cluster. The apps that were deployed from
this repo were forgotten from state (not deleted) and still run on the NAS until decommissioned by hand. The
existing NAS objects were adopted with `import` blocks when the repo moved off the old SSH-based `deevus/truenas`
provider (see git history for `terraform/truenas/imports.tofu`).

`root.hcl` is the Terragrunt root config included by every unit. It defines the remote state backend: an
S3-compatible bucket hosted on Backblaze B2 (`tfstate-truenas-terraform`). The state key is derived from each
unit's path with the `infrastructure/` prefix stripped, so state files mirror the `infrastructure/` directory
layout. Terragrunt generates `backend.tf` per unit from this config (overwriting on each run).

### Credentials

All credentials are external and flow in from the `truenas-terraform` 1Password vault (API key, backup encryption) and the `truenas-terraform-cloud` vault (everything cloud-terraform generates: B2 state and backup keys, ACME Cloudflare token, SMTP mailbox) via `.env.1pass` and
`TF_VAR_*` env vars: the TrueNAS API key, the B2 state-bucket keys (`AWS_*`), and the B2 backup key and cloud sync
encryption password/salt, the Cloudflare DNS API token and the SMTP mailbox. Secrets sent to TrueNAS use the provider's write-only arguments
(`provider_secrets_wo`, `encryption_password`, `encryption_salt`, `attributes_secrets_wo`, `pass`); changing one only
takes effect when the matching `*_wo_version` is bumped.

### CI/CD (`.github/workflows/`)

- **`lint.yaml`** — runs `task lint:check` on every push.
- **`terragrunt-ci.yaml`** — on PRs touching `root.hcl`, `infrastructure/**` or `terraform/**`: runs
  `terragrunt run --all -- plan` across all units and posts a per-unit summary as a PR comment.
- **`terragrunt-cd.yaml`** — on push to `main` touching the same paths: runs `terragrunt run --all -- apply
  -auto-approve` and posts a per-unit summary as a commit comment.
- **`terragrunt-drift.yaml`** — scheduled every 8 hours: runs a plan, and opens/updates a pinned GitHub issue if
  drift is detected, or closes it if not.

All three Terragrunt workflows run on the self-hosted `infra-runners` (which must be able to reach the TrueNAS
WebSocket API), load `.env.1pass` from 1Password Connect (`OP_CONNECT_HOST`/`OP_CONNECT_TOKEN`) into the
environment before running, and use a GitHub App token (not `GITHUB_TOKEN`) to post comments/issues.

Plan/apply output parsing lives in `.github/scripts/generate-comment.py`, which extracts per-unit add/change/destroy
counts from the raw Terragrunt log and renders them through the Jinja2 template `.github/scripts/comment.j2`. The
same script backs PR comments, commit comments, and drift issues (`mode` argument: `plan`, `apply`, or `drift`).
