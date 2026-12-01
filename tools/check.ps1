# Runs every check and prints a short summary: only what failed, and why.
#   import (retried: Godot 4.7.2's import sometimes crashes) -> GUT tests + arch + gdlint +
#   gdformat --check (parallel) -> (with -Smoke or -Changed) the multiplayer smoke test
# Usage (from anywhere in the repo):
#   .\tools\check.ps1 -Fast           sub-6s inner loop (changed lint/format + arch + 1-hop GUT)
#   .\tools\check.ps1                 full local checks except smoke (about 25-30 seconds)
#   .\tools\check.ps1 -Smoke          also the smoke scenarios A-J (about 2.5 more minutes)
#   .\tools\check.ps1 -Smoke -Scenarios A,E   only those smoke scenarios
#   .\tools\check.ps1 -Only tests     one step: import, tests, arch, lint, format, export or smoke
#   .\tools\check.ps1 -Fix            run gdformat and update the protocol id before checking
#   .\tools\check.ps1 -Changed        full checks + only the smoke scenarios this branch needs
#                                     (tools/check_scope.json); -Base sets compare ref (origin/main)
# Godot is found from -Godot, the GODOT environment variable, PATH, or the usual folders.
# gdtoolkit is found on PATH or run through Python. Exit code 0 = every step passed.
param(
    [string]$Godot = "",
    [switch]$Fast,
    [switch]$Smoke,
    [ValidateSet("", "import", "tests", "arch", "lint", "format", "export", "smoke")]
    [string]$Only = "",
    [switch]$Fix,
    [string[]]$Scenarios = @(),
    [switch]$Changed,
    [string]$Base = "origin/main",
    [string]$LogDir = (Join-Path $env:TEMP "gunmo_check")
)

$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
New-Item -ItemType Directory -Force $LogDir | Out-Null
$results = [ordered]@{}

. (Join-Path $PSScriptRoot "find_godot.ps1")

$exe = Find-Godot $Godot

# Fast inner-loop mode: parallel changed-file lint/format + arch + changelog + 1-hop scoped GUT.
if ($Fast) {
    if (-not $exe) {
        Write-Host "Godot 4.7.2 (console exe) not found. Pass -Godot <path> or set GODOT." -ForegroundColor Red
        exit 2
    }
    $fastArgs = @(
        (Join-Path $PSScriptRoot "fast_check.py"),
        "--godot", $exe,
        "--base", $Base,
        "--log-dir", $LogDir
    )
    if ($Fix) { $fastArgs += "--fix" }
    & python @fastArgs
    exit $LASTEXITCODE
}

# gdlint/gdformat on PATH, or the same tools through Python (pip's Scripts folder is often
# not on PATH on Windows).
function Invoke-GdTool([string]$Tool, [string[]]$Arguments) {
    if (Get-Command $Tool -ErrorAction SilentlyContinue) {
        $output = & $Tool @Arguments 2>&1
    } else {
        $module = @{ gdlint = "gdtoolkit.linter"; gdformat = "gdtoolkit.formatter" }[$Tool]
        $output = & python -m $module @Arguments 2>&1
    }
    return @{ Code = $LASTEXITCODE; Output = @($output | ForEach-Object { "$_" }) }
}

function Wants([string]$Step) {
    if ($Step -eq "smoke" -and $script:scope -and $script:scope.None) { return $false }
    if ($Only) { return $Only -eq $Step }
    if ($Step -eq "smoke") { return $Smoke.IsPresent -or $Changed.IsPresent }
    return $true
}

# Files this branch changes compared with $Base, committed or not (new files included).
function Get-ChangedFiles {
    $since = git -C $root merge-base $Base HEAD 2>$null
    if (-not $since) { return $null }
    $files = @(git -C $root diff --name-only $since) +
        @(git -C $root ls-files --others --exclude-standard)
    # The comma keeps an empty list a list (PowerShell would otherwise return nothing).
    return ,@($files | Where-Object { $_ } | Sort-Object -Unique)
}

