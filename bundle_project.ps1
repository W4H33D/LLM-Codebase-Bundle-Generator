<#
.SYNOPSIS
    Bundles a project folder's structure and code files into a single text file for LLM upload.
.PARAMETER FolderPath
    The target directory containing the project files. Can be absolute or relative.
.PARAMETER OutputFile
    The name of the generated bundle file. Defaults to "llm_codebase_bundle.txt".
.EXAMPLE
    .\Bundle-Project.ps1 -FolderPath "C:\Users\Name\Projects\My-App"
#>
param (
    [Parameter(Mandatory = $true, HelpMessage = "Please provide the path to your project folder.")]
    [ValidateScript({ Test-Path $_ -PathType Container })]
    [string]$FolderPath,

    [Parameter(Mandatory = $false)]
    [string]$OutputFile = "llm_codebase_bundle.txt"
)

# Resolve path to absolute form
$targetPath = (Resolve-Path $FolderPath).Path
$outputPath = Join-Path $PWD $OutputFile

# Define global standard exclusions (Folders & Binary/Irrelevant extensions)
$excludeFolders = '(\\(\.git|\.venv|venv|__pycache__|\.idea|\.vscode|node_modules|build|dist|target|out|env)\b)'
$excludeExtensions = '\.(exe|dll|so|dylib|png|jpg|jpeg|gif|ico|pdf|zip|tar|gz|7z|mp3|mp4|pyc|pyd|db|sqlite)$'

Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "   LLM PROJECT BUNDLER TOOL                       " -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "Target Folder : $targetPath" -ForegroundColor Yellow
Write-Host "Output File   : $outputPath" -ForegroundColor Yellow

# Clean previous runs
if (Test-Path $outputPath) { Remove-Item $outputPath -Force }

Write-Host "`n[1/3] Generating directory structure tree..." -ForegroundColor Green
Add-Content -Path $outputPath -Value "========================================================================="
Add-Content -Path $outputPath -Value "PROJECT DIRECTORY STRUCTURE"
Add-Content -Path $outputPath -Value "Target Root: $((Split-Path -Leaf $targetPath))"
Add-Content -Path $outputPath -Value "========================================================================="

# Fetch structure cleanly
Get-ChildItem -Path $targetPath -Recurse | 
    Where-Object { $_.FullName -notmatch $excludeFolders } | 
    ForEach-Object {
        $relativePath = $_.FullName.Substring($targetPath.Length).TrimStart('\')
        if ($_.PSIsContainer) {
            Add-Content -Path $outputPath -Value "dir/  $relativePath"
        } else {
            Add-Content -Path $outputPath -Value "file: $relativePath"
        }
    }

Write-Host "[2/3] Extracting source code contents..." -ForegroundColor Green
Add-Content -Path $outputPath -Value "`n========================================================================="
Add-Content -Path $outputPath -Value "PROJECT FILE CONTENTS"
Add-Content -Path $outputPath -Value "========================================================================="

# Fetch and read allowed files
$fileCount = 0
Get-ChildItem -Path $targetPath -Recurse -File | 
    Where-Object { ($_.FullName -notmatch $excludeFolders) -and ($_.Extension -notmatch $excludeExtensions) } | 
    ForEach-Object {
        $relativePath = $_.FullName.Substring($targetPath.Length).TrimStart('\')
        
        Add-Content -Path $outputPath -Value "`n--- START OF FILE: $relativePath ---"
        try {
            # Stream text with safe UTF8 reading to protect character layouts
            $content = Get-Content -Path $_.FullName -Encoding UTF8 -Raw -ErrorAction Stop
            Add-Content -Path $outputPath -Value $content
        } catch {
            Add-Content -Path $outputPath -Value "[Error reading file: $_.Exception.Message]"
        }
        Add-Content -Path $outputPath -Value "--- END OF FILE: $relativePath ---"
        $fileCount++
    }

Write-Host "[3/3] Finalizing file generation..." -ForegroundColor Green
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "SUCCESS: Neatly packed $fileCount files!" -ForegroundColor Green
Write-Host "Action Needed: Drag and drop '$OutputFile' into your LLM Client." -ForegroundColor Green
Write-Host "==================================================" -ForegroundColor Cyan
