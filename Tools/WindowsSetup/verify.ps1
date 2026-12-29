$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
Set-Location (Join-Path $root 'build/WindowsSetup')
$version = ([xml](Get-Content "$root/Windows/Deskpond.csproj" -Raw)).Project.PropertyGroup.Version
Add-Type -AssemblyName System.Windows.Forms
$dest=Join-Path $env:LOCALAPPDATA 'Deskpond Desktop'
$shortcut=Join-Path ([Environment]::GetFolderPath('Programs')) 'Deskpond.lnk'
$save=Join-Path $env:LOCALAPPDATA 'Deskpond'
if ($env:GITHUB_ACTIONS -ne 'true' -or (Test-Path $dest) -or (Test-Path $shortcut) -or (Test-Path $save)) {throw 'Requires disposable Windows runner'}
New-Item -Type Directory $save | Out-Null
Set-Content "$save\save.xml" 'preserve'
$assembly=[Reflection.Assembly]::LoadFile((Resolve-Path "Deskpond-$version-Setup.exe").Path)
function Show-Setup {
    $dialog=[Activator]::CreateInstance($assembly.GetType('Setup'),$true)
    $dialog.Show()
    [Windows.Forms.Application]::DoEvents()
    return $dialog
}
function Save-View($name) {
    $image=New-Object Drawing.Bitmap($dialog.Width,$dialog.Height)
    $dialog.DrawToBitmap($image,[Drawing.Rectangle]::new(0,0,$dialog.Width,$dialog.Height))
    $image.Save("$PWD\$name.png",[Drawing.Imaging.ImageFormat]::Png)
    $image.Dispose()
}
$dialog=Show-Setup
Save-View 'Welcome'
$dialog.CancelButton.PerformClick()
if(Test-Path $dest){throw 'Cancel wrote files'}
$dialog=Show-Setup
$dialog.AcceptButton.PerformClick()
$limit=(Get-Date).AddSeconds(80)
while(!$dialog.CancelButton.Enabled -and (Get-Date) -lt $limit) {
    [Windows.Forms.Application]::DoEvents()
    Start-Sleep -Milliseconds 100
}
Save-View 'Result'
if($dialog.AcceptButton.Text -ne 'Open Deskpond'){throw ($dialog.Controls.Text -join ', ')}
$dialog.Close()
if(!(Test-Path $shortcut)){throw 'Missing shortcut'}
foreach($file in Get-ChildItem payload -File -Recurse) {
    $copy = $dest+$file.FullName.Substring("$PWD\payload".Length)
    if ((Get-FileHash $copy).Hash -ne (Get-FileHash $file.FullName).Hash) {throw "Changed file $copy"}
}
$dialog=Show-Setup
if($dialog.AcceptButton.Enabled){throw 'Unexpected overwrite'}
$dialog.Close()
$test=Start-Process "$dest\Deskpond.exe" -ArgumentList '--test' -WorkingDirectory $PWD -PassThru
if(!$test.WaitForExit(90000) -or $test.ExitCode -ne 0){throw 'Game test failed'}
if (!(Select-String -Path test.txt -SimpleMatch 'Installer keeps ZIP updates disabled passed' -Quiet)) {throw 'Installer isolation check failed'}
Get-Content test.txt
$remove=Start-Process msiexec.exe -ArgumentList '/x Deskpond.msi /qn /norestart' -PassThru -Wait
if($remove.ExitCode -ne 0 -or (Test-Path "$dest\Deskpond.exe") -or (Test-Path $shortcut) -or (Get-Content "$save\save.xml") -ne 'preserve') {throw 'Uninstall or save preservation failed'}
Write-Output 'PASS cancel, setup, payload hashes, Start menu, duplicate protection, game tests, uninstall and save preservation'