# Which smoke scenarios the changed files need (tools/check_scope_cli.gd reads the rules).
function Get-Scope([string]$Exe) {
    $files = Get-ChangedFiles
    if ($null -eq $files) {
        return @{ Scenarios = @(); None = $false; Text = "all"; Why = @("can't compare with $Base") }
    }
    if ($files.Count -eq 0) { return @{ Scenarios = @(); None = $true; Text = "none"; Why = @() } }
    $list = Join-Path $LogDir "changed_files.txt"
    $files | Set-Content $list
    $output = @(& $Exe --headless --path $root -s tools/check_scope_cli.gd -- $list 2>&1 |
        ForEach-Object { "$_" })
    $line = $output | Where-Object { $_ -like "SCOPE *" } | Select-Object -First 1
    $why = @($output | Where-Object { $_ -like "WHY *" } | ForEach-Object { $_.Substring(4) })
    $text = if ($line) { $line.Substring(6) } else { "all" }
    if (-not $line) { $why = @("the scope script failed, so everything") }
    $letters = if ($text -in @("all", "none")) { @() } else { @($text -split ",") }
    return @{ Scenarios = $letters; None = ($text -eq "none"); Text = $text; Why = $why }
}

function Step-Import([string]$Exe) {
    $stamp = Join-Path $LogDir "import_fingerprint.sha256"
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        & $Exe --headless --path $root --import *> (Join-Path $LogDir "import.log")
        if ($LASTEXITCODE -eq 0) {
            # Record fingerprint so subsequent -Fast runs skip redundant imports.
            & python -c "import sys; sys.path.insert(0, r'$PSScriptRoot'); import select_tests; select_tests.write_import_stamp(r'$stamp', select_tests.compute_import_fingerprint(r'$root'))" 2>$null
            return @{ Ok = $true; Detail = "" }
        }
    }
    return @{ Ok = $false; Detail = "crashed 3 times (log: $LogDir\import.log)" }
}

