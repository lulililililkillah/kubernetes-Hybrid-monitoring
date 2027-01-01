#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

$directory = Join-Path (Split-Path -Parent $PSScriptRoot) 'automation\windows'
$scripts = Get-ChildItem -LiteralPath $directory -Filter '*.ps1' -File
if (-not $scripts) {
    throw 'No Windows automation scripts were found.'
}

foreach ($script in $scripts) {
    $tokens = $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile(
        $script.FullName, [ref]$tokens, [ref]$errors
    ) | Out-Null
    if ($errors.Count -gt 0) {
        $message = ($errors | ForEach-Object { "$($_.Extent.StartLineNumber): $($_.Message)" }) -join [Environment]::NewLine
        throw "$($script.Name) has syntax errors. $message"
    }
    Write-Output "PASS: $($script.Name)"
}
