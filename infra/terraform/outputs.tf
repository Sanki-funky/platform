# The values our workflows read as GitHub organization variables (vars.*).
# README.md shows how to set them in one go.
output "github_org_variables" {
  description = "GitHub organization variables for the CI/CD workflows."
  value = {
    GCP_PROJECT_ID   = var.project_id
    GCP_REGION       = var.region
    GKE_CLUSTER      = google_container_cluster.sank.name
    GKE_LOCATION     = google_container_cluster.sank.location
    GCP_WIF_PROVIDER = google_iam_workload_identity_pool_provider.github_actions.name
    GCP_DEPLOY_SA    = google_service_account.github_deployer.email
  }
}

output "image_repository" {
  description = "Prefix of every image path."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.sank.repository_id}"
}

output "get_credentials" {
  description = "Command that points kubectl at the cluster."
  value       = "gcloud container clusters get-credentials ${google_container_cluster.sank.name} --location ${google_container_cluster.sank.location} --project ${var.project_id}"
}

output "gateway_ip" {
  description = "Public IP address of the gateway. Kong's values in deploy/infrastructure/ use it."
  value       = google_compute_address.gateway.address
}
