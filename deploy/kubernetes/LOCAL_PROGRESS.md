# Local Kubernetes progress

## 2026-11-25 — Milestone 0: verification and preservation

- Fast-forwarded `feature/k8s-local-auth` from `2072f94` to `25c9c5d`, which
  includes the merged Trivy reporting workflow from `develop`.  The upstream
  change only adds `.github/workflows/image-security.yml`; it does not overlap
  the local Kubernetes work.
- Kept the existing modifications to `services/order-service/init-order-db.sh`
  and `services/product-service/init-product-db.sh` outside this work.  Both
  files are LF in the index and working tree, and `git diff --ignore-space-at-eol`
  finds no content difference.
- Host capacity at verification time: C: had 12.16 GiB free, D: had 63.39 GiB
  free, and 6.85 GiB RAM was free.  Docker Desktop was stopped, therefore the
  saved Minikube context could not reach its API server.  Runtime work is
  deferred until the Kubernetes baseline has passed static review.
- Next: finish the baseline review, correct configuration drift in the MySQL
  bootstrap Job, then start only the existing project Minikube profile and
  verify the stack without recreating the namespace or PVC.

## 2026-11-25 — Milestone 1: Kubernetes baseline

- Reviewed all base and local-overlay resources.  Deployments use matching
  `app.kubernetes.io/name` selectors and ClusterIP Services use the named HTTP
  target port.  Configuration and cross-service URLs are in local ConfigMaps;
  the four secret keys are referenced but never stored in Git.
- Added startup probes to MySQL and the four application Deployments.  This
  prevents liveness checks from restarting a process while its own readiness
  dependency is still starting.
- The Auth, Product and Order init containers wait by authenticating to their
  configured database and running `SELECT 1`, not merely by opening TCP 3306.
  The local bootstrap Job now derives Product and Order database names from
  their service ConfigMaps, validates MySQL identifiers, and remains
  idempotent.  Updating an existing Job requires deleting only that completed
  Job before apply; the documented procedure never deletes the MySQL PVC.
- `kubectl kustomize` and `git diff --check` passed.  Runtime validation used
  the existing Docker-driver/containerd Minikube profile: node `Ready`,
  `/readyz` returned `ok`, `mysql-data` remained Bound, `mysql-bootstrap`
  completed, and all five Deployments reached `1/1` available with fresh Pods.
- From the Order Pod, `auth-service`, `product-service`, and `order-service`
  each returned HTTP 200 from `/ready`.  A temporary frontend port-forward
  verified gateway responses: `/`, `/api/products`, and `/api/health` returned
  200; `/api/internal/sellers/eligibility` returned 404.
- Next: commit this reviewed baseline, then assess whether a local Ingress adds
  value beyond the frontend Nginx gateway without exposing backend services.

## 2026-11-25 — Milestone 2: local access

- Reviewed the repository deployment architecture.  It defines Ingress/ALB as
  the AWS target while the local overlay already uses a frontend ClusterIP plus
  port-forward.  The Minikube `ingress` addon is disabled.
- Chose not to install ingress-nginx: host free RAM was 1.32 GiB while Compose
  and the local cluster were running, and an extra controller would duplicate
  frontend Nginx routing without improving the local demo.
- Documented the supported local entrypoint: `kubectl port-forward` only to
  `service/frontend`.  Auth, Product, Order and MySQL remain non-public
  ClusterIP Services.  No Minikube tunnel or NodePort is required.
- Runtime evidence remains the temporary frontend forward: host requests to
  `/`, `/api/products`, and `/api/health` returned 200; the frontend Nginx
  returned 404 for `/api/internal/sellers/eligibility`.
- Next: bootstrap a resource-bounded Argo CD installation after checking the
  remaining local capacity.  GitOps will manage application manifests only;
  the externally created Secret and MySQL PVC remain outside Git ownership.

## 2026-11-25 — Milestone 3: Argo CD Core GitOps

- Installed the official, pinned Argo CD Core `v3.6.1` into a separate
  `argocd` namespace.  Core provides the GitOps controllers and CRDs without
  an always-on API/UI/notification server.  Its four workloads are bounded to
  a combined 512 MiB of requested memory and 1 GiB of memory limits.
