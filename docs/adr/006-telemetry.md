# 006 — Collection and outage buffering

## Context

The lab collects node and app signals, Linux and Windows events, audit logs, and distributed traces. Home NAT and hub restarts interrupt delivery. Buffers must work across a tunnel outage and local collector restart.

## Options

Send directly to the hub in memory, use per-site durable queues, or add a separate replicated broker. A broker adds another platform and storage footprint.

## Choice

Use Alloy for routine metrics and use an OpenTelemetry Collector Contrib agent or site collector for log and trace exporters with a `file_storage`-backed sending queue on persistent storage. Collect Kubernetes Events from the API and capture audit logs from their own file or supported export channel. Use the Contrib Windows Event Log receiver with persisted reading state for Security, System, and Sysmon channels. For critical file logs, pair the sending queue with persistent read checkpoints and sufficient source retention. Use Alloy’s Prometheus remote-write WAL on persistent storage for metrics. Export OTLP through the private hub ingress, routing logs to Loki and traces to Tempo. Scope credentials and validate upstream TLS on each path. [OpenTelemetry Collector resiliency](https://opentelemetry.io/docs/collector/resiliency/) · [Alloy Prometheus remote write](https://grafana.com/docs/alloy/latest/reference/components/prometheus/prometheus.remote_write/) · [Loki native OTLP](https://grafana.com/docs/loki/latest/send-data/otel/)

## Consequences

Size persistent queues for an initial **one hour of isolation**, using measured peak bytes/second × 3,600 × 2 as a starting disk reservation, and account for all three signals and local source retention separately. Favor delivery with possible duplicates. A disk-backed queue protects data it accepted, and does not protect observations lost before admission or after a disk or host loss. Confirm actual expiry, overflow and ordering behavior with numbered samples. Disconnect the tunnel, restart exporters, reconnect, then reconcile samples by ID and time. Configure the backends to accept delayed timestamps and set bounded retries, replay rate and failure alerts.

Use Mimir recording and alert rules for multi-window SLO burn alerts and route notifications via Alertmanager with a runbook URL on every alert. Use a [Healthchecks.io](https://healthchecks.io/pricing/) heartbeat with an external delivery path and measure one missed-heartbeat notification during a hub outage. Treat Loki WAL experiments as separate from the baseline delivery guarantee.
