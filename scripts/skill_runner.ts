import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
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
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
