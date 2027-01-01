# Phase 03 — Active Directory and PKI

## Goal and production relevance

Build a new lab forest on DC01, establish authoritative DNS and domain time, and issue a trusted LDAPS certificate. Directory identity, DNS and certificate trust have separate failure modes. Test all three before wiring Keycloak or gMSA to the domain.

## Prerequisites and time

Use the [Windows VM layout](../02-infrastructure-as-code/tasks-B.md), the [address plan](../../00-architecture/network.md), and the [Windows licensing plan](../../00-architecture/capacity.md#windows-evaluation). DC01 starts as a new Windows Server 2025 guest on the private VMware LAN. Verify the gateway's internet access and DNS first. Allow 4–6 hours active, mainly for the Windows lead, plus the 10-hour KDS key activation window before using a gMSA. The Linux lead can work on Talos during that window.

## Split and integration

- The [Windows lead](tasks-B.md) builds DC01, the forest, DNS, domain time and the lab CA.
- The [Linux lead](tasks-A.md) checks subnet reachability, verifies the public CA certificate, and validates LDAPS from the hub.
- Both leads compare the DNS answer, certificate name and certificate fingerprint. Each lead verifies the other side's result with the [acceptance checks](verify.md).

## Acceptance and deliverables

DC01 must answer the AD A and SRV queries, advertise the planned domain, use an approved time source, and serve LDAPS with a valid chain for `dc01.ad.lab.test`. Record issuer, fingerprint, expiration and sanitized test outcomes. Note any unrun cross-site checks. Commit only the automation and the sanitized evidence. Transfer the public CA certificate separately and retain the CA private material and DSRM password in protected recovery storage.

## Rollback

Take a recoverable baseline before promotion. If DC01 is still an empty disposable lab instance, review the incident and rebuild that specific guest. Once other machines join or the CA issues certificates used by services, use Microsoft's domain controller demotion or forest recovery procedure and restore the CA separately. A VM disk snapshot alone is not the recovery procedure. [Microsoft AD forest recovery](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide)

## Stretch challenges

- Diagnose the difference between a valid TLS chain, a valid DNS record, and a successful LDAP bind.
- Test what a domain client sees when it uses the gateway's resolver before and after AD conditional forwarding works.
