<#
.SYNOPSIS
    Bundles a project's directory structure and text files for sharing with an LLM.
.PARAMETER FolderPath
    The project directory to bundle. Defaults to the current directory.
.PARAMETER OutputFile
    Output file path, relative to the current directory unless absolute. Defaults to a timestamped bundle.
.EXAMPLE
    .\bundle_project.ps1
.EXAMPLE
    .\bundle_project.ps1 -FolderPath "C:\Projects\My-App" -OutputFile "my-app-context.txt"
#>
param (
    [Parameter()]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string]$FolderPath = '.',

    [Parameter()]
    [string]$OutputFile = "llm_codebase_bundle_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
)

$ErrorActionPreference = 'Stop'
$targetPath = (Resolve-Path -LiteralPath $FolderPath).Path.TrimEnd('\', '/')
$outputPath = if ([System.IO.Path]::IsPathRooted($OutputFile)) {
    [System.IO.Path]::GetFullPath($OutputFile)
} else {
    [System.IO.Path]::GetFullPath((Join-Path -Path (Get-Location).Path -ChildPath $OutputFile))
}
$excludedDirectories = @(
    '.git', '.hg', '.svn', '.venv', 'venv', 'env', '__pycache__',
    '.idea', '.vscode', 'node_modules', 'build', 'dist', 'target', 'out',
    'bin', 'obj', 'coverage'
)
$excludedExtensions = @(
    '.exe', '.dll', '.so', '.dylib', '.png', '.jpg', '.jpeg', '.gif', '.ico',
    '.pdf', '.zip', '.tar', '.gz', '.7z', '.mp3', '.mp4', '.pyc', '.pyd',
    '.db', '.sqlite', '.sqlite3', '.class', '.jar', '.bin'
)
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host 'LLM PROJECT BUNDLER' -ForegroundColor Cyan
Write-Host "Target : $targetPath" -ForegroundColor Yellow
Write-Host "Output : $outputPath" -ForegroundColor Yellow

$eligibleItems = @(
    Get-ChildItem -LiteralPath $targetPath -Recurse -Force -ErrorAction Stop |
        Where-Object {
            $relativePath = $_.FullName.Substring($targetPath.Length).TrimStart('\', '/')
            $pathParts = $relativePath -split '[\\/]'
            $insideExcludedDirectory = @($pathParts | Where-Object { $excludedDirectories -contains $_ }).Count -gt 0
            $isOutputFile = [string]::Equals($_.FullName, $outputPath, [System.StringComparison]::OrdinalIgnoreCase)
            $isSensitiveFile = (-not $_.PSIsContainer) -and (
                ($_.Name -match '^\.env(?:\.|$)') -or
                ($_.Name -match '\.(pem|key|p12|pfx)$')
            )
            $hasExcludedExtension = (-not $_.PSIsContainer) -and ($excludedExtensions -contains $_.Extension.ToLowerInvariant())
            -not ($insideExcludedDirectory -or $isOutputFile -or $isSensitiveFile -or $hasExcludedExtension)
        } |
        Sort-Object FullName
)

@(
    '========================================================================='
    'PROJECT DIRECTORY STRUCTURE'
    "Target Root: $(Split-Path -Leaf $targetPath)"
    "Generated : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')"
    '========================================================================='
) | Set-Content -LiteralPath $outputPath -Encoding UTF8

foreach ($item in $eligibleItems) {
    $relativePath = $item.FullName.Substring($targetPath.Length).TrimStart('\', '/')
    if ($item.PSIsContainer) {
        Add-Content -LiteralPath $outputPath -Value "dir/  $relativePath" -Encoding UTF8
    } else {
        Add-Content -LiteralPath $outputPath -Value "file: $relativePath" -Encoding UTF8
    }
}

Write-Host '[2/3] Extracting project file contents...' -ForegroundColor Green
Add-Content -LiteralPath $outputPath -Value "`n=========================================================================" -Encoding UTF8
Add-Content -LiteralPath $outputPath -Value 'PROJECT FILE CONTENTS' -Encoding UTF8
Add-Content -LiteralPath $outputPath -Value '=========================================================================' -Encoding UTF8

$sourceFiles = @($eligibleItems | Where-Object { -not $_.PSIsContainer })
foreach ($file in $sourceFiles) {
    $relativePath = $file.FullName.Substring($targetPath.Length).TrimStart('\', '/')
    Add-Content -LiteralPath $outputPath -Value "`n--- START OF FILE: $relativePath ---" -Encoding UTF8
    $content = Get-Content -LiteralPath $file.FullName -Encoding UTF8 -Raw -ErrorAction Stop
    Add-Content -LiteralPath $outputPath -Value $content -Encoding UTF8
    Add-Content -LiteralPath $outputPath -Value "--- END OF FILE: $relativePath ---" -Encoding UTF8
}

$hash = (Get-FileHash -LiteralPath $outputPath -Algorithm SHA256).Hash
Write-Host '[3/3] Bundle complete.' -ForegroundColor Green
Write-Host "Bundled files : $($sourceFiles.Count)" -ForegroundColor Green
Write-Host "Output        : $outputPath" -ForegroundColor Yellow
Write-Host "SHA-256       : $hash" -ForegroundColor DarkGray
Write-Host 'Review the bundle for sensitive or private information before sharing it.' -ForegroundColor Yellow
