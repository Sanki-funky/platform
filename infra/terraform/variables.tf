variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "Region for the image registry. The cluster runs in one zone of it."
  type        = string
  default     = "europe-west1"
}

variable "zone" {
  description = "Zone of the GKE cluster. A zonal cluster: GKE waives the management fee for one per billing account."
  type        = string
  default     = "europe-west1-b"
}

variable "cluster_name" {
  description = "Name of the GKE cluster."
  type        = string
  default     = "sank"
}

variable "machine_type" {
  description = "Machine type of the cluster's nodes."
  type        = string
  default     = "e2-standard-2"
}

variable "node_count" {
  description = "Number of nodes. Set it to 0 to stop paying for nodes while nobody uses the cluster."
  type        = number
  default     = 2
}

variable "spot_nodes" {
  description = "Use Spot VMs: much cheaper, but Google can stop a node at any time and its pods move to another node. Set it to false before a demo."
  type        = bool
  default     = true
}

variable "cluster_deletion_protection" {
  description = "When true, Terraform refuses to delete the cluster. Set it to false only to tear everything down at the end of the course."
  type        = bool
  default     = true
}

variable "github_org_id" {
  description = "Numeric ID of the Sanki-funky GitHub organization (gh api orgs/Sanki-funky --jq .id). Only its repositories may deploy."
  type        = string
}
