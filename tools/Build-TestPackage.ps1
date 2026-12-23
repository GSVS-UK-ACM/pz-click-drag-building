[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$source = Join-Path $project 'src/PZClickDragBuilding'
$output = Join-Path $project 'dist'
$metadata = Get-Content -Raw -LiteralPath (Join-Path $source '42/mod.info')
if ($metadata -notmatch '(?m)^modversion=([\d.]+)\r?$') { throw 'Missing modversion in mod.info.' }
$version = $Matches[1]
if ($metadata -notmatch '(?m)^pzversion=([\d.]+)\r?$') { throw 'Missing pzversion in mod.info.' }
$gameVersion = $Matches[1]

New-Item -ItemType Directory -Force -Path $output | Out-Null
$package = Join-Path $output "PZClickDragBuilding-$version-PZ-$gameVersion.zip"
$candidate = Join-Path $output ([IO.Path]::GetRandomFileName())
Add-Type -AssemblyName System.IO.Compression.FileSystem
$files = @(Get-ChildItem -LiteralPath $source -Recurse -File | Where-Object Name -ne '.gitkeep')
$archive = [IO.Compression.ZipFile]::Open($candidate, [IO.Compression.ZipArchiveMode]::Create)
try {
    [void]$archive.CreateEntry('PZClickDragBuilding/common/')
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($source.Length + 1).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, "PZClickDragBuilding/$relative")
    }
} finally {
    $archive.Dispose()
}

$archive = [IO.Compression.ZipFile]::OpenRead($candidate)
try {
    if ($archive.Entries.Count -ne $files.Count + 1) { throw 'Unexpected ZIP entry count.' }
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($source.Length + 1).Replace('\', '/')
        $entry = $archive.GetEntry("PZClickDragBuilding/$relative")
        if (!$entry) { throw "Missing ZIP entry $relative." }
        $stream = $entry.Open()
        try {
            $archived = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash
            $original = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            if ($archived -ne $original) { throw "ZIP hash differs for $relative." }
        } finally {
            $stream.Dispose()
        }
    }
} finally {
    $archive.Dispose()
}

[IO.File]::Move($candidate, $package, $true)
Get-FileHash -LiteralPath $package -Algorithm SHA256