- Bootstrap is deliberately separate from the application source.  The Git
  tracked `AppProject` permits only the public MicroShop repository and the
  in-cluster `microshop` destination.  The `Application` tracks
  `feature/k8s-local-auth:deploy/kubernetes/overlays/local`, enables
  self-healing but not prune, and does not include the external Secret.
- Verified anonymous read access to the public branch before bootstrap.  The
  initial automated sync reached `Synced` and `Healthy` at commit `6841b6c`.
  Argo CD recreated only the idempotent bootstrap Job; `mysql-data` remained
  Bound and all application Deployments remained available.
- GitOps change proof: commit `8b3641f` changed the harmless frontend metadata
  marker from `1` to `2`.  After a requested Application refresh, Argo fetched
  that exact revision and applied only the Frontend Deployment metadata.  The
  frontend Pod UID stayed `ea09c7a3-48aa-4419-bd9d-71f4a53ff8b0`.
- GitOps rollback proof: `git revert` produced `a8a5880`; Argo synced that
  exact revision, restored the marker to `1`, and retained the same Pod UID.
  No reset, prune, PVC deletion, Secret update, or direct workload apply was
  used for either proof.
- Next: assess metrics already exposed by the services and remaining laptop
  capacity.  Do not add a heavyweight monitoring stack if it would exceed the
  local resource budget.

## 2026-11-25 — Milestones 4–7: bounded observability and operations preparation

- Added Order Service Prometheus instrumentation in the prior observability
  commit. It records only method, template route, and HTTP status; the
  repository's isolated Order test suite passed 28 tests (15 optional MySQL
  tests skipped by its existing design). Nginx configuration blocks `/metrics`
  and `/api/metrics` from the public gateway.
- Added Prometheus rules for an unavailable Order scrape target and a sustained
  Order 5xx ratio, plus dashboard/configuration documentation. There is no
  Alertmanager or external notification integration in the local overlay.
- Current runtime capacity is deliberately below the safe monitoring budget:
  the host had 0.64 GiB RAM free while Minikube used 2.34 GiB of its 4 GiB
  allocation. Prometheus and Grafana need 384 MiB of requests before runtime
  overhead. Therefore the observability overlay was rendered but was not
  applied, no Grafana Secret/namespace was created, and no scrape/dashboard or
  alert result is claimed.
- Added `LOCAL_RUNBOOK.md` for safe build/open/update/rollback/diagnosis/stop
  operations, and `docs/CI_GITOPS_HANDOFF.md` for the CI/registry/GitOps
  boundary. The CI review found that Trivy uploads reports but `exit-code: 0`
  does not gate HIGH/CRITICAL findings; it also has no registry push or GitOps
  manifest update.
- Live baseline recheck: the existing Minikube node was Ready, `mysql-data`
  Bound, five application Deployments were 1/1 available, and a temporary
  frontend-only forward returned 200 for `/` and `/api/products`, 401 for
  `/api/orders` without credentials, and 404 for `/api/internal/...`.
- Next: once host RAM headroom permits, load the already built Order/frontend
  observability images, update only their local image tags through GitOps, then
  apply the observability overlay and perform the documented controlled alert
  and recovery checks.

## 2026-11-25 — Runtime continuation: Order and Prometheus

- Restarted the existing Minikube profile. Node became Ready, `/readyz` was
  `ok`, and the existing `mysql-data` PVC stayed Bound. Initially frontend
  Nginx could not resolve `product-service` while cluster DNS was starting;
  it recovered automatically. All five Deployments became available.
- Built and loaded `microshop-order-service:e655fb9`; commit `a5b43a9` changed
  only the Order image tag. Argo synced that revision and the new Order Pod
  rolled out. A request through `order-service:8000` returned HTTP 200 for
  `/health` and `/metrics`; the metrics response contained Order counters.
- Applied Prometheus and its rules separately in `observability`. The Pod was
  Ready with zero restarts, its Order target was `up`, and the Prometheus API
  showed the `/health` counter rising from 15 to 28 after ten explicit health
  requests and normal probes. This is cluster runtime evidence, not SQLite.
