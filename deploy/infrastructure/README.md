# Shared infrastructure

Upstream Helm charts that the services need, installed once per namespace (`dev` and `prod`) or once per cluster. Each chart has a folder with its values: `values.yaml` for every environment, plus `dev.yaml` or `prod.yaml` for what differs. [install.sh](install.sh) pins the chart versions and installs them.

| What | Release | Address in the namespace | Why |
| --- | --- | --- | --- |
| [NATS](https://github.com/nats-io/k8s/tree/main/helm/charts/nats) with JetStream | `nats` | `nats://nats:4222` | Events between the services (`sales.completed`, `stock.low`, …) |

Kong, cert-manager, Keycloak and monitoring will be added here the same way.

## How it gets installed

The [infra workflow](../../.github/workflows/infra.yml) runs `install.sh`:

- **After a merge into `main`** that changes this folder, it installs into `dev`.
- **By hand**, for `prod` or to repeat dev: **Actions → infra → Run workflow**, then pick the environment. Prod waits until the other teammate approves it.

Install the infrastructure before the services that need it. Services that start without it keep retrying: inventory waits for NATS and still serves `GET /stock` in the meantime.

To change a setting, edit the values and open a PR. Platform's CI renders every chart with the dev and prod values (`install.sh <env> --dry-run`), so a broken value fails the PR. To upgrade a chart, change its version in `install.sh` and check the chart's release notes first.

The same script works by hand from Cloud Shell, once `kubectl` points at the cluster:

```sh
deploy/infrastructure/install.sh dev --dry-run   # only render
deploy/infrastructure/install.sh dev
```

## NATS

- One server per namespace, without clustering. JetStream stores the events on a 10Gi disk, so they survive a restart of the pod. A restart still means a short outage: the services reconnect by themselves.
- The services create the streams they use, so nothing here knows about streams.
- Dev also runs `nats-box`, a pod with the `nats` command line tool:

  ```sh
  kubectl exec -n dev deploy/nats-box -- nats stream ls
  kubectl exec -n dev deploy/nats-box -- nats consumer ls SALES
  ```
