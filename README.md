# Encrypted 3-2-1 Offsite Backups Using Rclone, Restic, and Rsync (Sao lưu 3-2-1 mã hóa từ xa bằng Rclone, Restic và Rsync)

> **Category / Danh mục:** Workflow Automation & Scripting | **Repository:** `vbc-official/aut-backup-rsync-rclone-encrypted` | **License:** MIT

- **EN:** Designs automated, client-side encrypted 3-2-1 backup pipelines using Restic, Rclone crypt, and Rsync with retention pruning, bandwidth caps, and scheduled restore-verification drills.
- **VI:** **Sao lưu 3-2-1 mã hóa từ xa bằng Rclone, Restic và Rsync** - Thiết kế hệ thống sao lưu tự động 3-2-1 mã hóa phía máy khách với Restic, Rclone crypt và Rsync, hỗ trợ cắt tỉa bản lưu cũ, giới hạn băng thông và kiểm tra phục hồi định kỳ.

---

## 1. Overview & Core Capabilities / Tổng quan & Chức năng

This bilingual SEO skill equips AI agents and practitioners with a complete, repeatable execution workflow for **Encrypted 3-2-1 Offsite Backups Using Rclone, Restic, and Rsync** (**Sao lưu 3-2-1 mã hóa từ xa bằng Rclone, Restic và Rsync**):
1. **Input Schema Enforcement / Kiểm tra đầu vào:** Validates 4 required input fields before execution begins.
2. **Structured 5-Step Workflow / Quy trình 5 bước chuẩn:** Guides execution from discovery and standards checks through final deliverable generation.
3. **Guardrails & Quality Gate / Kiểm soát chất lượng:** Enforces domain rules, highlights common failure modes, and provides a 4-item verification checklist.

## 2. When to Use & Sample Prompts / Khi nào sử dụng & Câu lệnh mẫu

- Setting up automated encrypted offsite backups of servers, databases, or personal workstations to S3/B2/Google Drive/NAS.
- Implementing the 3-2-1 rule (3 copies, 2 media types, 1 offsite) with zero-knowledge client-side encryption.
- Adding `restic check` / restore-test verification so backups are proven recoverable, not assumed.
- Replacing unencrypted `rsync` or manual zip-and-upload scripts with deduplicated, incremental snapshots.

**Sample Prompts (EN / VI):**
- *"Use `aut-backup-rsync-rclone-encrypted` to execute Encrypted 3-2-1 Offsite Backups Using Rclone, Restic, and Rsync for my current project."*
- *"Áp dụng skill `aut-backup-rsync-rclone-encrypted` (Sao lưu 3-2-1 mã hóa từ xa bằng Rclone, Restic và Rsync) cho dự án hiện tại và xuất checklist nghiệm thu."*
- *"Generate the required input template and verification checklist for Encrypted 3-2-1 Offsite Backups Using Rclone, Restic, and Rsync."*

## 3. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn

- Encrypt client-side before bytes leave the host (`restic` native AES-256 or `rclone crypt`); never trust cloud storage encryption alone.
- An untested backup is not a backup: schedule automated `restic check` and periodic sample file restore tests.
- Use database-consistent dumps (`pg_dump`, `sqlite3 .backup`, or LVM/ZFS snapshots) before backing up live database files.
- Protect backup credentials and repository passwords so ransomware on the host cannot trivially delete offsite snapshots (use append-only/object-lock keys where supported).

## 4. Required Inputs / Dữ liệu đầu vào

| Input Field | Requirement & Format |
| :--- | :--- |
| **Source Data & Pre-Backup Hooks** | Directories to include/exclude, plus live databases (PostgreSQL, MySQL, SQLite) requiring dump hooks. |
| **Storage Destinations (3-2-1)** | Local/NAS target (`rsync` or `restic` local repo) and offsite cloud target (`s3`, `b2`, `rclone:remote`). |
| **Retention Policy (GFS)** | Keep counts for hourly, daily, weekly, monthly, and yearly snapshots (e.g. `7d / 4w / 12m`). |
| **Bandwidth & Schedule Window** | Cron/systemd schedule, upload bandwidth limit (`--bwlimit`), and dead-man's switch alert URL. |

