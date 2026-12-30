    "Generated : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')"
    '========================================================================='
) | Set-Content -LiteralPath $outputPath -Encoding UTF8

foreach ($item in ($eligibleItems | Sort-Object FullName)) {
    $relativePath = $item.FullName.Substring($targetPath.Length).TrimStart('\', '/')
    if ($item.PSIsContainer) {
        Add-Content -LiteralPath $outputPath -Value "dir/  $relativePath" -Encoding UTF8
    } else {
        Add-Content -LiteralPath $outputPath -Value "file: $relativePath" -Encoding UTF8
    }
}

Write-Host '[2/3] Extracting source code contents...' -ForegroundColor Green
Add-Content -LiteralPath $outputPath -Value "`n=========================================================================" -Encoding UTF8
Add-Content -LiteralPath $outputPath -Value 'PROJECT FILE CONTENTS' -Encoding UTF8
Add-Content -LiteralPath $outputPath -Value '=========================================================================' -Encoding UTF8

$fileCount = 0
$sourceFiles = @($eligibleItems | Where-Object { -not $_.PSIsContainer } | Sort-Object FullName)

foreach ($file in $sourceFiles) {
    $relativePath = $file.FullName.Substring($targetPath.Length).TrimStart('\', '/')
    Add-Content -LiteralPath $outputPath -Value "`n--- START OF FILE: $relativePath ---" -Encoding UTF8

    try {
        $content = Get-Content -LiteralPath $file.FullName -Encoding UTF8 -Raw -ErrorAction Stop
        Add-Content -LiteralPath $outputPath -Value $content -Encoding UTF8
    } catch {
        Add-Content -LiteralPath $outputPath -Value "[Error reading file: $($_.Exception.Message)]" -Encoding UTF8
    }

    Add-Content -LiteralPath $outputPath -Value "--- END OF FILE: $relativePath ---" -Encoding UTF8
    $fileCount++
}

# SHA-256 is printed as a verification fingerprint; timestamp in the filename identifies the run.
$hash = (Get-FileHash -LiteralPath $outputPath -Algorithm SHA256).Hash

Write-Host '[3/3] Finalizing file generation...' -ForegroundColor Green
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host "SUCCESS: Bundled $fileCount files." -ForegroundColor Green
Write-Host "Output   : $outputPath" -ForegroundColor Yellow
Write-Host "SHA-256  : $hash" -ForegroundColor DarkGray
Write-Host "Action   : Upload '$OutputFile' to your LLM client." -ForegroundColor Green
Write-Host '============================================================' -ForegroundColor Cyan
