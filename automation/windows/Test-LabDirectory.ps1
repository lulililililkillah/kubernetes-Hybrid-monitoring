#Requires -Version 5.1

[CmdletBinding()]
param(
    [string]$Server = 'dc01.ad.lab.test',
    [ipaddress]$DnsServer = '10.20.0.10'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$address = Resolve-DnsName -Name $Server -Type A -Server $DnsServer -DnsOnly
if ($address.IPAddress -notcontains '10.20.0.10') {
    throw 'The DC01 A record did not return the planned address.'
}
$srv = Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.ad.lab.test' -Type SRV -Server $DnsServer -DnsOnly
$expected = $srv | Where-Object { $_.Type -eq 'SRV' -and $_.NameTarget.TrimEnd('.') -ieq $Server }
if (-not $expected) {
    throw 'The domain controller LDAP SRV record is missing.'
}

$client = [System.Net.Sockets.TcpClient]::new()
try {
    $connection = $client.ConnectAsync($Server, 636)
    if (-not $connection.Wait(5000)) {
        throw 'TCP 636 did not respond within five seconds.'
    }
    $client.ReceiveTimeout = 5000
    $client.SendTimeout = 5000
    $ssl = [System.Net.Security.SslStream]::new($client.GetStream(), $false)
    try {
        $ssl.AuthenticateAsClient($Server)
        $certificate = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($ssl.RemoteCertificate)
        [pscustomobject]@{
            Dns         = 'PASS'
            LdapsTls    = 'PASS'
            Protocol    = $ssl.SslProtocol
            Subject     = $certificate.Subject
            Issuer      = $certificate.Issuer
            Certificate = $certificate.Thumbprint
            Expires     = $certificate.NotAfter
        }
    } finally {
        $ssl.Dispose()
    }
} finally {
    $client.Dispose()
}
