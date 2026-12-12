# The service account the nodes run as. It only gets what nodes need:
# writing logs and metrics, and pulling our images.
resource "google_service_account" "gke_nodes" {
  account_id   = "gke-nodes"
  display_name = "GKE nodes"

  depends_on = [google_project_service.this]
}

resource "google_project_iam_member" "gke_nodes" {
  project = var.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = google_service_account.gke_nodes.member
}

resource "google_artifact_registry_repository_iam_member" "gke_nodes_pull" {
  location   = google_artifact_registry_repository.sank.location
  repository = google_artifact_registry_repository.sank.name
  role       = "roles/artifactregistry.reader"
  member     = google_service_account.gke_nodes.member
}

# One zonal Standard cluster for both environments (namespaces dev and prod).
resource "google_container_cluster" "sank" {
  name     = var.cluster_name
  location = var.zone

  # The cluster is created with a throwaway pool that is removed straight away;
  # our nodes come from google_container_node_pool.default below, so changing
  # them never touches the cluster itself.
  # The provider marks this as deprecated: from GKE 1.36.4 on, a cluster can
  # start without a pool (initial_node_count = 0, no remove_default_node_pool).
  # This form works on every version; switch once we know the version we get
  # (gcloud container get-server-config --zone europe-west1-b).
  remove_default_node_pool = true
  initial_node_count       = 1

  deletion_protection = var.cluster_deletion_protection

  release_channel {
    channel = "REGULAR"
  }

  networking_mode = "VPC_NATIVE"
  ip_allocation_policy {}

  # Lets pods act as Google service accounts later (e.g. document storage),
  # without keys.
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  depends_on = [google_project_service.this]
}

resource "google_container_node_pool" "default" {
  name       = "default"
  cluster    = google_container_cluster.sank.id
  location   = var.zone
  node_count = var.node_count

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    machine_type = var.machine_type
    spot         = var.spot_nodes
    disk_type    = "pd-balanced"
    disk_size_gb = 30 # the default is 100 GB per node, which we'd pay for

    service_account = google_service_account.gke_nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]

    workload_metadata_config {
      mode = "GKE_METADATA"
    }
  }
}
