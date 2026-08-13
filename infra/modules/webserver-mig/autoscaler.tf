# Primary signal: a custom Cloud Monitoring metric the app itself must emit
# (concurrent connection count). Fallback: CPU utilization. GCP's autoscaler
# doesn't blend these — it independently computes the instance count each
# signal demands and scales to whichever is HIGHER, so listing both gives
# "scale on whichever demands more" with no extra config. See:
# https://cloud.google.com/compute/docs/autoscaler/multiple-signals
#
# llm_engine itself publishes this metric (src/utils/gcpConnectionMetrics.ts,
# wired into src/websockets/index.ts) — the primary process aggregates each
# websocket worker's connection count and reports the instance total every
# 60s. Opt-in via ENABLE_GCP_CONNECTION_METRICS (off by default) — make sure
# your deployment's app-env secret sets it to "true", or this metric block
# never reports data and the autoscaler silently falls back to
# cpu_utilization alone, same as if the instrumentation didn't exist. If
# you're using this module for a different app, it needs the equivalent: a
# GAUGE metric named custom.googleapis.com/app/concurrent_connections on
# the gce_instance monitored resource.

resource "google_compute_region_autoscaler" "web_server" {
  project = var.project_id
  name    = "llm-engine-web-autoscaler"
  region  = var.region
  target  = google_compute_region_instance_group_manager.web_server.id

  autoscaling_policy {
    min_replicas    = var.min_replicas
    max_replicas    = var.max_replicas
    cooldown_period = 60

    cpu_utilization {
      target = var.cpu_utilization_target
    }

    metric {
      name   = "custom.googleapis.com/app/concurrent_connections"
      type   = "GAUGE"
      target = var.concurrent_connections_target
    }
  }
}