function Step-Tests([string]$Exe) {
    $xml = Join-Path $LogDir "gut.xml"
    Remove-Item $xml -ErrorAction SilentlyContinue
    & $Exe --headless --path $root -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit `
        "-gjunit_xml_file=$xml" *> (Join-Path $LogDir "gut.log")
    $log = Get-Content (Join-Path $LogDir "gut.log") -ErrorAction SilentlyContinue
    $errors = @($log | Where-Object { $_ -match "SCRIPT ERROR|Parse Error|Failed to load" } |
        Select-Object -First 5)
    if (-not (Test-Path $xml)) {
        return @{ Ok = $false; Detail = "no results (log: $LogDir\gut.log)"; Lines = $errors }
    }
    [xml]$report = Get-Content $xml
    $cases = @($report.SelectNodes("//testcase"))
    $failed = @($report.SelectNodes("//testcase[failure]"))
    $lines = @($failed | ForEach-Object {
        $text = "$($_.failure.InnerText)"
        if (-not $text.Trim()) { $text = "$($_.failure.message)" }
        $message = ($text -replace "\e\[[0-9;]*m", "" -replace "\s+", " ").Trim()
        "$($_.classname) :: $($_.name): $message"
    }) + $errors
    $summary = "$($cases.Count - $failed.Count)/$($cases.Count) passed"
    return @{ Ok = ($failed.Count -eq 0 -and $errors.Count -eq 0); Detail = $summary; Lines = $lines }
}

function Step-Arch {
    $out = @(& python (Join-Path $PSScriptRoot "arch_lint.py") 2>&1 | ForEach-Object { "$_" })
    $archOk = $LASTEXITCODE -eq 0
    $chlogScript = Join-Path $PSScriptRoot "build_progress.py"
    $chlogOk = $true
    $chlogOut = @()
    if (Test-Path $chlogScript) {
        $chlogOut = @(& python $chlogScript --check 2>&1 | ForEach-Object { "$_" })
        $chlogOk = $LASTEXITCODE -eq 0
    }
    $protoOut = @(& python (Join-Path $PSScriptRoot "protocol_id.py") --check 2>&1 | ForEach-Object { "$_" })
    $protoOk = $LASTEXITCODE -eq 0
    # The committed C++ .dll must match its source (native/CLAUDE.md).
    $nativeOut = @(& python (Join-Path $PSScriptRoot "native_stamp.py") --check 2>&1 | ForEach-Object { "$_" })
    $nativeOk = $LASTEXITCODE -eq 0
    $toolTestScript = Join-Path $root "tests\tools\test_tooling.py"
    $toolOk = $true
    $toolOut = @()
    if (Test-Path $toolTestScript) {
        $toolOut = @(& python -m unittest $toolTestScript 2>&1 | ForEach-Object { "$_" })
        $toolOk = $LASTEXITCODE -eq 0
    }
    if ($archOk -and $chlogOk -and $protoOk -and $nativeOk -and $toolOk) {
        return @{ Ok = $true; Detail = "clean" }
    }
    $lines = @($out) + @($chlogOut) + @($protoOut) + @($nativeOut) + @($toolOut)
    return @{ Ok = $false; Detail = "architecture/tooling violation(s)"; Lines = $lines }
}

function Step-Lint {
    $run = Invoke-GdTool "gdlint" @($root)
    $problems = @($run.Output | Where-Object { $_ -match "^\S.*:\d+: Error:" -or $_ -match "No terminal" })
    if ($run.Code -eq 0) { return @{ Ok = $true; Detail = "clean" } }
    $detail = if ($problems.Count) { "$($problems.Count) problem(s)" } else { "failed" }
    $lines = @($problems + @($run.Output | Select-Object -Last 1)) | Select-Object -Unique
    return @{ Ok = $false; Detail = $detail; Lines = $lines }
}

function Step-Format {
    if ($Fix) { Invoke-GdTool "gdformat" @($root) | Out-Null }
    $run = Invoke-GdTool "gdformat" @("--check", $root)
    if ($run.Code -eq 0) { return @{ Ok = $true; Detail = "clean" } }
    $files = @($run.Output | Where-Object { $_ -match "would reformat" })
    return @{
        Ok = $false
        Detail = "$($files.Count) file(s) need formatting (run with -Fix)"
        Lines = $files
    }
}

# An exported build has no .gd sources, so it must still get the same protocol id.
function Step-Export([string]$Exe) {
    $out = @(& python (Join-Path $PSScriptRoot "check_export.py") --godot $Exe 2>&1 | ForEach-Object { "$_" })
    if ($LASTEXITCODE -eq 0) { return @{ Ok = $true; Detail = "$($out[-1])" } }
    return @{ Ok = $false; Detail = "exported build check failed"; Lines = $out }
}

function Step-Smoke([string]$Exe) {
    $smokeLogs = Join-Path $LogDir "smoke"
    $output = & (Join-Path $root "tests\net\run_smoke.ps1") -Godot $Exe -LogDir $smokeLogs -Only $Scenarios *>&1
    $ok = $LASTEXITCODE -eq 0
    $passed = @($output | Where-Object { "$_" -match "SMOKE PASS" }).Count
    $failures = @($output | Where-Object { "$_" -match "SMOKE FAIL" } | ForEach-Object { "$_" })
    return @{ Ok = $ok; Detail = "$passed roles passed (logs: $smokeLogs)"; Lines = $failures }
}

$needsGodot = (Wants "import") -or (Wants "tests") -or (Wants "export") -or (Wants "smoke")
if ($needsGodot -and -not $exe) {
    Write-Host "Godot 4.7.2 (console exe) not found. Pass -Godot <path> or set GODOT." -ForegroundColor Red
    exit 2
}

$scope = $null
if ($Changed) {
    $scope = Get-Scope $exe
    if (-not $Scenarios.Count) { $Scenarios = $scope.Scenarios }
    Write-Host "Smoke scenarios for this change (vs $Base): $($scope.Text)"
    foreach ($line in @($scope.Why | Select-Object -First 10)) { Write-Host "         $line" }
}

# Before any Godot step, so they all see the updated protocol id.
if ($Fix) { & python (Join-Path $PSScriptRoot "protocol_id.py") --write | Out-Null }

if (Wants "import") { $results["import"] = Step-Import $exe }

$importOk = -not ($results["import"] -and -not $results["import"].Ok)
$runParallelTestsAndLint = $importOk -and (Wants "tests") -and (Wants "lint") -and (Wants "format") -and (-not $Fix)

if ($runParallelTestsAndLint) {
    # Run GUT in a background process while arch + lint + format run on the main thread (~10s saved).
    $xml = Join-Path $LogDir "gut.xml"
    $gutLog = Join-Path $LogDir "gut.log"
    $gutErr = Join-Path $LogDir "gut.err.log"
    Remove-Item $xml -ErrorAction SilentlyContinue
    $gutProc = Start-Process -FilePath $exe `
        -ArgumentList @("--headless", "--path", "`"$root`"", "-s", "addons/gut/gut_cmdln.gd", "-gdir=res://tests", "-gexit", "`"-gjunit_xml_file=$xml`"") `
        -NoNewWindow -PassThru -RedirectStandardOutput $gutLog -RedirectStandardError $gutErr

    if (Wants "arch") { $results["arch"] = Step-Arch }
    $results["lint"] = Step-Lint
    $results["format"] = Step-Format

    $gutProc.WaitForExit()
    $log = @(Get-Content $gutLog -ErrorAction SilentlyContinue) + @(Get-Content $gutErr -ErrorAction SilentlyContinue)
    $errors = @($log | Where-Object { $_ -match "SCRIPT ERROR|Parse Error|Failed to load" } | Select-Object -First 5)
    if (-not (Test-Path $xml)) {
        $results["tests"] = @{ Ok = $false; Detail = "no results (log: $gutLog)"; Lines = $errors }
    } else {
        [xml]$report = Get-Content $xml
        $cases = @($report.SelectNodes("//testcase"))
        $failed = @($report.SelectNodes("//testcase[failure]"))
        $lines = @($failed | ForEach-Object {
            $text = "$($_.failure.InnerText)"
            if (-not $text.Trim()) { $text = "$($_.failure.message)" }
            $message = ($text -replace "\e\[[0-9;]*m", "" -replace "\s+", " ").Trim()
            "$($_.classname) :: $($_.name): $message"
        }) + $errors
        $summary = "$($cases.Count - $failed.Count)/$($cases.Count) passed"
        $results["tests"] = @{ Ok = ($failed.Count -eq 0 -and $errors.Count -eq 0); Detail = $summary; Lines = $lines }
    }
} else {
    if ((Wants "tests") -and $importOk) { $results["tests"] = Step-Tests $exe }
    if (Wants "arch") { $results["arch"] = Step-Arch }
    if (Wants "lint") { $results["lint"] = Step-Lint }
    if (Wants "format") { $results["format"] = Step-Format }
}

if ((Wants "export") -and $importOk) { $results["export"] = Step-Export $exe }

if (Wants "smoke") { $results["smoke"] = Step-Smoke $exe }

$allOk = $true
foreach ($name in @("import", "tests", "arch", "lint", "format", "export", "smoke")) {
    if (-not $results.Contains($name)) { continue }
    $result = $results[$name]
    $mark = if ($result.Ok) { "PASS" } else { "FAIL" }
    $color = if ($result.Ok) { "Green" } else { "Red" }
    Write-Host ("{0,-6} {1,-7} {2}" -f $mark, $name, $result.Detail) -ForegroundColor $color
    if (-not $result.Ok) {
        $allOk = $false
        foreach ($line in @($result.Lines | Select-Object -First 15)) { Write-Host "         $line" }
    }
}
if ($allOk) { exit 0 }
exit 1