- Host RAM fell to about 1.05 GiB free, with `vmmemWSL` using roughly 6 GiB;
  C: had 7.39 GiB free. Grafana, controlled alert firing/recovery, fault tests,
  and checkout were deferred until the machine has enough headroom. No Grafana
  Secret was created. No alert firing or dashboard result is claimed.
- Next: verify capacity after restarting; load and roll out the frontend image
  containing the gateway metrics blocks, then deploy Grafana if feasible. Test
  both alert transitions and the remaining operational scenarios separately.

## 2026-11-30 — Resource check and Grafana bootstrap documentation

- Fetched origin on `feature/k8s-local-auth`; there were no commits in
  `origin/develop` missing from the branch. Both pre-existing init-script
  modifications remained outside the staged changes; index and worktree were
  LF and no content difference appeared with `--ignore-space-at-eol`.
- Before starting Minikube, the host had 2.86 GiB available RAM, C: had
  17.76 GiB free, and D: had 25.20 GiB free. Docker Linux engine was reachable;
  Compose project containers and Minikube were stopped. No Docker containers
  were running, but both Docker Desktop and Ubuntu WSL distributions were
  running, and `vmmemWSL` used approximately 2.73 GiB of working set.
- Did not start the existing 4 GiB Minikube profile under that memory pressure:
  the preceding run dropped to 1.05 GiB free after starting with 6.73 GiB free.
  No other WSL distribution, personal application, PVC, Secret or volume was
  stopped or deleted. The frontend rollout, alerts, Grafana and operational
  tests remain unverified in this session.
- Fixed the Grafana Secret instructions in `deploy/observability/local/README.md`:
  Windows PowerShell 5.1/.NET Framework 4.8 on this laptop lacks the static
  `RandomNumberGenerator.Fill` method. `Create().GetBytes()` generated a
  32-character value in a local check without printing it. The instructions
  now fail closed on cluster/Secret-list errors and keep an existing Secret.
  Offline mocked checks passed for a missing Secret, an existing Secret, and a
  denied Secret list; actual Grafana Secret creation was not attempted.
- Logging remains local `kubectl logs`, not a centralized logging pipeline.
  Registry, CI policy and AWS still require A/B decisions recorded in
  `docs/CI_GITOPS_HANDOFF.md`.

## 2026-12-03 — Integrate develop and check resource budget

- Fetched `origin/develop` at `9d8829e`, reviewed the Harbor/EC2 Compose
  staging and Terraform changes, then merged it into the feature branch
  without conflicts. The two previously modified database init scripts were
  retained and were not staged. Local Kubernetes and EC2 Compose staging are
  distinct environments; the Terraform K3s definitions are not evidence that
  AWS resources have been provisioned.
- `git ls-files --eol` showed five newly added staging/EC2 shell scripts were
  LF in Git but checked out with CRLF on Windows. Added explicit LF attributes
  for those five paths and normalized their worktree bytes without changing
  shell commands.
- Before starting Docker or Minikube, Windows had 4.37 GiB available RAM,
  10.38 GiB free on C: and 25.96 GiB on D:. Docker Desktop and the Docker
  service were not running; WSL distributions were stopped. Brave processes,
  VS Code processes, Windows memory compression and antivirus were among the
  largest visible consumers. No personal app was terminated. The prior full
  local run left only 1.05 GiB after starting at 6.73 GiB free, so restarting
  Docker and the 4 GiB Minikube profile at 4.37 GiB free would risk pressure.
  Runtime checks remain pending until there is more memory headroom.
- Updated the CI/GitOps handoff: CI now configures Harbor publishing after
  successful verification on develop/main pushes, while Trivy remains
  report-only. GitHub Actions reported the PR #23 merge run's four login/push
  steps successful; the PR #24 merge run passed verify but failed all four
  image jobs at Harbor login. The cause is not established from job metadata.
  Server and Harbor runtime were not accessed or verified.

## 2026-12-05 — Frontend gateway rollout

