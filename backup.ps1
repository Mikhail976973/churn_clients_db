# =====================================================================
# Файл:        backup.ps1
# Назначение: резервное копирование базы churn_db
# Автор:       Кушевский М. Ю., группа 251-671
# =====================================================================

$ErrorActionPreference = "Stop"
$pgBin = "C:\Program Files\PostgreSQL\18\bin"
$dbName = "churn_db"
$outDir = Join-Path $PSScriptRoot "backup"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$dumpFile = Join-Path $outDir "churn_db_$stamp.dump"

& "$pgBin\pg_dump.exe" -U postgres -F c -f $dumpFile $dbName
Write-Host "Backup saved: $dumpFile"
