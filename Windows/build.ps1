$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
$version = ([xml](Get-Content Windows/Deskpond.csproj -Raw)).Project.PropertyGroup.Version
$dir = "build/Windows-$version"
dotnet build Windows/Deskpond.csproj -c Release -o $dir
if ($LASTEXITCODE) { throw 'Build failed' }
$zip = "build/Deskpond-$version-Windows-x64-preview.zip"
Compress-Archive -Path "$dir/*" -DestinationPath $zip -Force
if ((Get-Item $zip).Length -gt 64MB) { throw 'Windows ZIP exceeds the 64 MiB limit in installed updaters' }
$archive = [System.IO.Compression.ZipFile]::OpenRead((Resolve-Path $zip).Path)
try {
    if (($archive.Entries | Measure-Object Length -Sum).Sum -gt 128MB) { throw 'Unpacked update exceeds 128 MiB' }
    foreach ($entry in $archive.Entries) {
        if ($entry.FullName.Replace('\','/') -cnotmatch '\A(?:Deskpond\.exe(?:\.config)?|LICENSE|NOTICE|Assets/[a-zA-Z0-9_-]+\.(?:png|bin|m4a|wav))\z') {
            throw "Installed updaters reject $($entry.FullName)"
        }
    }
} finally { $archive.Dispose() }
$check = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
Expand-Archive $zip $check
New-Item -ItemType Directory -Force build/screens | Out-Null
$p = Start-Process "$check/Deskpond.exe" -WorkingDirectory "$PWD/build/screens" -ArgumentList '--test' -PassThru
if (!$p.WaitForExit(90000)) { $p.Kill(); throw 'Windows test timed out' }
Get-Content build/screens/test.txt
if ($p.ExitCode -ne 0) { throw "Windows checks failed ($($p.ExitCode))" }
Get-FileHash $zip