**Sample JSON Payload (`input.json`):**
```json
{
  "Source Data & Pre-Backup Hooks": "<Directories to include/exclude, plus live databa>",
  "Storage Destinations (3-2-1)": "<Local/NAS target (`rsync` or `restic` local repo>",
  "Retention Policy (GFS)": "<Keep counts for hourly, daily, weekly, monthly, >",
  "Bandwidth & Schedule Window": "<Cron/systemd schedule, upload bandwidth limit (`>"
}
```

## 5. Step-by-Step Workflow / Quy trình thực hiện từng bước

### Step 1: Prepare Consistent Pre-Backup Dumps
  - Dump live databases cleanly (`sqlite3 db.sqlite ".backup '/var/backups/db.sqlite'"` or `pg_dump`) into a staging directory.
  - Define an explicit `--exclude-file` skipping caches, `node_modules`, `/proc`, `/sys`, and transient temp files.

### Step 2: Initialize Encrypted Repository
  - Initialize a `restic` repository (or `rclone crypt` remote) with a strong randomly generated password stored in a `0600` keyfile AND backed up offline in a password manager.
  - Verify repository connectivity with `restic snapshots` or `rclone lsd`.

### Step 3: Run Locked Incremental Backup and Prune
  - Wrap the backup script with `flock -n` and `restic backup --files-from ... --exclude-file ...` (or `rsync -aH --delete --bwlimit=...` for local mirror).
  - Run `restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune` on a scheduled cadence (separate from append-only hosts if using object lock).

### Step 4: Verify Integrity and Test Restore
  - Run `restic check --read-data-subset=5%` weekly to detect bit-rot or corrupt pack files.
  - Perform a test restore of a known canary file into `/tmp/restore-test` and verify its SHA-256 checksum.

### Step 5: Wire Heartbeat and Alerting
  - Ping a dead-man's switch endpoint on exit `0` and send detailed failure logs on non-zero exit.
  - Document exact emergency restore commands (including where the encryption key lives) in an offline recovery note.

## 6. Rules, Formulas & Guardrails / Quy tắc & Định mức kiểm soát

- 3-2-1 rule: 3 total copies, on at least 2 different media/systems, with at least 1 copy offsite (and ideally immutable/append-only).
- Key separation rule: NEVER store the `RESTIC_PASSWORD` solely inside the same directory being backed up without an offline copy; you cannot decrypt the backup if that host dies.
- Rsync safety: always test `rsync --delete` with `--dry-run -i` (`--itemize-changes`) first to prevent wiping the destination on a typo.
- SQLite live backup: never copy an active SQLite file with `cp`/`rsync` while writes occur; use `sqlite3 ... ".backup"` or `VACUUM INTO`.

## 7. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu

### Common Pitfalls to Avoid
- [!] Running `rsync --delete src/ dest/` when `src` is an unmounted drive (empty directory), wiping the entire backup mirror.
- [!] Losing the `restic` password or `rclone.conf` crypt salt when the primary server fails, rendering offsite backups unrecoverable.
- [!] Backing up live PostgreSQL/SQLite data directories directly without dumping or snapshotting, producing corrupt backups.

### Verification Checklist
- [ ] Automated backup wrapper with `flock -n`, database dump hooks, and `--exclude-file`.
- [ ] Client-side encrypted offsite target (`restic` or `rclone crypt`) with offline key recovery documented.
- [ ] GFS retention policy (`forget --prune`) and bandwidth cap configured.
- [ ] Verified `restic check` + sample file restore test to `/tmp/restore-test`.

## 8. Installation & Repository Layout / Hướng dẫn Cài đặt & Cấu trúc Kho

### Quick Install / Cài đặt nhanh
```bash
git clone https://github.com/vbc-official/aut-backup-rsync-rclone-encrypted.git
```

- **Antigravity Plugin:** Copy this repository into `%USERPROFILE%\.gemini\config\plugins\aut-backup-rsync-rclone-encrypted` (Windows) or `~/.gemini/config/plugins/aut-backup-rsync-rclone-encrypted` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** Copy `skills/aut-backup-rsync-rclone-encrypted/` into `.agents/skills/aut-backup-rsync-rclone-encrypted` or `.claude/skills/aut-backup-rsync-rclone-encrypted`.

### Repository Layout / Cấu trúc tệp
```text
aut-backup-rsync-rclone-encrypted/
├── SKILL.md                              # Bilingual EN/VI agent instruction specification
├── skills/aut-backup-rsync-rclone-encrypted/SKILL.md         # Plugin-compatible skill path
├── plugin.json                           # Antigravity plugin manifest
├── README.md                             # Bilingual EN/VI user & SEO guide
└── assets/icon.svg
```

## License / Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
