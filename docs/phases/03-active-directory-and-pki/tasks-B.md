# Windows lead — build DC01

## Install and address the VM

On the **physical Windows host**, create **DC01** in VMware Workstation Pro under `D:\Lab\VMs\DC01`. Its configuration file is `D:\Lab\VMs\DC01\DC01.vmx`. Use the [Phase 00 Windows setup](../00-inventory/tasks-B.md#4-create-the-windows-server-test-vm) with Windows Server 2025, **Desktop Experience**, 2 vCPUs, 4 GiB RAM, and a separate virtual disk sized for the base OS and backups. Attach its adapter to the permanent VMware LAN segment `hybrid-lab-windows`. The Ubuntu router provides internet access.

On the **DC01 guest console**, open Windows PowerShell as the **guest's local Administrator**. Find the connected adapter and enter its name when prompted.

```powershell
Get-NetAdapter | Format-Table Name, MacAddress, Status
$LabAdapter = Read-Host 'Connected LAN adapter name'
New-NetIPAddress -InterfaceAlias $LabAdapter -IPAddress '10.20.0.10' -PrefixLength 24 -DefaultGateway '10.20.0.1'
Set-DnsClientServerAddress -InterfaceAlias $LabAdapter -ServerAddresses '10.20.0.1'
Rename-Computer -NewName DC01 -Restart
```

The address command is for a fresh guest. On a retry, inspect `Get-NetIPAddress` and skip any address already configured correctly. Keep the gateway as the initial resolver to complete OS updates and activation. [Static address](https://learn.microsoft.com/en-us/powershell/module/nettcpip/new-netipaddress) · [DNS client configuration](https://learn.microsoft.com/en-us/powershell/module/dnsclient/set-dnsclientserveraddress)

## Promote the forest

On **DC01**, use **administrator Windows PowerShell**. Place the reviewed checkout at `C:\Lab\kubernetes-Hybrid-monitoring` on the guest. Open that directory and run:

```powershell
Set-Location 'C:\Lab\kubernetes-Hybrid-monitoring'
.\automation\windows\Initialize-LabForest.ps1
Restart-Computer
```

The script checks the machine name, IP and domain membership, installs AD DS and DNS, and prompts for a separate DSRM password. Keep it in the recovery credential store. After restart, sign in as `ADLAB\Administrator`. Set the DC's NIC to use its own DNS. The AD zone resolves locally and the gateway handles non-AD requests after the next step. [Microsoft forest installation](https://learn.microsoft.com/en-us/powershell/module/addsdeployment/install-addsforest)

```powershell
$LabAdapter = (Get-NetIPAddress -AddressFamily IPv4 -IPAddress '10.20.0.10').InterfaceAlias
Set-DnsClientServerAddress -InterfaceAlias $LabAdapter -ServerAddresses '10.20.0.10'
Set-Location 'C:\Lab\kubernetes-Hybrid-monitoring'
.\automation\windows\Initialize-LabDirectory.ps1 -CreateKdsRootKey
```

The configuration creates the lab OUs and access groups. The KDS key takes ten hours to become usable. Create the read-only Keycloak account with the same script's `-CreateKeycloakBindAccount` option when the credential store and rotation plan are ready. Keep the invoice gMSA disconnected from workloads until the Windows worker is domain joined and Phase 08 validates its credential specification. [KDS root key](https://learn.microsoft.com/en-us/powershell/module/kds/add-kdsrootkey) · [Windows container gMSA setup](https://learn.microsoft.com/en-us/virtualization/windowscontainers/manage-containers/manage-serviceaccounts)

## Set domain time

On **DC01** as **ADLAB\Administrator** in an elevated Windows PowerShell, configure the PDC emulator to use the approved external source.

```powershell
w32tm.exe /config '/manualpeerlist:time.cloudflare.com,0x8' /syncfromflags:manual /reliable:yes /update
Restart-Service W32Time
w32tm.exe /resync
w32tm.exe /query /source
```

Expect an external source after synchronization. Check UDP 123 and DNS if the source remains the local clock or the resync reports no available time data. Domain members use the domain time hierarchy. [Windows Time commands](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/Windows-Time-Service-Tools-and-Settings)

## Install the CA and enroll LDAPS

1. On **DC01** as **ADLAB\Administrator** in elevated PowerShell, run `.\automation\windows\Initialize-LabCa.ps1` from `C:\Lab\kubernetes-Hybrid-monitoring`. The public CA certificate exports to `C:\Lab\PKI\lab-root-ca.cer`. Record its SHA-256 with `Get-FileHash -Algorithm SHA256 -LiteralPath 'C:\Lab\PKI\lab-root-ca.cer'`.
2. Open `certsrv.msc` on **DC01**. Under **Lab Root CA**, right-click **Certificate Templates → New → Certificate Template to Issue**. Select **Kerberos Authentication** if it is not already published. Review its enrollment permissions before issuance.
3. Open `certlm.msc` as **ADLAB\Administrator**. Under **Personal → Certificates**, use **All Tasks → Request New Certificate**, choose the domain policy, and enroll the **Kerberos Authentication** template. Check the installed certificate has a private key, the DNS name `dc01.ad.lab.test`, Server Authentication, and a chain to **Lab Root CA**. Restart the disposable DC from its console during the planned window if AD DS has not loaded the certificate.
4. Run the [local LDAPS check](verify.md#dc01). The public CA certificate can be transferred to the Linux lead through the approved artifact channel after comparing hashes. Leave the CA private key on DC01 and in the protected backup.

[AD CS installation](https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcscertificationauthority) · [Microsoft LDAPS certificate requirements](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/configure-ldap-signing-certificates)
