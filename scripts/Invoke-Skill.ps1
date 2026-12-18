<#
.SYNOPSIS
PowerShell runner for standalone skill repository aut-backup-rsync-rclone-encrypted.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/aut-backup-rsync-rclone-encrypted'
)

$ErrorActionPreference = 'Stop'
$SkillId = '244'
$SkillSlug = 'aut-backup-rsync-rclone-encrypted'
$RepoUrl = 'https://github.com/vbc-official/aut-backup-rsync-rclone-encrypted.git'

$RequiredInputs = @(
    @{ Field = 'Source Data & Pre-Backup Hooks'; Detail = 'Directories to include/exclude, plus live databases (PostgreSQL, MySQL, SQLite) requiring dump hooks.' },
    @{ Field = 'Storage Destinations (3-2-1)'; Detail = 'Local/NAS target (`rsync` or `restic` local repo) and offsite cloud target (`s3`, `b2`, `rclone:remote`).' },
    @{ Field = 'Retention Policy (GFS)'; Detail = 'Keep counts for hourly, daily, weekly, monthly, and yearly snapshots (e.g. `7d / 4w / 12m`).' },
    @{ Field = 'Bandwidth & Schedule Window'; Detail = 'Cron/systemd schedule, upload bandwidth limit (`--bwlimit`), and dead-man''s switch alert URL.' }
)
$Checklist = @(
    'Automated backup wrapper with `flock -n`, database dump hooks, and `--exclude-file`.',
    'Client-side encrypted offsite target (`restic` or `rclone crypt`) with offline key recovery documented.',
    'GFS retention policy (`forget --prune`) and bandwidth cap configured.',
    'Verified `restic check` + sample file restore test to `/tmp/restore-test`.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Encrypted 3-2-1 Offsite Backups Using Rclone, Restic, and Rsync'
            Category = 'Workflow Automation & Scripting'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
