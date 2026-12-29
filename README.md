<div align="center">

# TrueNAS - OpenTofu

![OpenTofu](https://img.shields.io/badge/opentofu-%E2%89%A5%201.11-FFDA18?logo=opentofu&logoColor=white)
![Terragrunt](https://img.shields.io/badge/terragrunt-orchestrated-565AE1)
![TrueNAS](https://img.shields.io/badge/truenas-%E2%89%A5%2025.04-0095D5?logo=truenas&logoColor=white)
![Renovate](https://img.shields.io/badge/renovate-enabled-1A1F6C?logo=renovatebot&logoColor=white)
![License](https://img.shields.io/github/license/mirceanton/truenas-terraform)

The configuration of my TrueNAS server as code, written in [OpenTofu](https://opentofu.org/), orchestrated by [Terragrunt](https://terragrunt.gruntwork.io/) and applied by [gruntled](https://github.com/mirceanton/gruntled).

</div>

## 🎯 Scope

This repository configures one NAS through the official [`truenas/truenas`](https://search.opentofu.org/provider/truenas/truenas/latest) provider, which uses the TrueNAS WebSocket API and an API key. SSH is not needed, and is kept off.

| Area                | What is managed                                                                                            | Files in [`terraform/truenas`](terraform/truenas)               |
| ------------------- | ---------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------- |
| **Storage**         | Datasets, snapshot tasks, pool scrubs                                                                      | `storage`, `snapshots`, `scrub_tasks`                           |
| **Sharing**         | SMB shares, NFS exports, iSCSI volumes for [Garage](https://garagehq.deuxfleurs.fr/) on my admin cluster   | `shares`, `iscsi`, `services`                                   |
| **Offsite backups** | Encrypted cloud sync tasks to Backblaze B2                                                                 | `cloudsync`, `cloudsync_tasks`                                  |
| **Access**          | Local users and groups, an ACL template, the API key of the TrueNAS MCP server                             | `accounts`, `acl_templates`, `api_keys`                         |
| **System**          | General, SSH and NTP settings, log forwarding, UI certificate, mail and alerts, SMART tests, fan speeds    | `system`, `certificates`, `mail`, `cronjobs`, `init_scripts`    |
| **Network**         | Gateway, DNS and the `bond0` storage interface                                                             | `network`                                                       |

Some things are still set by hand in the TrueNAS UI:

- the pools themselves, which are only read here
- every network interface except `bond0`
- user passwords, and the permissions on the files in each dataset
- the `exporters` app, the only one left on the NAS; the others moved to Kubernetes

## 💾 Storage Layout

| Pool      | What it holds                                                              |
| --------- | -------------------------------------------------------------------------- |
| `tank`    | User files, projects, app data, and photos, music, books and other media   |
| `rusty`   | Movies, TV shows and Time Machine backups                                  |
| `scratch` | Torrent downloads                                                          |

Every pool is scrubbed on a Sunday, at least 35 days after its last scrub. Beyond that, how well data is protected depends on where it lives:

| Data                 | Daily snapshots | Daily copy to Backblaze B2                         |
| -------------------- | --------------- | -------------------------------------------------- |
| `tank/Users`         | Kept 2 weeks    | Only the folders listed in `cloudsync_tasks.tofu`  |
| `tank/Projects`      | Kept 2 weeks    | Only the folders listed in `cloudsync_tasks.tofu`  |
| `tank/Apps`          | Kept 2 weeks    | Yes, except the iSCSI volumes                      |
| `rusty/Backups`      | Kept 7 days     | No                                                 |
| Media and downloads  | No              | No                                                 |

## 📁 Repository Structure

```text
truenas-terraform/
├── infrastructure/     # Terragrunt units: real values, one state file each
│   ├── truenas/        # The NAS itself
│   └── 1password/      # Hands generated secrets to my Kubernetes clusters
├── terraform/
│   └── truenas/        # The OpenTofu module behind the truenas unit
├── root.hcl            # Remote state in a Backblaze B2 bucket, shared by all units
├── .env.1pass          # 1Password references for every credential, no actual secrets
└── .taskfiles/         # Task definitions
```

The units in `infrastructure/1password` are named after the vault they write to. They use a module from [terraform-modules-1password](https://github.com/mirceanton/terraform-modules-1password).

## 🔄 How Changes Are Deployed

```mermaid
flowchart LR
    PR["Pull request"] --> Plan["Lint + gruntled plan"]
    Plan --> Main["Merge to main"]
    Main --> Apply["gruntled apply"]
    Apply --> NAS["TrueNAS"]
    Apply --> OP[("1Password")]
```

gruntled runs on my admin cluster. It plans pull requests that touch `root.hcl`, `infrastructure/` or `terraform/`, and applies `main` after a merge. It also applies `main` and checks for drift on a schedule.

On GitHub it only shows change counts, a risk level and a link. Full plans and errors stay in its [private UI](https://gruntled.admin.mirceanton.com/truenas-terraform). GitHub Actions only runs the linters.

gruntled is deployed from [`admin-ops`](https://github.com/mirceanton/admin-ops/tree/main/apps/gruntled). **Its secrets there have to match [`.env.1pass`](.env.1pass), so change both together.**

## 🛠 Working in This Repository

[mise](https://mise.jdx.dev/) installs all the tools except the [1Password CLI](https://developer.1password.com/docs/cli/), which is only needed to plan by hand:

```sh
mise install
```

| Command           | What it does                                                |
| ----------------- | ----------------------------------------------------------- |
| `task`            | Lists all tasks                                             |
| `task lint`       | Formats all files, then checks workflows and shell scripts  |
| `task lint:check` | Checks without changing anything; CI runs this on each push |

To plan the NAS by hand, from a network that can reach it:

```sh
op run --env-file=.env.1pass -- terragrunt run --working-dir infrastructure/truenas -- plan
```

To plan every unit, use `terragrunt run --all -- plan` instead. The 1Password units also need `OP_CONNECT_HOST` and `OP_CONNECT_TOKEN`, which are not in `.env.1pass`.

### Before you change something

- **This repository is public.** Full names, e-mail addresses and SSH keys are read back from the NAS instead of being written here.
- **Some resources can't be destroyed.** Datasets, iSCSI volumes, users, groups, the certificate and `bond0` have `prevent_destroy`, so a plan that would delete or replace one fails.
- **Plans don't show secrets.** Most secrets are write-only and are sent to the NAS only when their version changes. The version is a hash of the secret, so rotated ones are sent automatically. The backup encryption password and salt are the exception: they never change by themselves, because existing backups depend on them.

## 📜 License

[MIT](LICENSE)
