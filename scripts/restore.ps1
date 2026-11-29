# Restores a backup made by backup.ps1. OVERWRITES the current database and photos.
#   powershell -ExecutionPolicy Bypass -File scripts\restore.ps1 -Stamp 20261128-1300
#   powershell -ExecutionPolicy Bypass -File scripts\restore.ps1 -Stamp 20261128-1300 -TestOnly
# -TestOnly restores into a throw-away database (antam_restore_test), counts rows, and drops it again:
# a safe way to prove a backup really opens, without touching live data.
# A real restore stops the backend first (no open connections during the restore) and starts it again after.
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^\d{8}-\d{4}$')][string]$Stamp,
    [switch]$TestOnly
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "backup-crypto.ps1")
$passphrase = Get-BackupPassphrase $root
$dir = Join-Path $root "backups"
$dump = Join-Path $dir "antam-$Stamp.dump"
$media = Join-Path $dir "media-$Stamp.tgz"
foreach ($f in @("$dump.enc", "$media.enc")) { if (-not (Test-Path $f)) { throw "Missing $f" } }

# Best-effort command (cleanup): ignore its output and errors. Windows PowerShell 5.1 would otherwise turn any
# stderr line (e.g. a NOTICE from dropdb) into a terminating error under $ErrorActionPreference = "Stop".
function Invoke-Quiet([scriptblock]$command) {
    $old = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try { & $command 2>&1 | Out-Null } catch { } finally { $ErrorActionPreference = $old }
}

function Invoke-Checked([string]$what, [scriptblock]$command) {
    & $command
    if ($LASTEXITCODE -ne 0) { throw "$what failed (exit $LASTEXITCODE)" }
}

$backendStopped = $false
Push-Location $root
try {
    Unprotect-BackupFile "$dump.enc" $dump $passphrase
    Unprotect-BackupFile "$media.enc" $media $passphrase
    Invoke-Checked "copying the dump in" { docker compose cp $dump db:/tmp/restore.dump }
    if ($TestOnly) {
        Invoke-Quiet { docker compose exec -T db dropdb -U antam --if-exists antam_restore_test }
        Invoke-Checked "creating the test database" { docker compose exec -T db createdb -U antam antam_restore_test }
        Invoke-Checked "restoring into the test database" {
            docker compose exec -T db pg_restore -U antam -d antam_restore_test --no-owner /tmp/restore.dump
        }
        $counts = docker compose exec -T db psql -U antam -d antam_restore_test -tAc `
            "select 'users=' || (select count(*) from users) || ' medications=' || (select count(*) from medications) || ' dose_logs=' || (select count(*) from dose_logs)"
        Invoke-Checked "dropping the test database" { docker compose exec -T db dropdb -U antam antam_restore_test }
        Invoke-Checked "checking the photo archive" { docker compose cp $media backend:/tmp/restore.tgz }
        Invoke-Checked "listing photos" { docker compose exec -T backend sh -c "tar -tzf /tmp/restore.tgz > /dev/null" }
        Write-Output "Backup $Stamp opens and restores: $counts"
    } else {
        Invoke-Checked "stopping the backend" { docker compose stop backend }
        $backendStopped = $true
        Invoke-Checked "restoring the database" {
            docker compose exec -T db pg_restore -U antam -d antam --clean --if-exists --no-owner /tmp/restore.dump
        }
        # Photos are replaced while the backend is still stopped, by a throw-away container on the same volume
        # (backups folder mounted read-only), so the app never runs against a half-restored photo folder.
        $restoreDir = (Resolve-Path $dir).Path
        Invoke-Checked "restoring photos" {
            docker compose run --rm --no-deps -T -v "${restoreDir}:/restore:ro" --entrypoint sh backend -c "find /data/media -mindepth 1 -delete && tar -C /data -xzf /restore/media-$Stamp.tgz"
        }
        Invoke-Checked "starting the backend" { docker compose start backend }
        $backendStopped = $false
        Write-Output "Restored $Stamp."
    }
} finally {
    Invoke-Quiet { docker compose exec -T db rm -f /tmp/restore.dump }
    if ($backendStopped) { Invoke-Quiet { docker compose start backend } }
    Invoke-Quiet { docker compose exec -T -u root backend rm -f /tmp/restore.tgz }
    foreach ($f in @($dump, $media)) { if (Test-Path $f) { Remove-Item $f } }
    Pop-Location
}
