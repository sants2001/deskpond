$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
$version = ([xml](Get-Content Windows/Deskpond.csproj -Raw)).Project.PropertyGroup.Version
$dir = "build/Windows-$version"
dotnet build Windows/Deskpond.csproj -c Release -o $dir
if ($LASTEXITCODE) { throw 'Build failed' }
$zip = "build/Deskpond-$version-Windows-x64-preview.zip"
Compress-Archive -Path "$dir/*" -DestinationPath $zip -Force
$check = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
Expand-Archive $zip $check
New-Item -ItemType Directory -Force build/screens | Out-Null
$p = Start-Process "$check/Deskpond.exe" -WorkingDirectory "$PWD/build/screens" -ArgumentList '--test' -PassThru
if (!$p.WaitForExit(90000)) { $p.Kill(); throw 'Windows test timed out' }
Get-Content build/screens/test.txt
if ($p.ExitCode -ne 0) { throw "Windows checks failed ($($p.ExitCode))" }
Get-FileHash $zip
