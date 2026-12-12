# One Docker repository for all Šank images:
# <region>-docker.pkg.dev/<project>/sank/<service repo>:<commit SHA>
resource "google_artifact_registry_repository" "sank" {
  location      = var.region
  repository_id = "sank"
  format        = "DOCKER"
  description   = "Šank service images, tagged with the commit SHA"

  # Storage costs money, so old images are deleted. Per image, the 20 newest
  # versions are always kept, which leaves enough older SHAs to roll back to.
  cleanup_policy_dry_run = false

  cleanup_policies {
    id     = "keep-20-newest"
    action = "KEEP"
    most_recent_versions {
      keep_count = 20
    }
  }

  cleanup_policies {
    id     = "delete-older-than-30-days"
    action = "DELETE"
    condition {
      older_than = "2592000s" # 30 days
    }
  }

  depends_on = [google_project_service.this]
}
