# Kubernetes, CI/CD and infrastructure

`catalog-service` is the reference for the Dockerfile, chart and workflow. When another service differs from it, ask
why. [deployment.md](../deployment.md) has the overall plan.

## Images

**K8S-1 · blocker · Build once.** The image tagged with the commit SHA that ran in dev is the one that goes to prod. No
rebuild per environment, no `latest`. [04 s35, 03 s48]

**K8S-2 · should-fix · Small and without root:** multi-stage build, distroless or similar, non-root user, `.dockerignore`.
Nothing secret in any layer, including build arguments. [03 s56]

## Pods

**K8S-3 · should-fix · Locked down:** `runAsNonRoot`, `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`,
all capabilities dropped, seccomp `RuntimeDefault`, `automountServiceAccountToken: false`. A pod that does need the
Kubernetes API gets its own account with only those rights. [03 s58]

**K8S-4 · should-fix · Requests always, and a memory limit always.** Without requests, a CPU-based autoscaler doesn't work
and the pod is evicted first. A CPU limit only slows the pod down, so leaving it out is fine. [03 s25, 07 s13]

**K8S-5 · should-fix · Probes on the right endpoints** ([RES-14, RES-15](resilience.md)). Something that starts slowly gets a
`startupProbe` instead of a generous liveness delay. [09 s64]

**K8S-6 · should-fix · What must stay up in prod has at least 2 replicas and a PodDisruptionBudget,** and updates without losing
capacity (`maxUnavailable: 0`). [03 s59, 07 s67] A budget with `minAvailable: 1` on a single replica blocks node
upgrades.

**K8S-7 · blocker · Pods can disappear at any time.** No state in memory or on the pod's disk that the next request needs. [03 s56]

**K8S-8 · should-fix · The network is closed by default.** NetworkPolicies deny everything and then allow what's needed. A database
accepts only its own service. [03 s58] Only the gateway has a public address, and `/metrics` isn't reachable
through it.

## Scaling

**K8S-9 · should-fix · Scale on the right signal.** REST services on CPU or requests, consumers on how far behind they are (KEDA
with JetStream): a consumer that falls behind while waiting for the database shows low CPU. [07 s18, s29]

**K8S-10 · should-fix · An autoscaler has a tested maximum.** More pods open more database connections
([RES-12](resilience.md)). With an autoscaler, `replicas` isn't set in the Deployment. Show the load test in the PR.
[07 s67]

## Helm

**K8S-11 · should-fix · `values.yaml` is the chart's public interface:** every value commented, defaults safe for a local
cluster. Differences between dev and prod live in `platform/deploy/environments/` and nowhere else. [03 s43, s54]

**K8S-12 · blocker · Selector labels never change** and don't contain a version; Kubernetes refuses to update them.

**K8S-13 · should-fix · Dependencies are pinned** and `Chart.lock` is in Git. `values.schema.json` catches typing errors
early. [03 s54]

**K8S-14 · blocker · Changes don't lose data.** Check what a change to a volume, name, selector or `postgresql.*` value does on
upgrade. `helm uninstall` deletes our databases' volumes.

## Pipelines

**CI-1 · should-fix · Least privilege.** `permissions: contents: read` for the workflow, more only for the job that needs it. A PR
run can't deploy or push images. [04 s14, s20]

**CI-2 · blocker · No long-lived cloud keys.** Google Cloud through OIDC (Workload Identity Federation), limited to our repos
and to the branch or environment that deploys. [04 s16, s20]

**CI-3 · blocker · Code from a PR never runs with secrets.** `pull_request_target` plus a checkout of the PR's code
gives anyone our rights, and our repos are public. [04 s20] The same goes for
`${{ github.event.pull_request.title }}` inside `run:`; pass it through `env:`.

**CI-4 · should-fix · Third-party actions pinned to a commit SHA,** with the version in a comment, updated by Dependabot. A tag can
be moved to malicious code; it happened in March 2025. [04 s19, s20]

**CI-5 · should-fix · A deployment proves that it works:** `helm upgrade --install --wait`, then `helm test`. A failure turns the run
red. Prod needs an approval. [04 s17]

**CI-6 · note · Quick feedback.** Aim for less than 10 minutes on a PR. Good additions: `buf breaking`, an OpenAPI breaking-change
check, `kubeconform`, an image scan. [03 s50]

**CI-7 · note · Copies drift apart.** When the same step is changed in several repos, suggest a reusable workflow in
`platform`. [04 s18]

## Rollouts

**CI-8 · blocker · Old and new version run side by side for a while.** Check the database ([DATA-12](data.md)), events
([EVT-4](events.md)) and APIs ([API-2](api.md)). When services depend on each other's change, the PR says which goes first.

**CI-9 · should-fix · There's a way back.** Rolling back the image must work with the new schema. For risky changes, the PR says how
to undo them.

## Terraform

**TF-1 · blocker · State is remote, locked and never in Git;** it contains secrets. [04 s26]

**TF-2 · blocker · Read the plan, not only the code.** The PR shows it. Look for `destroy` and `must be replaced` on the cluster,
disks, addresses and databases. [04 s26]

**TF-3 · should-fix · Pinned versions, variables with descriptions, and nothing created by hand.** [04 s22, s27]

**TF-4 · should-fix · Narrow IAM.** Roles on a single resource, no `owner` or `editor`. Watch what a new resource costs per month.

## Functions (`document-fn`)

**FN-1 · blocker · Safe to run twice.** Triggers and retries repeat. The same order writes the same file name, so the result
is one PDF.

**FN-2 · should-fix · Work that comes in bursts and can wait** belongs in a function; a call the user waits for doesn't. [11 s63] Keep the
package small and create clients outside the handler, because of cold starts. [11 s57]

**FN-3 · should-fix · Not open to the world.** Only purchasing's identity may call it, and the bucket isn't public; downloads use links
that expire. Set memory, timeout and maximum instances, and note the measurements behind them.
