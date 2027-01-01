#Requires -Version 5.1
#Requires -RunAsAdministrator

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:COMPUTERNAME -ne 'DC01') {
    throw 'Run on the dedicated DC01 Windows Server VM.'
}

$lan = Get-NetIPAddress -AddressFamily IPv4 -IPAddress '10.20.0.10'
if ($lan.PrefixLength -ne 24) {
    throw 'Set DC01 to 10.20.0.10/24 on the private Windows LAN first.'
}

$system = Get-CimInstance -ClassName Win32_ComputerSystem
if ($system.PartOfDomain) {
    if ($system.Domain -ieq 'ad.lab.test' -and $system.DomainRole -ge 4) {
        Write-Output 'The lab domain controller is already promoted.'
        return
    }
    throw 'Refusing to promote a computer that already belongs to a domain.'
}

Install-WindowsFeature -Name AD-Domain-Services,DNS -IncludeManagementTools
Import-Module ADDSDeployment
$dsrmPassword = Read-Host 'Enter the new Directory Services Restore Mode password' -AsSecureString
$forest = @{
    DomainName                    = 'ad.lab.test'
    DomainNetbiosName             = 'ADLAB'
    InstallDns                    = $true
    SafeModeAdministratorPassword = $dsrmPassword
}
Test-ADDSForestInstallation @forest
Install-ADDSForest @forest -NoRebootOnCompletion -Confirm:$false
Write-Output 'Promotion finished. Restart DC01 from the console before running the directory configuration.'
