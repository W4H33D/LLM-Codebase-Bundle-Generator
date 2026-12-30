<#
.SYNOPSIS
    Bundles a project's directory structure and text-based source files into one file for LLM review.

.DESCRIPTION
    Excludes common virtual environments, IDE settings, caches, build outputs, binaries,
    screenshots, and other generated artifacts. Excluded folders are shown as collapsed
    entries (e.g. .venv/) in the tree without expanding their contents, and are omitted
    from the bundled file contents.

.PARAMETER FolderPath
    The project directory to bundle. If omitted, the script displays help and exits.

.PARAMETER OutputDirectory
    Directory in which to create the bundle. Defaults to the current directory.

.PARAMETER OutputFile
    Optional explicit output filename. By default, a timestamped filename is generated.

.PARAMETER ExcludeFolders
    Additional directory names to exclude, in addition to the built-in exclusions.

.PARAMETER ExcludeExtensions
    Additional file extensions to exclude, such as '.csv' or '.dat'.

.PARAMETER HashAlgorithm
    Fast checksum algorithm for the summary: MD5 (default, fastest), SHA1, SHA256, or None.

.PARAMETER Help
    Display usage information.
#>
[CmdletBinding()]
param (
    [Parameter(Position = 0)]
    [string]$FolderPath,

    [string]$OutputDirectory = (Get-Location).Path,

    [string]$OutputFile,

    [string[]]$ExcludeFolders = @(),

    [string[]]$ExcludeExtensions = @(),

    [ValidateSet('MD5', 'SHA1', 'SHA256', 'None')]
    [string]$HashAlgorithm = 'MD5',

    [switch]$Help
)

function Show-Usage {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '                 LLM PROJECT BUNDLER' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host 'Usage:' -ForegroundColor Yellow
    Write-Host '  .\bundle_project_updated_v2.ps1 -FolderPath <project-folder> [options]'
    Write-Host ''
    Write-Host 'Parameters:' -ForegroundColor Yellow
    Write-Host '  -FolderPath <path>             Project folder to bundle (required).'
    Write-Host '  -OutputDirectory <path>        Where the bundle will be saved (default: current dir).'
    Write-Host '  -OutputFile <filename>         Custom output filename (default: timestamped .txt).'
    Write-Host '  -ExcludeFolders <names>        Comma-separated list of extra folder names to exclude.'
    Write-Host '                                 Merged with built-in exclusions (matched by name).'
    Write-Host '  -ExcludeExtensions <exts>      Comma-separated list of extra file extensions to exclude'
    Write-Host '                                 (with or without leading dot, e.g. ".csv" or "csv").'
    Write-Host '  -HashAlgorithm <alg>           Checksum algorithm: MD5 (default), SHA1, SHA256, or None.'
    Write-Host '  -Help                          Show this help message.'
    Write-Host ''
    Write-Host 'Built-in Excluded Folders:' -ForegroundColor Yellow
    Write-Host '  .git, .hg, .svn, .venv, venv, env, .env, __pycache__, .pytest_cache,' -ForegroundColor DarkGray
    Write-Host '  .mypy_cache, .ruff_cache, .idea, .vscode, .flet, .dart_tool, .gradle,' -ForegroundColor DarkGray
    Write-Host '  node_modules, bower_components, build, dist, target, out, bin, obj,' -ForegroundColor DarkGray
    Write-Host '  coverage, htmlcov, logs, tmp, temp' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host 'Built-in Excluded Extensions:' -ForegroundColor Yellow
    Write-Host '  Binaries/libs (.exe, .dll, .so, .dylib, .class, .pyc, .whl, .jar, ...),' -ForegroundColor DarkGray
    Write-Host '  Images (.png, .jpg, .jpeg, .gif, .webp, .psd, ...), Archives (.zip, .7z, .tar, ...),' -ForegroundColor DarkGray
    Write-Host '  Media (.mp3, .wav, .mp4, .mov, ...), DBs/Logs (.db, .sqlite, .log, .tmp, ...)' -ForegroundColor DarkGray
    Write-Host '  Note: Files matching screenshot/capture patterns are also skipped.' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host 'Examples:' -ForegroundColor Yellow
    Write-Host '  .\bundle_project_updated_v2.ps1 -FolderPath "D:\Projects\MyApp"'
    Write-Host '  .\bundle_project_updated_v2.ps1 -FolderPath ".\MyApp" -ExcludeFolders "coverage","logs","migrations"'
    Write-Host '  .\bundle_project_updated_v2.ps1 -FolderPath ".\MyApp" -ExcludeExtensions ".csv",".lock","snap"'
    Write-Host '  .\bundle_project_updated_v2.ps1 -FolderPath ".\MyApp" -ExcludeFolders "vendor" -HashAlgorithm SHA256'
    Write-Host ''
}

