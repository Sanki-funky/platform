# The Google Cloud APIs the rest of this configuration uses.
resource "google_project_service" "this" {
  for_each = toset([
    "cloudresourcemanager.googleapis.com", # project IAM
    "compute.googleapis.com",              # VMs and network under GKE
    "container.googleapis.com",            # GKE
    "artifactregistry.googleapis.com",     # image registry
    "iam.googleapis.com",                  # service accounts, Workload Identity Federation
    "iamcredentials.googleapis.com",       # short-lived tokens for GitHub Actions
    "sts.googleapis.com",                  # exchanging GitHub's token for a Google one
  ])

  service = each.value

  # Turning an API off could break resources Terraform doesn't manage.
  disable_on_destroy = false
}
