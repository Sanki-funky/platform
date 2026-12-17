# Google Cloud infrastructure

Terraform for everything our deployments need in Google Cloud. It creates:

- the APIs the project uses
- **Artifact Registry** `sank`: one Docker repository for all service images, tagged with the commit SHA. Old images are cleaned up, but the 20 newest per image are always kept for rollbacks.
- **GKE**: one zonal Standard cluster `sank` for both environments (namespaces `dev` and `prod`), with one node pool. The nodes run as their own service account, which can write logs and metrics and pull our images.
- **A reserved public IP address** `gateway` for Kong, the one public entry point (`terraform output gateway_ip`).
- **Workload Identity Federation**: GitHub Actions in a `Sanki-funky` repository can act as the `github-deployer` service account without stored keys. That account can push images and deploy to the cluster.

Kubernetes objects (the services, NATS, Kong, …) aren't managed here. Helm installs them.

## What it costs

The settings are in [variables.tf](variables.tf). These are rough monthly numbers for `europe-west1`; check the [pricing calculator](https://cloud.google.com/products/calculator) for current prices.

| What | Default | Roughly per month |
| --- | --- | --- |
| GKE cluster management | 1 zonal cluster | Covered by GKE's free tier (one zonal cluster per billing account) |
| Nodes | 2 × `e2-standard-2`, Spot | ~$15–25 (on-demand would be ~$100) |
| Node disks | 2 × 30 GB `pd-balanced` | ~$6 |
| Artifact Registry | a few GB of images | < $1 |

A load balancer for the gateway adds roughly $20 once Kong is installed.

Spot nodes are cheap because Google can take them back at any time. The pods then move to the other node, or wait until a new one starts. Before a demo, switch to normal nodes with `spot_nodes = false`.

While nobody uses the cluster, scale it to zero nodes:

```sh
terraform apply -var node_count=0
```

The cluster and its configuration stay. The next `terraform apply` without `-var` brings the nodes back.

## First-time setup

You need the **Owner** role on the project, a linked billing account (free trial), Terraform (`sudo pacman -S --needed terraform`) and gcloud. Sign in twice: once for gcloud and once for Terraform.

```sh
gcloud auth login
gcloud auth application-default login
gcloud auth application-default set-quota-project sank-517919
```

If signing in doesn't work on your laptop, use **Cloud Shell** instead: the `>_` button at the top of the Google Cloud console. It's already signed in, so skip the commands above. Install Terraform into your home folder, which Cloud Shell keeps between sessions, and run everything below from a clone of this repo:

```sh
V=$(curl -fsSL https://checkpoint-api.hashicorp.com/v1/check/terraform | jq -r .current_version)
mkdir -p ~/bin && curl -fsSLo /tmp/tf.zip https://releases.hashicorp.com/terraform/${V}/terraform_${V}_linux_amd64.zip
unzip -o /tmp/tf.zip terraform -d ~/bin && export PATH=~/bin:$PATH
git clone https://github.com/Sanki-funky/platform.git ~/platform && cd ~/platform/infra/terraform
```

Terraform keeps its state in a Cloud Storage bucket, so we both work from the same state. Create the bucket once (Terraform can't create the bucket that holds its own state):

```sh
gcloud services enable serviceusage.googleapis.com cloudresourcemanager.googleapis.com storage.googleapis.com --project sank-517919
gcloud storage buckets create gs://sank-517919-tfstate --project sank-517919 --location europe-west1 --uniform-bucket-level-access --public-access-prevention
gcloud storage buckets update gs://sank-517919-tfstate --versioning
```

Versioning keeps older copies of the state, in case one gets damaged.

## Apply

From this folder:

```sh
terraform init -backend-config="bucket=sank-517919-tfstate"
terraform plan
terraform apply
```

`init` is needed once per checkout. `plan` shows what would change, and `apply` shows it again and asks before changing anything. The first apply takes about 10 minutes, mostly for the cluster.

Changes go through a PR like everything else: open the PR with the `plan` output, and run `apply` after the merge.

## Connect GitHub Actions

The workflows read six organization variables. Set them from the Terraform output (bash/zsh; `gh` needs the `admin:org` scope, which `gh auth refresh -s admin:org` adds):

```sh
terraform output -json github_org_variables | jq -r 'to_entries[] | "\(.key) \(.value)"' |
  while read -r name value; do
    gh variable set "$name" --org Sanki-funky --visibility all --body "$value"
  done
```

These are IDs, not secrets, which is why they're variables. GitHub has no key to leak: each run gets a short-lived token.

## Use the cluster

```sh
gcloud components install gke-gcloud-auth-plugin   # once, needed by kubectl for GKE
$(terraform output -raw get_credentials)
kubectl get nodes
```

## Good to know

- **Deletion protection.** `cluster_deletion_protection` is on, so Terraform refuses to delete the cluster. To remove everything at the end of the course, apply with `-var cluster_deletion_protection=false`, then run `terraform destroy`.
- **Deleted pool IDs.** Google keeps a deleted Workload Identity pool for 30 days, and its ID (`github`) can't be reused until then. Undelete it instead of recreating it.
- **Moving to another project** (e.g. a new trial): change `project_id` in [terraform.tfvars](terraform.tfvars), create that project's state bucket, and run `init` with the new bucket name.
