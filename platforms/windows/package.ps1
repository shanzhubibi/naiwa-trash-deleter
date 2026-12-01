param([string]$PublishedDirectory)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
if (!$PublishedDirectory) {
    $PublishedDirectory = Join-Path $PSScriptRoot 'bin/Release/net10.0-windows/win-x64/publish'
    dotnet publish (Join-Path $PSScriptRoot 'Naiwa.csproj') -c Release -r win-x64 --self-contained -o $PublishedDirectory
    if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed ($LASTEXITCODE)" }
}
python (Join-Path $PSScriptRoot 'package.py') $PublishedDirectory (Join-Path $root 'dist')
if ($LASTEXITCODE -ne 0) { throw "Package creation failed ($LASTEXITCODE)" }
