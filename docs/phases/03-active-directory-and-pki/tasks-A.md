# Linux lead — verify the directory from the hub

1. Confirm the hub routes `10.20.0.10` through WireGuard, and that the Windows gateway permits the hub's TCP 636 and DNS traffic to DC01. Use the approved hub SSH path from [Phase 01](../01-wireguard-network/tasks-A.md).
2. Obtain the public CA certificate exported by DC01 and compare its SHA-256 with the source evidence. On the **Ubuntu hub**, as the **hub's sudo-capable operator**, put the verified public certificate in a private local staging directory. Convert it from DER to PEM using `openssl x509 -inform DER -in lab-root-ca.cer -out lab-root-ca.pem`. Keep the CA certificate explicit to this test.
3. Run the [hub DNS and LDAPS tests](verify.md#ubuntu-hub). Confirm that a wrong trust anchor or hostname would fail validation using the constraints in the verify section.
4. Record the verified issuer, fingerprint and DNS path. Review the Windows lead's local results. Keycloak configuration remains in Phase 06.
