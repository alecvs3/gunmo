# Builds the C++ extension (native/cpp) into native/bin: the debug .dll (editor, tests) and the
# release .dll (exported game), then writes native/bin/STAMP.txt. Commit native/bin afterwards.
# Needs: MSVC (Visual Studio Build Tools, C++ workload) and SCons (python -m pip install scons).
# See native/CLAUDE.md.
#   .\tools\build_native.ps1            both targets
#   .\tools\build_native.ps1 -Jobs 4    fewer parallel compiles
param([int]$Jobs = [Environment]::ProcessorCount)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$cpp = Join-Path $root "native\cpp"

if (-not (Test-Path (Join-Path $cpp "godot-cpp\SConstruct"))) {
    Write-Host "godot-cpp is missing: run 'git submodule update --init' first."
    exit 1
}
& python -m SCons --version *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "SCons is missing: run 'python -m pip install scons' first."
    exit 1
}

foreach ($target in @("template_debug", "template_release")) {
    Write-Host "Building $target ..."
    & python -m SCons -C $cpp "target=$target" "-j$Jobs"
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAIL: the $target build failed (output above)."
        exit 1
    }
}
# The linker's import library and export file aren't needed to load the .dll.
Get-ChildItem (Join-Path $root "native\bin") -Include *.lib, *.exp -Recurse | Remove-Item
& python (Join-Path $PSScriptRoot "native_stamp.py") --write
exit $LASTEXITCODE
