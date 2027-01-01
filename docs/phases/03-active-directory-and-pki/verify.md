# Verify Phase 03

## DC01

On **DC01**, open **Windows PowerShell as ADLAB\Administrator** in `C:\Lab\kubernetes-Hybrid-monitoring`.

```powershell
Get-ADDomain -Server localhost | Select-Object DNSRoot, NetBIOSName, PDCEmulator
Get-DnsServerForwarder | Select-Object IPAddress
Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.ad.lab.test' -Type SRV -Server '10.20.0.10'
w32tm.exe /query /source
.\automation\windows\Test-LabDirectory.ps1
```

Expect `ad.lab.test`, `ADLAB`, PDC emulator `dc01.ad.lab.test`, forwarder `10.20.0.1`, and an LDAP SRV record targeting DC01. The TLS probe must report `Dns=PASS` and `LdapsTls=PASS`. It verifies hostname and trust with the operating system certificate store. It does not authenticate an LDAP bind.

## Ubuntu hub

On the **Ubuntu hub**, as the **hub's regular operator**, run from the staging directory containing the verified PEM file:

```bash
ip -4 route get 10.20.0.10
dig @10.200.0.1 dc01.ad.lab.test A +short
dig @10.200.0.1 _ldap._tcp.dc._msdcs.ad.lab.test SRV +short
openssl s_client -connect 10.20.0.10:636 -servername dc01.ad.lab.test \
  -verify_hostname dc01.ad.lab.test -verify_return_error -CAfile lab-root-ca.pem </dev/null
```

Expect egress on `wg0`, A record `10.20.0.10`, an SRV answer for DC01, and `Verify return code: 0 (ok)`. Repeat with `-verify_hostname invalid.lab.test` while leaving the actual host and CA unchanged. Expect a nonzero status and a hostname mismatch. If the hub has no AWS connection yet, mark these checks **UNVERIFIED** and retain any verified local results.
