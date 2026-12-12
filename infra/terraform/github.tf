# GitHub Actions logs in to Google Cloud without stored keys (Workload Identity
# Federation): GitHub gives each run a signed token, Google checks it and hands
# out a short-lived token for the github-deployer service account.

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"

  depends_on = [google_project_service.this]
}

resource "google_iam_workload_identity_pool_provider" "github_actions" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-actions"
  display_name                       = "GitHub Actions"

  attribute_mapping = {
    "google.subject"                = "assertion.sub"
    "attribute.repository"          = "assertion.repository"
    "attribute.repository_owner_id" = "assertion.repository_owner_id"
  }

  # Only tokens from repositories of our organization are accepted. The numeric
  # ID stays the same even if the organization is renamed.
  attribute_condition = "assertion.repository_owner_id == '${var.github_org_id}'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# The identity our workflows deploy as.
resource "google_service_account" "github_deployer" {
  account_id   = "github-deployer"
  display_name = "GitHub Actions deployer"

  depends_on = [google_project_service.this]
}

# Any workflow in a Sanki-funky repository may act as github-deployer.
resource "google_service_account_iam_member" "github_deployer_wif" {
  service_account_id = google_service_account.github_deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository_owner_id/${var.github_org_id}"
}

# Push images to (and read them from) the sank repository.
resource "google_artifact_registry_repository_iam_member" "github_deployer_push" {
  location   = google_artifact_registry_repository.sank.location
  repository = google_artifact_registry_repository.sank.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.github_deployer.member
}

# Get cluster credentials and deploy with Helm (everything except RBAC).
resource "google_project_iam_member" "github_deployer_gke" {
  project = var.project_id
  role    = "roles/container.developer"
  member  = google_service_account.github_deployer.member
}
