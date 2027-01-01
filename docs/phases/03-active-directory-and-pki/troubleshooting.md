# Troubleshoot Phase 03

| Symptom | Check |
|---|---|
| Forest promotion prerequisite check fails | Confirm the VM is named DC01, has the planned static IP, is outside other domains, and can resolve non-AD names through the gateway. Read the first prerequisite error before retrying. |
| DC resolves internet names but AD SRV queries fail | Confirm the DC NIC uses local AD DNS after promotion. Check the zone and Netlogon registration on DC01. |
| Hub lookup returns a timeout while DC01 answers locally | Verify hub and Windows-side WireGuard routing, the conditional forwarding stanza, and TCP/UDP 53 rules. Test direct DNS from the hub before checking the resolver alias. |
| TCP 636 connects but TLS fails | Compare certificate name, expiry, chain, Server Authentication EKU and private key. Verify which DC certificate the server presents. |
| Time remains on the local clock | Check the source configuration and DNS and UDP 123. A healthy WireGuard tunnel does not establish clock health. |
| gMSA lacks a usable key | Confirm the KDS key is present and the full activation interval has elapsed before creating or testing a gMSA. |
