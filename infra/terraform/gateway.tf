# The one public IP address: the gateway (Kong) gets it as its load balancer
# address, so dev and prod are reachable at <ip>.sslip.io names (see
# deploy/infrastructure/README.md). A reserved address stays the same when Kong
# is reinstalled. Google charges for it while it isn't attached to anything.
resource "google_compute_address" "gateway" {
  name         = "gateway"
  region       = var.region
  address_type = "EXTERNAL"
  network_tier = "PREMIUM"

  depends_on = [google_project_service.this]
}
