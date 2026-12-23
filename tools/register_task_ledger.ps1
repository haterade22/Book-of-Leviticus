<#
.SYNOPSIS
Registers (or removes) the Windows scheduled task of the task ledger: the independent audit, every 30 minutes.

.DESCRIPTION
The task runs `tools/task_ledger.py audit --issue --exit0` from the MAIN checkout (a linked worktree is removed after its merge) with
pythonw (no console window), only while you are logged on (the gh login is yours). It starts late after a missed time
(StartWhenAvailable), runs on battery, is not stopped when the PC goes to battery, never runs twice at once and is stopped after
10 minutes. The audit writes its own log (audit.log in the data folder), so the task passes no log option. This script changes
nothing but the one task; run it yourself, it is not run by any tool. Doc: docs/reference/task-ledger.md.

.EXAMPLE
pwsh tools/register_task_ledger.ps1
pwsh tools/register_task_ledger.ps1 -Unregister
#>
param(
    [string]$Name = 'LEVI task ledger',
    [int]$Minutes = 30,
    [switch]$Unregister
)

$ErrorActionPreference = 'Stop'

if ($Unregister) {
    if (Get-ScheduledTask -TaskName $Name -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $Name -Confirm:$false
        Write-Host "Removed the task '$Name'."
    } else {
        Write-Host "No task named '$Name'."
    }
    return
}

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$gitDir = git -C $repo rev-parse --path-format=absolute --git-dir
$commonDir = git -C $repo rev-parse --path-format=absolute --git-common-dir
if ($LASTEXITCODE -ne 0 -or -not $gitDir) { throw "$repo is not a git checkout." }
if ($gitDir -ne $commonDir) { throw "$repo is a linked worktree, which is removed after its merge. Run this from the main checkout." }
$script = Join-Path $repo 'tools\task_ledger.py'
if (-not (Test-Path $script)) { throw "$script does not exist: fast-forward the main checkout first." }
$python = (Get-Command python -ErrorAction Stop).Source
if ($python -like '*\WindowsApps\*') { throw "python resolves to the Microsoft Store alias ($python); put a real Python first on PATH." }
$pythonw = Join-Path (Split-Path $python) 'pythonw.exe'
if (-not (Test-Path $pythonw)) { throw "No pythonw.exe beside $python." }

$action = New-ScheduledTaskAction -Execute $pythonw -Argument "-B `"$script`" audit --issue --exit0" -WorkingDirectory $repo
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Minutes $Minutes)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
$principal = New-ScheduledTaskPrincipal -UserId ([System.Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive
Register-ScheduledTask -TaskName $Name -Action $action -Trigger $trigger -Settings $settings -Principal $principal `
    -Description 'The independent audit of the task ledger (tools/task_ledger.py audit). Writes findings and, for an old one, one GitHub issue.' -Force | Out-Null
Write-Host "Registered '$Name': every $Minutes minutes while you are logged on."
Write-Host "  $pythonw -B `"$script`" audit --issue --exit0"
Write-Host "Remove: pwsh tools/register_task_ledger.ps1 -Unregister"
