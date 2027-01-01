#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules ActiveDirectory

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:COMPUTERNAME -ne 'DC01' -or (Get-ADDomain -Server localhost).DNSRoot -ine 'ad.lab.test') {
    throw 'Run as an enterprise administrator on the lab DC01 in ad.lab.test.'
}

$caName = 'Lab Root CA'
$config = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
$activeCa = Get-ItemPropertyValue -LiteralPath $config -Name Active -ErrorAction SilentlyContinue
if ($activeCa -and $activeCa -ne $caName) {
    throw 'A different certificate authority is already configured.'
}
if (-not $activeCa) {
    Install-WindowsFeature -Name ADCS-Cert-Authority -IncludeManagementTools
    Import-Module ADCSDeployment
    Install-AdcsCertificationAuthority -CAType EnterpriseRootCa -CACommonName $caName `
        -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' `
        -KeyLength 3072 -HashAlgorithmName SHA256 -ValidityPeriod Years -ValidityPeriodUnits 5 -Force
}

$output = 'C:\Lab\PKI'
New-Item -ItemType Directory -Path $output -Force | Out-Null
$certificate = Join-Path $output 'lab-root-ca.cer'
if (-not (Test-Path -LiteralPath $certificate)) {
    & certutil.exe -config "DC01\$caName" -ca.cert $certificate
    if ($LASTEXITCODE -ne 0) {
        throw 'The CA public certificate export failed.'
    }
}
Get-Item -LiteralPath $certificate
