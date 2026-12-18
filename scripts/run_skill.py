#!/usr/bin/env python3
"""Python runner and input validator for aut-backup-rsync-rclone-encrypted."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "244",
  "slug": "aut-backup-rsync-rclone-encrypted",
  "title": "Encrypted 3-2-1 Offsite Backups Using Rclone, Restic, and Rsync",
  "description": "Designs automated, client-side encrypted 3-2-1 backup pipelines using Restic, Rclone crypt, and Rsync with retention pruning, bandwidth caps, and scheduled restore-verification drills.",
  "category": "Workflow Automation & Scripting",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Source Data & Pre-Backup Hooks",
      "detail": "Directories to include/exclude, plus live databases (PostgreSQL, MySQL, SQLite) requiring dump hooks."
    },
    {
      "field": "Storage Destinations (3-2-1)",
      "detail": "Local/NAS target (`rsync` or `restic` local repo) and offsite cloud target (`s3`, `b2`, `rclone:remote`)."
    },
    {
      "field": "Retention Policy (GFS)",
      "detail": "Keep counts for hourly, daily, weekly, monthly, and yearly snapshots (e.g. `7d / 4w / 12m`)."
    },
    {
      "field": "Bandwidth & Schedule Window",
      "detail": "Cron/systemd schedule, upload bandwidth limit (`--bwlimit`), and dead-man's switch alert URL."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Prepare Consistent Pre-Backup Dumps",
      "actions": [
        "Dump live databases cleanly (`sqlite3 db.sqlite \".backup '/var/backups/db.sqlite'\"` or `pg_dump`) into a staging directory.",
        "Define an explicit `--exclude-file` skipping caches, `node_modules`, `/proc`, `/sys`, and transient temp files."
      ]
    },
    {
      "stepTitle": "Initialize Encrypted Repository",
      "actions": [
        "Initialize a `restic` repository (or `rclone crypt` remote) with a strong randomly generated password stored in a `0600` keyfile AND backed up offline in a password manager.",
        "Verify repository connectivity with `restic snapshots` or `rclone lsd`."
      ]
    },
    {
      "stepTitle": "Run Locked Incremental Backup and Prune",
      "actions": [
        "Wrap the backup script with `flock -n` and `restic backup --files-from ... --exclude-file ...` (or `rsync -aH --delete --bwlimit=...` for local mirror).",
        "Run `restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune` on a scheduled cadence (separate from append-only hosts if using object lock)."
      ]
    },
    {
      "stepTitle": "Verify Integrity and Test Restore",
      "actions": [
        "Run `restic check --read-data-subset=5%` weekly to detect bit-rot or corrupt pack files.",
        "Perform a test restore of a known canary file into `/tmp/restore-test` and verify its SHA-256 checksum."
      ]
    },
    {
      "stepTitle": "Wire Heartbeat and Alerting",
      "actions": [
        "Ping a dead-man's switch endpoint on exit `0` and send detailed failure logs on non-zero exit.",
        "Document exact emergency restore commands (including where the encryption key lives) in an offline recovery note."
      ]
    }
  ],
  "rules": [
    "3-2-1 rule: 3 total copies, on at least 2 different media/systems, with at least 1 copy offsite (and ideally immutable/append-only).",
    "Key separation rule: NEVER store the `RESTIC_PASSWORD` solely inside the same directory being backed up without an offline copy; you cannot decrypt the backup if that host dies.",
    "Rsync safety: always test `rsync --delete` with `--dry-run -i` (`--itemize-changes`) first to prevent wiping the destination on a typo.",
    "SQLite live backup: never copy an active SQLite file with `cp`/`rsync` while writes occur; use `sqlite3 ... \".backup\"` or `VACUUM INTO`."
  ],
  "pitfalls": [
    "Running `rsync --delete src/ dest/` when `src` is an unmounted drive (empty directory), wiping the entire backup mirror.",
    "Losing the `restic` password or `rclone.conf` crypt salt when the primary server fails, rendering offsite backups unrecoverable.",
    "Backing up live PostgreSQL/SQLite data directories directly without dumping or snapshotting, producing corrupt backups."
  ],
  "checklist": [
    "Automated backup wrapper with `flock -n`, database dump hooks, and `--exclude-file`.",
    "Client-side encrypted offsite target (`restic` or `rclone crypt`) with offline key recovery documented.",
    "GFS retention policy (`forget --prune`) and bandwidth cap configured.",
    "Verified `restic check` + sample file restore test to `/tmp/restore-test`."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
