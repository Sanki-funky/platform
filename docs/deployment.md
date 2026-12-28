# Deploying Šank

The Go services and frontend run on Google Kubernetes Engine (GKE). GitHub Actions builds and tests the code, Artifact Registry stores the images, and Helm installs them. The document function is deployed separately as a Cloud Run function.

This is the deployment plan. The charts and pipelines still need to be implemented.

## Environments

We have two environments, `dev` and `prod`. Each one is a namespace in the same GKE cluster. All services of an environment share its namespace, so they reach each other by Service name, such as `http://catalog:8080`.

- `dev` is deployed automatically after every merge into `main`.
- `prod` is deployed by a manual workflow run, after the other person approves it.

To try a chart before it reaches dev, install it on a local kind cluster with the chart's default values.

## What happens on a PR?

Run formatting and static checks, then tests and compilation. Check that the Docker image builds, without pushing it. Lint the Helm chart and render its templates with the dev and prod values, so a mistake in one environment's values shows up before the merge.

A PR doesn't deploy anything.

A separate workflow, `.github/workflows/pr-review.yml`, reviews PRs with Claude, using the rules in [review/](review/README.md). It approves a PR if it finds no blocker. It skips drafts, forks and Dependabot PRs, so a person reviews those.

## What happens after a merge?

Each repo is deployed by one workflow, `.github/workflows/ci-cd.yml`. It runs on every push to `main`. Since changes reach `main` only through reviewed PRs, that means every merge.

The workflow builds an image tagged with the commit SHA, pushes it to Artifact Registry and deploys the service to dev. It waits for the rollout and runs a smoke test (`helm test`), so a successful build doesn't get mistaken for a successful deployment.

## Releasing to prod

A manual run of the same workflow deploys to prod. Each repo has a GitHub environment called `prod` with the other person as a required reviewer, so the run waits for their approval.

Prod never builds an image. It deploys one that already ran on dev, by default the SHA of the commit the run starts from. Avoid a floating `latest` tag. To roll back, run the workflow again with an older SHA, or use `helm rollback`. Helm's release history records which image and chart version each deploy used.

Each repo deploys only itself. Release only the services that changed.

## Where do the Helm files go?

The service repo owns its chart in `helm/` at the repo root. The chart contains the Deployment, Service and health probes, resource requests/limits, and references to configuration and secrets. Its `values.yaml` holds defaults that work on a local kind cluster.

Platform holds the environment values: `deploy/environments/dev/<service>.yaml` and `deploy/environments/prod/<service>.yaml`. They set what differs per environment, such as replica counts, resources and log levels. The deploy job checks out platform and passes the matching file to Helm, and the workflow sets the image tag. Platform is public, so the job needs no extra access to read it. A change to an environment's values goes through a platform PR and takes effect the next time that service deploys.

## Configuration and access

GitHub Actions logs in to Google Cloud with Workload Identity Federation (OIDC). No keys are stored: GitHub gets a short-lived token for each run. The trust is limited to repositories of the `Sanki-funky` organization, and the deployment service account can only push images and deploy to the cluster.

The IDs the workflows need (project, region, cluster, identity provider, service account) aren't secret. They're stored as GitHub organization variables. Our repositories are public, which matters on GitHub's free plan: organization variables and required reviewers on environments only work for public repositories.

Keep secrets and local `.env` files out of Git. Commit an `.env.example` with placeholders. Terraform state lives in a Cloud Storage bucket; local state files stay out of Git.

Run migrations as a deliberate deployment step. Use backward-compatible changes so old and new instances can overlap during a rollout. Serialize deployments for the same service and environment.

Document each configuration setting and whether changing it requires a restart. Include a runtime-changeable setting for the course configuration requirement.

## The cloud project

We use one Google Cloud project on the free trial ($300 for 90 days). Set a budget alert on the first day.

Terraform in `infra/terraform/` creates:

- the GKE cluster. It is a Standard, zonal cluster, because the management fee is waived for one zonal cluster per billing account.
- the Artifact Registry repository.
- the Workload Identity Federation setup.

To save credits, run PostgreSQL in the cluster at first and scale the cluster down when nobody is using it. Cloud SQL can replace it in prod later; that's a change to the prod values.

The trial may end before the final submission. If it does, link the project to the other member's billing account.

## Shared tools

Platform configures the shared tools in `deploy/infrastructure/` (see its README). It already has **Kong** (the gateway, at `http://dev.<ip>.sslip.io` and `http://<ip>.sslip.io`) and **NATS** with JetStream. TLS, Keycloak and the monitoring stack will follow. Kong is both the ingress controller and the API gateway, and it's the only thing with a public IP. The services, frontend included, stay internal to the cluster. Add structured application logs early; central collection and dashboards can follow once the first deployment works.

- [Helm chart format](https://helm.sh/docs/topics/charts/)
- [Authenticating GitHub Actions to Google Cloud](https://github.com/google-github-actions/auth)
- [Workload Identity Federation](https://cloud.google.com/iam/docs/workload-identity-federation)
