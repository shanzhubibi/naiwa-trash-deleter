param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$target = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\NaiwaTrashDeleter'
if ($Uninstall) {
    $shortcut = Join-Path ([Environment]::GetFolderPath('SendTo')) '喂给奶蛙.lnk'
    if (Test-Path -LiteralPath $shortcut) {
        $shell = New-Object -ComObject WScript.Shell
        if ($shell.CreateShortcut($shortcut).TargetPath -eq (Join-Path $target 'Naiwa.exe')) {
            Remove-Item -LiteralPath $shortcut
        }
    }
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    return
}
$source = Join-Path $PSScriptRoot 'app'
if (!(Test-Path -LiteralPath (Join-Path $source 'Naiwa.exe'))) { throw 'The app directory is missing.' }
New-Item -ItemType Directory -Force -Path $target | Out-Null
Copy-Item -Path (Join-Path $source '*') -Destination $target -Recurse -Force
& (Join-Path $PSScriptRoot 'install-menu.ps1') -Executable (Join-Path $target 'Naiwa.exe')
