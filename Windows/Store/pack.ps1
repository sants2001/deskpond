$ErrorActionPreference = 'Stop'
if (!$env:STORE_INPUT) { throw 'Set DESKPOND_STORE_INPUT to base64 JSON with identity and recipient' }
$inputData = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($env:STORE_INPUT)) | ConvertFrom-Json
Remove-Item Env:STORE_INPUT
$inputData.identity | ConvertTo-Json | Set-Content build/identity.json -Encoding utf8NoBOM
$inputData.recipient | Set-Content build/recipient.pem -Encoding ascii
$version = ([xml](Get-Content Windows/Deskpond.csproj -Raw)).Project.PropertyGroup.Version
node Windows/Store/package.mjs "build/Windows-$version" Windows/Store/Shell build/Stage build/identity.json *> build/package.log
if ($LASTEXITCODE) {
    $diagnostics = (Get-Content build/package.log -Raw)
    $codes = [regex]::Matches($diagnostics,'(?i)0x[0-9a-f]{8}\b') | ForEach-Object Value | Sort-Object -Unique
    throw "MakePkg failed. Error codes $codes"
}
$files = Get-ChildItem 'build/Stage/package-*/Output/*' -File
if (!($files | Where-Object Extension -eq '.msixvc') -or !($files | Where-Object Extension -eq '.ekb')) { throw 'Missing MSIXVC package or key blob' }
Compress-Archive -LiteralPath $files.FullName -DestinationPath build/Submission.zip
openssl cms -encrypt -binary -aes256 -in build/Submission.zip -outform DER -out build/Deskpond.cms build/recipient.pem
if ($LASTEXITCODE -or (Get-Item build/Deskpond.cms).Length -lt (Get-Item build/Submission.zip).Length) { throw 'Encryption failed' }
Get-FileHash build/Deskpond.cms