- Reused `microshop-frontend:7c038fa`, built from the unchanged frontend source
  in the previous session. Loaded it into the existing Minikube profile and
  pushed commit `588a035`; Argo synced that exact revision and frontend rollout
  completed. The running Pod reported image `microshop-frontend:7c038fa` and
  image ID `sha256:2c21b79dc1233d34df86f12eccc45172282d6c9d2dde179dd4d32614026050be`.
- From the Order Pod, HTTP requests through `frontend` Service returned `/` 200,
  `/api/products` 200, `/api/orders` 401 without a token,
  `/api/internal/sellers/eligibility` 404, `/metrics` 404 and `/api/metrics`
  404. A separate request to `order-service:8000/metrics` returned 200 and
  included an Order counter. These requests used cluster Services, not a host
  port-forward or a browser test.
- Prometheus was temporarily scaled from one replica to zero to reduce memory.
  Its desired replica count was restored to one before stopping Minikube; the
  subsequent Prometheus rollout was not verified. Its `emptyDir` metrics history
  is ephemeral. MySQL PVC remained Bound before shutdown; no Secret/PVC/volume
  was removed. RAM dropped to 0.68 GiB free near completion, so Minikube was
  stopped without further runtime tests.

## 2026-12-05 — Prometheus alert runtime verification

All times below are Asia/Ho_Chi_Minh (UTC+07). Prometheus was `1/1` Ready;
its `/api/v1/targets` reported the Order target `up`, and `/api/v1/rules`
reported both alert rules loaded with `health=ok`. After allowing more than
two minutes for the `[2m]` rate window, both rules were `inactive` at 17:25:41.

- `MicroShopOrderServiceUnavailable` uses `up{job="order-service"} == 0`
  with `for: 1m`. Commit `41fd71c` temporarily set Order replicas to zero;
  Argo synced the exact commit and Order was `0/0`. The rule was `pending`
  at 17:26:40 and `firing` at 17:27:41. Revert `5b89456` restored one replica
  through Argo; Order rollout completed and the rule was `inactive` at
  17:28:42.
- `MicroShopOrderHigh5xxRate` uses the ratio of Order 5xx request rate to all
  Order request rate over `[2m]`, greater than 0.05 for two minutes. A newly
  registered test customer made authenticated `GET /orders` requests from the
  Product Pod: HTTP 200 before the test. Commit `721df99` temporarily scaled
  Auth to zero via Argo; the same valid requests returned HTTP 503 starting
  at 17:30:44. The Prometheus expression returned approximately 0.0822; the
  rule was `pending` at 17:31:24 and `firing` at 17:33:26.
- Revert `a29385b` restored Auth via Argo. The same request returned HTTP 200
  at 17:34:08, both Auth and Order became `1/1`, and the 5xx rule became
  `inactive` at 17:35:59 as the rate window recovered. At 17:36:13 the target
  was `up`, both rules were `inactive` and `/api/v1/alerts` was empty. The test
  customer remains in the existing database; no credential or token is stored
  in this repository. No Alertmanager notification was sent.
- The MySQL PVC remained Bound and neither Secret nor PVC was changed. No
  port-forward was used. RAM was about 0.67 GiB free at the initial baseline,
  improved to about 1.79 GiB while Auth was scaled down, and was 1.69 GiB
  after Auth recovered.

## 2026-12-05 — Grafana local runtime

- Restarted the existing Minikube profile: node Ready, PVC `mysql-data` Bound,
  Auth and Order each `1/1`, Prometheus `1/1`, and Order scrape target `up`.
  Created `grafana-admin` only after confirming it did not exist; its password
  was generated outside Git and was not printed. No existing Secret changed.
- Initial Grafana 13.3.0 startup was interrupted by liveness during migrations;
  added a startup probe and a one-Pod rolling strategy. A 256 MiB memory limit
  was reached during startup, so the local limit was adjusted to 512 MiB.
  Kubernetes then evicted Grafana when its `emptyDir` exceeded first 128 MiB,
  then 512 MiB. Logs showed automatic downloads/updates of unneeded plugins.
  Disabled automatic preinstallation, retained the bounded 512 MiB `emptyDir`,
  and verified the replacement Pod Ready with zero restarts after over two
  minutes; `/var/lib/grafana` measured about 1.6 MiB at that point.
