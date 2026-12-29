$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
$project = Join-Path $root 'Windows/Deskpond.csproj'
$version = ([xml](Get-Content $project -Raw)).Project.PropertyGroup.Version
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid product version' }
$stage = Join-Path $root 'build/WindowsSetup'
New-Item -ItemType Directory -Path $stage -ErrorAction Stop | Out-Null
Set-Location $stage
dotnet build $project -c Release -o "$stage/payload" -p:DefineConstants=DESKPOND_INSTALLER -p:IncludeSourceRevisionInInformationalVersion=false "-p:InformationalVersion=$version.0"
if ($LASTEXITCODE) { throw 'Game build failed' }
Copy-Item "$root/Windows/Deskpond.ico" .
$group = foreach ($file in (Get-ChildItem -File -Recurse payload | Sort-Object FullName)) {
    $path = [IO.Path]::GetRelativePath("$PWD/payload",$file.FullName)
    if ($path -notmatch '^(Deskpond\.exe(\.config)?|LICENSE|NOTICE|Assets\\[a-zA-Z0-9_-]+\.(m4a|wav|png|bin))$') { throw 'Unknown file' }
    $id = 'F_'+($path -replace '[^a-zA-Z0-9]','_')
    $folder = if($path.StartsWith('Assets')){'Artwork'}else{'InstallDir'}
    $shortcut = if ($path -eq 'Deskpond.exe') {'<Shortcut Id="OpenDeskpond" Name="Deskpond" Directory="ProgramMenuFolder" WorkingDirectory="InstallDir" Target="[#F_Deskpond_exe]" Icon="Float.ico"/><RemoveFolder Id="Root" On="uninstall"/>'}else{''}
    if ($path -eq 'Assets\Dock.png') {$shortcut='<RemoveFolder Id="Art" On="uninstall"/>'}
    $guid = [guid]::new([byte[]][Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes("Deskpond/$path"))[0..15])
    @"
<Component Directory="$folder" Id="$id" Guid="$guid" Win64="yes">
<File Id="$id" Source="payload\$path" />
<RegistryValue Root="HKCU" Key="Software\Deskpond\Setup" Name="$id" Type="integer" Value="1" KeyPath="yes"/>
$shortcut
</Component>
"@
}
@"
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
<Product Id="*" Name="Deskpond" Language="1033" Version="$version" Manufacturer="Deskpond" UpgradeCode="85EF38BB-8D97-44B5-9E4B-EA8EBC3157D8">
<Package InstallerVersion="500" Compressed="yes" InstallScope="perUser" InstallPrivileges="limited"/>
<MajorUpgrade DowngradeErrorMessage="A newer Deskpond is already installed."/>
<MediaTemplate EmbedCab="yes"/>
<Icon Id="Float.ico" SourceFile="Deskpond.ico"/><Property Id="ARPPRODUCTICON" Value="Float.ico"/>
<Directory Id="TARGETDIR" Name="SourceDir">
<Directory Id="LocalAppDataFolder"><Directory Id="InstallDir" Name="Deskpond Desktop"><Directory Id="Artwork" Name="Assets"/></Directory></Directory>
<Directory Id="ProgramMenuFolder"/>
</Directory>
<Feature Id="Game" Title="Deskpond" Level="1">
$($group -join [Environment]::NewLine)
</Feature>
</Product></Wix>
"@ | Set-Content -Encoding utf8 Deskpond.wxs
& "${env:WIX}bin\candle.exe" -nologo -arch x64 Deskpond.wxs
if($LASTEXITCODE){throw 'candle failed'}
& "${env:WIX}bin\light.exe" -nologo -out Deskpond.msi Deskpond.wixobj
if($LASTEXITCODE){throw 'light failed'}
(Get-FileHash Deskpond.msi).Hash | Set-Content -Encoding ascii digest.txt
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Setup.cs') -Destination .
$resources = 0..19 | ForEach-Object {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "lake$_.png") -Destination .
    "/resource:lake$_.png,lake$_"
}
'[assembly:System.Reflection.AssemblyVersion("' + $version + '.0")]' | Set-Content -Encoding ascii Version.cs
$exe="Deskpond-$version-Setup.exe"
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /win32icon:Deskpond.ico /resource:Deskpond.msi,package /resource:digest.txt,digest "/out:$exe" @resources Version.cs Setup.cs
if($LASTEXITCODE){throw 'setup compile failed'}
foreach ($binary in @('payload/Deskpond.exe', $exe)) {
    $info = (Get-Item $binary).VersionInfo
    if ($info.ProductName -ne 'Deskpond' -or $info.ProductVersion -ne "$version.0") { throw "Unexpected product metadata for $binary" }
    Get-FileHash $binary
}
