$ErrorActionPreference = 'Stop'
Set-Location (Split-Path (Split-Path $PSScriptRoot))
$dest = Join-Path $PWD 'build/StoreGame'
dotnet build Windows/Deskpond.csproj -c Release -o $dest -p:DefineConstants=DESKPOND_STORE
if ($LASTEXITCODE) { throw 'Store build failed' }

$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
$kit = "${env:ProgramFiles(x86)}\Microsoft GDK\261000\windows"
if (!(Test-Path "$kit\Include\XGameRuntime.h")) { throw 'October 2026 GDK required' }
$lib = @(Get-ChildItem $kit -Filter xgameruntime.lib -File -Recurse | Where-Object { $_.FullName -notmatch 'arm64|x86\\' })
if ($lib.Count -ne 1) { throw "Expected one x64 runtime library, found $($lib.FullName)" }
$env:DeskpondLib = $lib[0].FullName
$env:DeskpondKit = $kit
$env:DeskpondVS = $vs
cmd.exe /d /c 'call "%DeskpondVS%\Common7\Tools\VsDevCmd.bat" -arch=x64 -no_logo && cl /nologo /std:c++17 /EHsc /O2 /MT /LD /D_GAMING_DESKTOP /DWINAPI_FAMILY=WINAPI_FAMILY_DESKTOP_APP /I"%DeskpondKit%\Include" Windows\Store\StoreUpdate.cpp /Fo:build\StoreUpdate.obj /link "%DeskpondLib%" advapi32.lib /IMPLIB:build\StoreUpdate.lib /OUT:build\StoreGame\DeskpondStore.dll'
if ($LASTEXITCODE) { throw 'Store update bridge build failed' }
$bridge = [Runtime.InteropServices.NativeLibrary]::Load("$dest/DeskpondStore.dll")
try { [void][Runtime.InteropServices.NativeLibrary]::GetExport($bridge,'DeskpondUpdate') }
finally { [Runtime.InteropServices.NativeLibrary]::Free($bridge) }
New-Item -ItemType Directory -Force build/store-screens | Out-Null
$p = Start-Process "$dest/Deskpond.exe" -WorkingDirectory "$PWD/build/store-screens" -ArgumentList '--test' -PassThru
if (!$p.WaitForExit(90000)) { $p.Kill(); throw 'Store tests timed out' }
Get-Content build/store-screens/test.txt
if ($p.ExitCode -ne 0) { throw "Store tests failed ($($p.ExitCode))" }
if (!(Select-String -Path build/store-screens/test.txt -SimpleMatch 'Store exits only after accepted install passed' -Quiet)) {
    throw 'Missing Store update checks'
}