- Through a localhost-only Grafana port-forward, `/api/health` reported database
  `ok`, provisioned Prometheus datasource health was `OK`, and the provisioned
  `MicroShop Order Service` dashboard returned four panels. After 20 requests to
  `/api/orders` returned 401, the dashboard expressions queried via Grafana's
  datasource proxy returned about 0.44 requests/s for 401, p95 latency 0.00475 s,
  5xx rate 0 and scrape `up=1`. No dependency failure was induced in this test.
  The 5xx panel was adjusted to return zero only when Order is up and no 5xx
  series exists; it does not replace a down target with zero.
- A localhost-only frontend forward returned `/` and `/api/products` 200, and
  `/metrics`, `/api/metrics` and `/api/internal/sellers/eligibility` 404.
  The Grafana UI itself and a dashboard screenshot were not verified; evidence
  is from its authenticated API and the queries backing the panels. No CPU,
  RAM, Pod readiness or restart metrics are claimed without their exporters.

## 2026-12-05 — Operational recovery and checkout regression

- Product Pod recovery: deleted only `product-service-94b696499-wr6lx`
  (UID `b469f516-22d4-48ae-91c8-f9e3696b652b`). Deployment created
  `product-service-94b696499-bzdqs` (UID `26176dde-fc32-45db-8b24-c194b920eeef`),
  Ready with the same image ID `sha256:2e6c568be320465a2e4bb7ea7d76ae3ce786b8b8b0b5999b83b84a392ddd0873`;
  `/products` through Service returned 200 before and after. This was deletion
  of a Pod, not the previous scale-to-zero alert test.
- Before MySQL restart, created a gzip-checked dump of `auth_db`, `product_db`
  and `order_db`, with a completed dump marker. The local backup is
  `.backups/mysql-k8s-before-restart-20261205.sql.gz` (Git ignored, restricted
  Windows ACL); its SHA256 is
  `FAA8E5BFEB91189F756AF94EC458F208F9ADDD8EB7C3CAEAEE68EB56D72745C7`.
  This is one local copy, not an off-machine backup or a tested restore.
- Created `order_db.microshop_ops_restart_probe` with isolated record
  `119e737a-d879-4a8d-8cb8-da76f4533629` and value `restart-check-20261205`.
  MySQL Pod UID changed from `677fbf89-08e6-4d05-9f0d-abb55d919d1c` to
  `61545899-9a36-43d8-99e9-247b08e4582e`; the record persisted, PVC
  `mysql-data` remained Bound to the same volume, and Auth/Product/Order
  `/ready` each returned 200. The probe record is intentionally retained.
- GitOps Pod-template rollout: before test, frontend UID was
  `488c59b1-e393-4b5a-821b-dd459010e7f0`. Commit `9350ca0` added a harmless
  Pod-template annotation; Argo synced it and created Ready Pod UID
  `ec6254b5-3668-4bc5-9cba-15b9b8918b8a`. Revert `42cdf6d` synced and restored
  the baseline template with Ready Pod UID `aaca5e71-11be-4d2a-9255-40bfc4945946`.
  At each stage image `microshop-frontend:7c038fa` and image ID
  `sha256:2c21b79dc1233d34df86f12eccc45172282d6c9d2dde179dd4d32614026050be`
  stayed the same; `/` and `/api/products` returned 200. This is a template
  rollback, not an application image/version rollback or the old metadata-only test.
- Kubernetes checkout regression used isolated new test accounts and products,
  requests through `http://frontend/api`, and the existing MySQL PVC. Create
  returned 201, same idempotency key returned 200 and the same order ID, total
  was `250000.00` with two seller orders, mock payment returned 200/`paid`,
  order status was `pending`, and each product had quantity 2 after starting
  at 3. Test data remains in the cluster; no credentials are recorded here.
  This is Kubernetes/MySQL evidence, distinct from isolated SQLite tests.
- End-of-test: five application Deployments, Grafana and Prometheus were all
  `1/1`; Argo was `Synced`/`Healthy`; PVC remained Bound. `origin/develop` had
  advanced to `1d378de` (Terraform staging PR #25), not merged in this session.
