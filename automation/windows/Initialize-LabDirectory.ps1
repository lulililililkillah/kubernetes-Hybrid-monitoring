#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules ActiveDirectory,DnsServer,Kds

[CmdletBinding()]
param(
    [switch]$CreateKeycloakBindAccount,
    [switch]$CreateKdsRootKey
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:COMPUTERNAME -ne 'DC01') {
    throw 'Run on the dedicated DC01 Windows Server VM.'
}
$domain = Get-ADDomain -Server localhost
if ($domain.DNSRoot -ine 'ad.lab.test') {
    throw 'Refusing to modify any domain except ad.lab.test.'
}

$gateway = [ipaddress]'10.20.0.1'
$forwarders = @((Get-DnsServerForwarder).IPAddress)
if ($forwarders.Count -ne 1 -or $forwarders[0] -ne $gateway) {
    Set-DnsServerForwarder -IPAddress $gateway
}

$domainDn = $domain.DistinguishedName
$labOu = "OU=Lab,$domainDn"
if (-not (Get-ADOrganizationalUnit -LDAPFilter '(ou=Lab)' -SearchBase $domainDn -SearchScope OneLevel)) {
    New-ADOrganizationalUnit -Name Lab -Path $domainDn
}
foreach ($name in 'Groups', 'Service Accounts', 'Servers', 'Workstations') {
    if (-not (Get-ADOrganizationalUnit -LDAPFilter "(ou=$name)" -SearchBase $labOu -SearchScope OneLevel)) {
        New-ADOrganizationalUnit -Name $name -Path $labOu
    }
}

$groupsOu = "OU=Groups,$labOu"
$groups = @(
    'Lab-K8s-Admins', 'Lab-K8s-Viewers',
    'Lab-Grafana-Admins', 'Lab-Grafana-Viewers',
    'Lab-Argo-Admins', 'Lab-Argo-Viewers',
    'Lab-Invoice-gMSA-Hosts'
)
foreach ($name in $groups) {
    $group = Get-ADGroup -LDAPFilter "(sAMAccountName=$name)"
    if (-not $group) {
        New-ADGroup -Name $name -SamAccountName $name -GroupCategory Security -GroupScope Global -Path $groupsOu
    } elseif ($group.DistinguishedName -ine "CN=$name,$groupsOu" -or
              $group.GroupCategory -ne 'Security' -or $group.GroupScope -ne 'Global') {
        throw "Existing group $name does not match the lab definition."
    }
}

if ($CreateKeycloakBindAccount) {
    $accountsOu = "OU=Service Accounts,$labOu"
    $bind = Get-ADUser -LDAPFilter '(sAMAccountName=svc-keycloak)'
    if (-not $bind) {
        $password = Read-Host 'Enter the password already recorded in the approved credential store' -AsSecureString
        New-ADUser -Name svc-keycloak -SamAccountName svc-keycloak -Path $accountsOu `
            -AccountPassword $password -Enabled $true -ChangePasswordAtLogon $false
    } elseif ($bind.DistinguishedName -ine "CN=svc-keycloak,$accountsOu") {
        throw 'The existing Keycloak account is outside the lab service-accounts OU.'
    }
}

if ($CreateKdsRootKey -and -not (Get-KdsRootKey)) {
    Add-KdsRootKey -EffectiveImmediately | Out-Null
    Write-Output 'A KDS root key was created. Allow 10 hours before creating the gMSA.'
}

Write-Output 'Directory and DNS checks completed. Review the group membership in Phase 06.'
