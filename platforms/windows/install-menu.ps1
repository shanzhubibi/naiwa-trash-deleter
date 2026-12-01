param([Parameter(Mandatory=$true)][string]$Executable)
$ErrorActionPreference = 'Stop'
$target = (Resolve-Path -LiteralPath $Executable).Path
if ([IO.Path]::GetFileName($target) -ne 'Naiwa.exe') { throw 'Expected Naiwa.exe' }
$sendTo = [Environment]::GetFolderPath('SendTo')
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut((Join-Path $sendTo '喂给奶蛙.lnk'))
$shortcut.TargetPath = $target
$shortcut.Save()
