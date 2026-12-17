# Shared infrastructure

Upstream Helm charts that the services need, plus our routes through the gateway. Each release has a folder with its values: `values.yaml` for everywhere, plus `dev.yaml`, `prod.yaml` or `cluster.yaml` for what differs. [install.sh](install.sh) pins the chart versions and installs them.

| What | Release | Where | Why |
| --- | --- | --- | --- |
| [Kong](https://github.com/Kong/charts/tree/main/charts/ingress) (`kong/ingress` chart) | `kong` | namespace `kong`, once per cluster | The API gateway and ingress controller. The only thing with a public IP |
| [routes](routes/) (our own chart) | `routes` | `dev` and `prod` | Ingress objects that tell Kong where to send each path |
| [NATS](https://github.com/nats-io/k8s/tree/main/helm/charts/nats) with JetStream | `nats` | `dev` and `prod`, at `nats://nats:4222` | Events between the services (`sales.completed`, `stock.low`, …) |

cert-manager (HTTPS), Keycloak and monitoring will be added here the same way.

## Addresses

The gateway has one reserved public IP (Terraform: `terraform output gateway_ip`). [sslip.io](https://sslip.io) turns it into names without a domain of our own: `dev.<ip>.sslip.io` resolves to `<ip>`. Kong tells dev and prod apart by that name.

| Environment | Address |
| --- | --- |
| dev | http://dev.34.38.51.33.sslip.io |
| prod | http://34.38.51.33.sslip.io |

In each environment:

- `/` is the frontend.
- `/api/<service>/...` goes to that service without the prefix. For example, `/api/catalog/ingredients` reaches catalog's `/ingredients`.
- A route to a service that isn't deployed yet answers 503.

It's plain HTTP for now; cert-manager will add HTTPS. If the IP ever changes, update it in [kong/values.yaml](kong/values.yaml), [routes/dev.yaml](routes/dev.yaml) and [routes/prod.yaml](routes/prod.yaml).

## How it gets installed

The [infra workflow](../../.github/workflows/infra.yml) runs `install.sh` for one namespace (NATS and the routes):

- **After a merge into `main`** that changes this folder, it installs into `dev`.
- **By hand**, for `prod` or to repeat dev: **Actions → infra → Run workflow**, then pick the environment. Prod waits until the other teammate approves it.

**Kong is installed by hand**, because it's cluster-wide: it creates ClusterRoles, CRDs and a webhook. The account CI uses ("Kubernetes Engine Developer") can't do that, on purpose: otherwise a merged PR in any repo could take over the whole cluster. From Cloud Shell, as a project Owner:

```sh
cd ~/platform && git pull
deploy/infrastructure/install.sh cluster --dry-run   # only render
deploy/infrastructure/install.sh cluster
kubectl get svc -n kong kong-gateway-proxy           # EXTERNAL-IP should be the reserved address
```

Do that after a change to [kong/](kong/) is merged, and before the first install of the routes.

Install the infrastructure before the services that need it. Services that start without it keep retrying: inventory waits for NATS and still serves `GET /stock` in the meantime.

To change a setting, edit the values and open a PR. Platform's CI renders everything for dev, prod and the cluster (`install.sh <target> --dry-run`), so a broken value fails the PR. To upgrade a chart, change its version in `install.sh` and check the chart's release notes first.

## NATS

- One server per namespace, without clustering. JetStream stores the events on a 10Gi disk, so they survive a restart of the pod. A restart still means a short outage: the services reconnect by themselves.
- The services create the streams they use, so nothing here knows about streams.
- Dev also runs `nats-box`, a pod with the `nats` command line tool:

  ```sh
  kubectl exec -n dev deploy/nats-box -- nats stream ls
  kubectl exec -n dev deploy/nats-box -- nats consumer ls SALES
  ```