if ($Help -or $PSBoundParameters.Count -eq 0) {
    Show-Usage
    return
}

if ([string]::IsNullOrWhiteSpace($FolderPath)) {
    Write-Host 'ERROR: -FolderPath is required.' -ForegroundColor Red
    Show-Usage
    exit 1
}

if (-not (Test-Path -LiteralPath $FolderPath -PathType Container)) {
    Write-Host "ERROR: Project folder does not exist: $FolderPath" -ForegroundColor Red
    exit 1
}

$targetPath = (Resolve-Path -LiteralPath $FolderPath).Path.TrimEnd('\', '/')
$outputDirectoryPath = [System.IO.Path]::GetFullPath($OutputDirectory)

if (-not (Test-Path -LiteralPath $outputDirectoryPath -PathType Container)) {
    New-Item -ItemType Directory -Path $outputDirectoryPath -Force | Out-Null
}

$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
if ([string]::IsNullOrWhiteSpace($OutputFile)) {
    $OutputFile = "llm_codebase_bundle_$timestamp.txt"
}
$outputPath = [System.IO.Path]::GetFullPath((Join-Path $outputDirectoryPath $OutputFile))

# Built-in directory exclusions (case-insensitive HashSet for O(1) lookups)
$excludedFolderSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($name in @(
    '.git', '.hg', '.svn', '.venv', 'venv', 'env', '.env',
    '__pycache__', '.pytest_cache', '.mypy_cache', '.ruff_cache',
    '.idea', '.vscode', '.flet', '.dart_tool', '.gradle',
    'node_modules', 'bower_components',
    'build', 'dist', 'target', 'out', 'bin', 'obj',
    'coverage', 'htmlcov', 'logs', 'tmp', 'temp'
)) {
    [void]$excludedFolderSet.Add($name)
}
foreach ($name in $ExcludeFolders) {
    if (-not [string]::IsNullOrWhiteSpace($name)) {
        [void]$excludedFolderSet.Add($name.Trim())
    }
}

# Built-in file exclusions
$excludedExtSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($ext in @(
    '.exe', '.msi', '.dll', '.so', '.dylib', '.bin', '.app', '.class', '.pyc', '.pyo', '.pyd',
    '.png', '.jpg', '.jpeg', '.gif', '.bmp', '.ico', '.webp', '.tif', '.tiff', '.heic', '.psd',
    '.pdf', '.zip', '.7z', '.rar', '.tar', '.gz', '.bz2', '.xz',
    '.mp3', '.wav', '.ogg', '.flac', '.mp4', '.mov', '.avi', '.mkv',
    '.db', '.sqlite', '.sqlite3', '.log', '.tmp', '.bak', '.cache',
    '.whl', '.jar', '.war', '.pak', '.pdb', '.obj'
)) {
    [void]$excludedExtSet.Add($ext)
}
foreach ($ext in $ExcludeExtensions) {
    $clean = $ext.Trim()
    if (-not [string]::IsNullOrWhiteSpace($clean)) {
        if (-not $clean.StartsWith('.')) { $clean = '.' + $clean }
        [void]$excludedExtSet.Add($clean)
    }
}

function Test-ExcludedFile {
    param([System.IO.FileInfo]$File)

    if ($File.FullName -eq $outputPath) { return $true }
    if ($excludedFolderSet.Contains($File.Name)) { return $true }
    if ($excludedExtSet.Contains($File.Extension)) { return $true }
    if ($File.Name -match '(?i)(^|[._ -])(screenshot|screen[-_ ]?shot|screen[-_ ]?capture|capture)([._ -]|$)') { return $true }
    return $false
}

function Get-FastFileHash {
    param(
        [string]$Path,
        [string]$Algorithm
    )

    if ($Algorithm -eq 'None') { return 'SKIPPED' }

    $hasher = switch ($Algorithm) {
        'MD5'    { [System.Security.Cryptography.MD5]::Create() }
        'SHA1'   { [System.Security.Cryptography.SHA1]::Create() }
        'SHA256' { [System.Security.Cryptography.SHA256]::Create() }
    }

    try {
        $stream = [System.IO.File]::OpenRead($Path)
        try {
            $bufStream = [System.IO.BufferedStream]::new($stream, 1048576)
            try {
                $bytes = $hasher.ComputeHash($bufStream)
                return ([System.BitConverter]::ToString($bytes)).Replace('-', '')
            } finally {
                $bufStream.Dispose()
            }
        } finally {
            $stream.Dispose()
        }
    } finally {
        $hasher.Dispose()
    }
}

function Build-TreeNode {
    param([System.IO.DirectoryInfo]$Dir)

    $node = [PSCustomObject]@{
        Name       = $Dir.Name
        FullName   = $Dir.FullName
        IsDir      = $true
        IsExcluded = $false
        Children   = [System.Collections.Generic.List[object]]::new()
    }

    $entries = @()
    try {
        $entries = $Dir.GetFileSystemInfos() | Sort-Object @{ Expression = { -not $_.PSIsContainer } }, Name
    } catch {
        return $node
    }

    foreach ($entry in $entries) {
        if ($entry.FullName -eq $outputPath) { continue }

        if ($entry -is [System.IO.DirectoryInfo]) {
            if ($excludedFolderSet.Contains($entry.Name)) {
                $node.Children.Add([PSCustomObject]@{
                    Name       = $entry.Name + '/'
                    FullName   = $entry.FullName
                    IsDir      = $true
                    IsExcluded = $true
                    Children   = @()
                })
            } else {
                $node.Children.Add((Build-TreeNode -Dir $entry))
            }
        } else {
            if (-not (Test-ExcludedFile -File $entry)) {
                $node.Children.Add([PSCustomObject]@{
                    Name       = $entry.Name
                    FullName   = $entry.FullName
                    IsDir      = $false
                    IsExcluded = $false
                    Children   = @()
                })
            }
        }
    }

    return $node
}

function Write-TreeLines {
    param(
        [object]$Node,
        [string]$Prefix,
        [System.Text.StringBuilder]$Builder
    )

    $children = @($Node.Children)
    for ($i = 0; $i -lt $children.Count; $i++) {
        $child = $children[$i]
        $isLast = ($i -eq ($children.Count - 1))
        $connector = if ($isLast) { '\-- ' } else { '|-- ' }
        $label = if ($child.IsExcluded) { "$($child.Name) [excluded]" } else { $child.Name }

        [void]$Builder.AppendLine("$Prefix$connector$label")

        if ($child.IsDir -and -not $child.IsExcluded) {
            $nextPrefix = $Prefix + $(if ($isLast) { '    ' } else { '|   ' })
            Write-TreeLines -Node $child -Prefix $nextPrefix -Builder $Builder
        }
    }
}

function Collect-IncludedFiles {
    param(
        [object]$Node,
        [System.Collections.Generic.List[object]]$Files
    )

    foreach ($child in $Node.Children) {
        if ($child.IsExcluded) { continue }
        if ($child.IsDir) {
            Collect-IncludedFiles -Node $child -Files $Files
        } else {
            $Files.Add($child)
        }
    }
}

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '                 LLM PROJECT BUNDLER' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host "Target Folder : $targetPath" -ForegroundColor Yellow
Write-Host "Output File   : $outputPath" -ForegroundColor Yellow

$sortedExcludedFolders = @($excludedFolderSet | Sort-Object)
$sortedExcludedExts = @($excludedExtSet | Sort-Object)

Write-Host "Excluded Dirs ($($sortedExcludedFolders.Count)) : $($sortedExcludedFolders -join ', ')" -ForegroundColor DarkGray
Write-Host "Excluded Exts ($($sortedExcludedExts.Count))  : $($sortedExcludedExts -join ', ')" -ForegroundColor DarkGray

$oldBundleFiles = Get-ChildItem -LiteralPath $outputDirectoryPath -File -Filter 'llm_codebase_bundle_*.txt' -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -ne $outputPath }

