# Monitoring notes - AutoLoc

## Architecture

Spring Boot app (IntelliJ / Maven, port 8080)
-> Actuator exposes `/actuator/health` and `/actuator/prometheus` (Micrometer Prometheus registry)
-> Prometheus container scrapes `host.docker.internal:8080/actuator/prometheus` every 5 s
-> Grafana container queries Prometheus at `http://prometheus:9090` (Docker service name) and shows the dashboard.

## Dashboard "AutoLoc - Application Monitoring"

| Panel | PromQL | Why |
|---|---|---|
| JVM memory used | `sum(jvm_memory_used_bytes)` | Detect memory leaks / heap pressure |
| CPU usage | `process_cpu_usage` | Load of the Spring Boot process |
| HTTP request rate | `sum(rate(http_server_requests_seconds_count[1m]))` | Traffic in requests per second |
| HTTP response time p95 | `histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket[5m])))` | Latency seen by 95 % of requests |
| Live threads | `jvm_threads_live_threads` | Thread usage of the JVM |

The data source and dashboard are provisioned from `monitoring/grafana/` so they are versioned in Git.

## Issue resolved

Spring Security protected `/actuator/prometheus`, so the Prometheus target was DOWN (401).
Fix: `.requestMatchers("/actuator/health", "/actuator/prometheus").permitAll()` declared before the
broader rules in `SecurityConfig`. (Acceptable only for a local lab; in production use scrape authentication.)