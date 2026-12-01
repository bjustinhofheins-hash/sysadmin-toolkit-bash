# sysadmin-toolkit-bash

A collection of practical Bash scripts for day-to-day Linux system
administration tasks — user provisioning, monitoring, backups, and
maintenance. Built as a hands-on portfolio project while working toward
a systems administration role, with an emphasis on scripts that are
safe, auditable, and actually usable in a real environment (not just
one-off snippets).

## Why this exists

Most "automation script" repos are a pile of one-liners with no error
handling. These scripts are written the way I'd want them to behave on
a production box: input validation, meaningful exit codes, logging for
an audit trail, and comments that explain *why*, not just *what*.

## Repo structure

```
sysadmin-toolkit-bash/
├── scripts/
│   ├── user-management/
│   │   └── create_user.sh        # Provision a new local user with validation + logging
│   └── monitoring/
│       └── disk_usage_alert.sh   # Check disk usage against a threshold, alert via webhook
└── .githooks/
    └── pre-commit                # gitleaks secret scan
```

Backup, maintenance, and test folders are added as the scripts on the [roadmap](#roadmap) are built.

## Scripts

| Script | Purpose | Key features |
|---|---|---|
| `scripts/user-management/create_user.sh` | Create a local Linux user | Username validation, duplicate-user detection, random temp password with forced reset on first login, optional `--admin` sudo group add, action logging |
| `scripts/monitoring/disk_usage_alert.sh` | Check disk usage across mounted filesystems | Configurable `--threshold`, excludes pseudo filesystems (tmpfs/overlay/etc.), optional Slack/Discord-style `--webhook` alert, non-zero exit code on breach (cron/monitoring friendly) |

Each script supports `-h`/usage output and has a comment header explaining
its purpose, usage, and notable design decisions.

## Testing

Scripts are developed and tested inside a disposable Docker container to
avoid running untested code against a real system:

```bash
cd sysadmin-toolkit-bash
docker run -v $(pwd):/scripts -it ubuntu bash

# inside the container
apt-get update && apt-get install -y sudo passwd curl
cd /scripts/scripts/monitoring
./disk_usage_alert.sh --threshold 50
```

## Usage examples

**Create an admin user:**
```bash
sudo ./create_user.sh jdoe --admin
```

**Check disk usage with a custom threshold and Slack alert:**
```bash
./disk_usage_alert.sh --threshold 85 --webhook https://hooks.slack.com/services/XXX
```

## Commit safety (secrets)

Secrets never go in this repo. Two layers enforce that:

- **`.gitignore`** blocks secret files: `.env*` (except `.env.example`), `*.pem`, `*.key`, `secrets/` and `kubeconfig`.
- **A [gitleaks](https://github.com/gitleaks/gitleaks) pre-commit hook** (`.githooks/pre-commit`) scans the staged changes on every commit and blocks the commit if anything looks like a secret: an API token, a private key, a password in a script. Its output is redacted, so the value is never printed.

Scripts take secrets such as webhook URLs from environment variables or a gitignored `.env` file, never hardcoded. Commit a `.env.example` with placeholder values if a script needs one.

### Setup on a new clone

Git doesn't run hooks from a fresh clone automatically. Turn it on once per clone:

```bash
git config core.hooksPath .githooks
```

The hook needs `gitleaks` on your `PATH` (or in `~/.local/bin`). If gitleaks is missing, the hook refuses to commit instead of letting the commit through unchecked.

### When the hook blocks a commit

- **A real secret:** take it out of the file, move it where it belongs (see above), re-stage and commit again. If it was ever committed or pushed before, rotate it: assume it's exposed.
- **A false positive:** add a `gitleaks:allow` comment on that line, or skip the check once with `git commit --no-verify`.

To scan the full history at any time:

```bash
gitleaks git . --redact
```

## Roadmap

- [ ] `bulk_deactivate_users.sh` — disable accounts inactive for N days
- [ ] `service_health_check.sh` — check status of critical systemd services
- [ ] `rotate_backups.sh` — backup rotation with retention policy
- [ ] `clean_old_logs.sh` — log cleanup with configurable age threshold
- [ ] Bats test suite for all scripts
- [ ] GitHub Actions CI to lint scripts with `shellcheck` on every push

## About

Written by Justin Hofheins, an IT professional with ~6 years of
experience across helpdesk through T3 sysadmin work, currently
building out automation and infrastructure-as-code skills toward
systems administration and infrastructure roles. Companion repos:
[ad-powershell-toolkit](https://github.com/bjustinhofheins-hash/ad-powershell-toolkit)
(Active Directory lab rebuilt entirely from PowerShell) and
[homelab-tf](https://github.com/bjustinhofheins-hash/homelab-tf)
(Terraform-managed self-hosted services and Proxmox VMs).
