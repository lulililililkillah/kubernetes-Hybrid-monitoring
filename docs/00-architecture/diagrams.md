# Architecture diagrams

The [reference sketch](../diagrams/lab-overview.png) is also embedded in the lab README. The diagrams here track the proposed deployment for review.

```mermaid
flowchart LR
  git[Git remote]
  dead[External heartbeat receiver]
  s3[(Amazon S3)]
  subgraph L[Linux lab · 10.10.0.0/24]
    la[Argo CD]
    shop[Shop frontend and orders API]
    lg[WireGuard gateway · 10.200.0.2]
    lc[Site telemetry with disk buffer]
  end
  subgraph H[AWS cloud hub]
    wg[WireGuard hub · 10.200.0.1]
    id[Keycloak and PostgreSQL]
    ha[Argo CD]
    obs[Mimir, Loki, Tempo and Grafana]
    alert[Alertmanager]
  end
  subgraph W[Windows lab · 10.20.0.0/24]
    wa[Argo CD]
    wgt[WireGuard gateway · 10.200.0.3]
    win[Invoice proxy and Windows invoice service]
    ad[DC01 · AD DS, DNS and AD CS]
    smb[(SMB invoice share)]
    wc[Site telemetry with disk buffer]
  end
  lg <-->|UDP through home NAT| wg
  wgt <-->|UDP through home NAT| wg
  la -->|pull| git
  ha -->|pull| git
  wa -->|pull| git
  shop -.->|routed HTTPS| win
  win -->|Kerberos and SMB| smb
  id -.->|LDAPS through tunnel| ad
  lc -.->|private HTTPS| obs
  wc -.->|private HTTPS| obs
  obs --> s3
  obs --> alert
  alert --> dead
```

```mermaid
sequenceDiagram
  participant Client as Load generator
  participant Orders as Linux orders API
  participant Proxy as Windows lab HTTPS proxy
  participant Invoice as Windows .NET invoice service
  participant Share as SMB share
  Note over Orders,Invoice: One W3C trace ID across HTTP calls
  Client->>Orders: Submit order with idempotency key
  Orders->>Proxy: Invoice request and trace context
  Proxy->>Invoice: Forward invoice request
  Invoice->>Share: Write synthetic invoice using gMSA
  Share-->>Invoice: Write result
  Invoice-->>Orders: Return result through proxy
  Orders-->>Client: Acknowledge durable order and invoice result
```