if ($oldBundleFiles) {
    Write-Host "`nRemoving previous llm_codebase_bundle_*.txt file(s)..." -ForegroundColor Yellow
    foreach ($oldFile in $oldBundleFiles) {
        Remove-Item -LiteralPath $oldFile.FullName -Force -ErrorAction Stop
        Write-Host "  Deleted: $($oldFile.Name)" -ForegroundColor DarkGray
    }
}

Write-Host "`n[1/3] Scanning project & building tree..." -ForegroundColor Green
$rootDir = [System.IO.DirectoryInfo]::new($targetPath)
$rootTree = Build-TreeNode -Dir $rootDir

$treeBuilder = [System.Text.StringBuilder]::new()
[void]$treeBuilder.AppendLine('=========================================================================')
[void]$treeBuilder.AppendLine('PROJECT DIRECTORY STRUCTURE')
[void]$treeBuilder.AppendLine("Target Root: $($rootDir.Name)")
[void]$treeBuilder.AppendLine("Generated  : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')")
[void]$treeBuilder.AppendLine('=========================================================================')
[void]$treeBuilder.AppendLine("$($rootDir.Name)/")
Write-TreeLines -Node $rootTree -Prefix '' -Builder $treeBuilder

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText($outputPath, $treeBuilder.ToString(), $utf8NoBom)

