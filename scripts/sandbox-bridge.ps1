#Requires -Version 5.1
<#
.SYNOPSIS
    Runs queued Windows Sandbox test jobs from the user's own desktop session.

.DESCRIPTION
    Windows Sandbox refuses to start from non-interactive sessions and from
    scheduled tasks (E_ACCESSDENIED). Start this bridge once from your own
    terminal; it polls tests\sandbox\.runs\queue for *.job files and runs
    scripts\test-sandbox.ps1 for each one.

    A job file is JSON: { "suite": "install" | "func" }. Only the suite name is
    read; nothing in the job file is executed. Results land in
    tests\sandbox\.runs\<job-name>\ (results.json, guest-console.log, bridge.log).
    Stop the bridge with Ctrl+C.
#>
param(
    [int]$PollSec = 5,
    [int]$TimeoutSec = 900
)

$ErrorActionPreference = 'Stop'
$repo  = Split-Path -Parent $PSScriptRoot
$runs  = Join-Path $repo 'tests\sandbox\.runs'
$queue = Join-Path $runs 'queue'
New-Item -ItemType Directory -Force -Path $queue | Out-Null
$runner = Join-Path $PSScriptRoot 'test-sandbox.ps1'

Write-Host "[bridge] watching $queue (Ctrl+C to stop)" -ForegroundColor Cyan
while ($true) {
    foreach ($job in Get-ChildItem $queue -Filter '*.job' | Sort-Object LastWriteTime) {
        $name = $job.BaseName -replace '[^\w\-]', '_'
        $out  = Join-Path $runs $name
        New-Item -ItemType Directory -Force -Path $out | Out-Null
        $log  = Join-Path $out 'bridge.log'
        try {
            $spec  = Get-Content $job.FullName -Raw | ConvertFrom-Json
            $suite = [string]$spec.suite
            if ($suite -notin @('install', 'func')) { throw "invalid suite '$suite'" }
            Remove-Item $job.FullName -Force
            Write-Host "[bridge] $name -> suite=$suite" -ForegroundColor Yellow
            & $runner -Suite $suite -Wait -TimeoutSec $TimeoutSec -OutputDir $out *>&1 |
                Tee-Object -FilePath $log
            Set-Content (Join-Path $out 'bridge.done') "exit=$LASTEXITCODE"
        } catch {
            "[bridge] ERROR: $_" | Tee-Object -FilePath $log -Append
            Set-Content (Join-Path $out 'bridge.done') 'exit=error'
            Remove-Item $job.FullName -Force -ErrorAction SilentlyContinue
        }
    }
    Start-Sleep -Seconds $PollSec
}
