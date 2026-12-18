#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="244"
SKILL_SLUG="aut-backup-rsync-rclone-encrypted"
REPO_URL="https://github.com/vbc-official/aut-backup-rsync-rclone-encrypted.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Source Data & Pre-Backup Hooks" "Directories to include/exclude, plus live databases (PostgreSQL, MySQL, SQLite) requiring dump hooks."
  printf '  - %s: %s\n' "Storage Destinations (3-2-1)" "Local/NAS target (`rsync` or `restic` local repo) and offsite cloud target (`s3`, `b2`, `rclone:remote`)."
  printf '  - %s: %s\n' "Retention Policy (GFS)" "Keep counts for hourly, daily, weekly, monthly, and yearly snapshots (e.g. `7d / 4w / 12m`)."
  printf '  - %s: %s\n' "Bandwidth & Schedule Window" "Cron/systemd schedule, upload bandwidth limit (`--bwlimit`), and dead-man's switch alert URL."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Automated backup wrapper with `flock -n`, database dump hooks, and `--exclude-file`."
  printf '%s\n' "2. [ ] Client-side encrypted offsite target (`restic` or `rclone crypt`) with offline key recovery documented."
  printf '%s\n' "3. [ ] GFS retention policy (`forget --prune`) and bandwidth cap configured."
  printf '%s\n' "4. [ ] Verified `restic check` + sample file restore test to `/tmp/restore-test`."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --playbook)
    printf 'Workflow Playbook for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. Prepare Consistent Pre-Backup Dumps"
  printf '   - %s\n' "Dump live databases cleanly (`sqlite3 db.sqlite '.backup '/var/backups/db.sqlite''` or `pg_dump`) into a staging directory."
  printf '   - %s\n' "Define an explicit `--exclude-file` skipping caches, `node_modules`, `/proc`, `/sys`, and transient temp files."
  printf '%s\n' "2. Initialize Encrypted Repository"
  printf '   - %s\n' "Initialize a `restic` repository (or `rclone crypt` remote) with a strong randomly generated password stored in a `0600` keyfile AND backed up offline in a password manager."
  printf '   - %s\n' "Verify repository connectivity with `restic snapshots` or `rclone lsd`."
  printf '%s\n' "3. Run Locked Incremental Backup and Prune"
  printf '   - %s\n' "Wrap the backup script with `flock -n` and `restic backup --files-from ... --exclude-file ...` (or `rsync -aH --delete --bwlimit=...` for local mirror)."
  printf '   - %s\n' "Run `restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune` on a scheduled cadence (separate from append-only hosts if using object lock)."
  printf '%s\n' "4. Verify Integrity and Test Restore"
  printf '   - %s\n' "Run `restic check --read-data-subset=5%` weekly to detect bit-rot or corrupt pack files."
  printf '   - %s\n' "Perform a test restore of a known canary file into `/tmp/restore-test` and verify its SHA-256 checksum."
  printf '%s\n' "5. Wire Heartbeat and Alerting"
  printf '   - %s\n' "Ping a dead-man's switch endpoint on exit `0` and send detailed failure logs on non-zero exit."
  printf '   - %s\n' "Document exact emergency restore commands (including where the encryption key lives) in an offline recovery note."
    printf '\nRules & Guardrails:\n'
  printf '  * %s\n' "3-2-1 rule: 3 total copies, on at least 2 different media/systems, with at least 1 copy offsite (and ideally immutable/append-only)."
  printf '  * %s\n' "Key separation rule: NEVER store the `RESTIC_PASSWORD` solely inside the same directory being backed up without an offline copy; you cannot decrypt the backup if that host dies."
  printf '  * %s\n' "Rsync safety: always test `rsync --delete` with `--dry-run -i` (`--itemize-changes`) first to prevent wiping the destination on a typo."
  printf '  * %s\n' "SQLite live backup: never copy an active SQLite file with `cp`/`rsync` while writes occur; use `sqlite3 ... '.backup'` or `VACUUM INTO`."
    ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