Write-Host '[2/3] Extracting source code contents...' -ForegroundColor Green
$includedFiles = [System.Collections.Generic.List[object]]::new()
Collect-IncludedFiles -Node $rootTree -Files $includedFiles

$writer = [System.IO.StreamWriter]::new($outputPath, $true, $utf8NoBom)
try {
    $writer.WriteLine()
    $writer.WriteLine('=========================================================================')
    $writer.WriteLine('PROJECT FILE CONTENTS')
    $writer.WriteLine('=========================================================================')

    $fileCount = 0
    foreach ($file in $includedFiles) {
        $relativePath = $file.FullName.Substring($targetPath.Length).TrimStart('\', '/')
        $writer.WriteLine()
        $writer.WriteLine("--- START OF FILE: $relativePath ---")

        try {
            $content = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)
            $writer.WriteLine($content)
        } catch {
            $writer.WriteLine("[Error reading file: $($_.Exception.Message)]")
        }

        $writer.WriteLine("--- END OF FILE: $relativePath ---")
        $fileCount++
    }
} finally {
    $writer.Dispose()
}

Write-Host '[3/3] Computing checksum & finalizing...' -ForegroundColor Green
$hash = Get-FastFileHash -Path $outputPath -Algorithm $HashAlgorithm

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host "SUCCESS: Bundled $fileCount files." -ForegroundColor Green
Write-Host "Output   : $outputPath" -ForegroundColor Yellow
Write-Host "$HashAlgorithm      : $hash" -ForegroundColor DarkGray
Write-Host "Action   : Upload '$OutputFile' to your LLM client." -ForegroundColor Green
Write-Host '============================================================' -ForegroundColor Cyan
