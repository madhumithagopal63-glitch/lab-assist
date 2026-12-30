# LabAssist setup and handover

This guide is written for a first-time Azure/Terraform user. Follow the
trainer-approved sequence and stop at every approval gate. **Do not run an
Azure-changing command until the trainer has confirmed the exact team
subscription, state key, identity permissions, allowed network ranges, and
deployment approval.** The assignment explicitly requires students to author
their own Terraform resources and complete cloud workflow; this repository
contains safe scaffolding, not an approved turnkey deployment.

## 1. Prerequisites and tool installation

### What and why

You need Git to track changes, VS Code to edit files, Python to serve the static
site locally, Node.js to run tests, Terraform to format/validate IaC, Azure CLI
for approved cloud administration, and OpenSSH to create private tunnels. No
Node dependencies or backend server are required.

### Windows PowerShell

Install current versions from the official sources or your organization's
software portal:

- Git: <https://git-scm.com/download/win>
- Visual Studio Code: <https://code.visualstudio.com/>
- Python 3: <https://www.python.org/downloads/windows/> (enable the PATH option)
- Node.js 20 LTS or newer approved version: <https://nodejs.org/>
- Terraform: <https://developer.hashicorp.com/terraform/install>
- Azure CLI: <https://learn.microsoft.com/cli/azure/install-azure-cli-windows>
- OpenSSH Client: Windows Settings → System → Optional Features → View features

Close and reopen PowerShell after installation. Check versions:

```powershell
git --version
code --version
py --version
node --version
npm --version
terraform version
az version
ssh -V
```

Expected: each command prints a version. Node must be 20 or newer. Terraform
must match the exact trainer-approved version before cloud use. `az version`
prints JSON with the Azure CLI version. `ssh -V` prints OpenSSH.

If `code` is not recognized, open VS Code from the Start menu; it is optional
for command-line operation. If `py` is not recognized, reinstall Python with
the launcher/PATH selected, then use `python --version`. If `ssh` is missing,
install the Windows OpenSSH Client optional feature. Do not download binaries
from unofficial mirrors.

### Linux/macOS alternative

Install the same tools from their official vendor instructions or the
organization's approved package manager, then run:

```bash
git --version
code --version
python3 --version
node --version
terraform version
az version
ssh -V
```

Do not install an unapproved Terraform/AzureRM version just to make a local
check pass; ask the trainer which exact version to use.

## 2. Trainer-provided information checklist

Collect values securely from the trainer. Do not guess or paste credentials
into this repository.

- [ ] Azure subscription ID
- [ ] Azure tenant ID
- [ ] Existing resource group name
- [ ] Approved region
- [ ] Approved VM SKU
- [ ] Assigned GitHub repository
- [ ] OIDC client ID
- [ ] OIDC subject and protected environment configuration
- [ ] Terraform state storage account
- [ ] Terraform state container (the exact team container)
- [ ] Exact Terraform state key
- [ ] Artifact storage account
- [ ] Artifact container
- [ ] Existing VM user-assigned managed identity resource ID
- [ ] Required permissions for GitHub OIDC identity and VM identity
- [ ] Trainer-approved SSH CIDRs and SSH user/key access arrangement
- [ ] Approved Terraform version
- [ ] Approved AzureRM provider version
- [ ] Reviewed GitHub Action commit SHAs
- [ ] Protected GitHub deployment environment/ruleset and approval steps

Expected outcome: every item that the trainer controls is written down with its
source and owner. If a value or permission is missing, pause the cloud path.
Never create an Entra app, federated credential, identity, role assignment,
custom role, storage container, or resource group to fill a gap.

## 3. Azure networking basics

- **VNet (virtual network):** private address space reserved for this team's
  virtual network in Azure.
- **Subnet:** a smaller range inside the VNet where the VM's NIC receives its
  private IP.
- **CIDR:** notation for a network range, for example `10.40.1.0/24`. The
  trainer must approve a range that does not overlap another network.
- **NSG:** network security group; a rule list deciding which traffic may enter
  or leave a network interface/subnet. Only approved source CIDRs may reach
  TCP 22. Do not add public rules for 80, 3000, 9090, 9100, or 9115.
- **NIC:** network interface card represented by an Azure resource. It connects
  the VM to a subnet and carries a private IP.
- **Public IP:** internet-routable address. If training uses one, it is for
  approved SSH access only; the NSG must restrict source IP. A public address
  does not mean every service should be exposed.
- **Private IP:** address reachable inside the VNet. Nginx and monitoring bind
  to loopback/private access and are not public web services.
- **Inbound/outbound:** inbound enters the VM; outbound leaves it. The VM needs
  outbound HTTPS for approved package sources, Azure VM agent, and Storage.
- **Port:** a numbered network endpoint. SSH is TCP 22, HTTP is TCP 80, HTTPS is
  TCP 443, Grafana is 3000, Prometheus 9090, Node Exporter 9100, and Blackbox
  Exporter 9115. Keep monitoring ports private.
- **SSH:** encrypted terminal access to the Linux VM. Use the trainer-issued
  username and key arrangement. Never put a private key in Terraform, Git, or
  GitHub Actions.
- **HTTP/HTTPS:** HTTP is web traffic; HTTPS encrypts web traffic in transit.
  The local site is plain HTTP on VM loopback, reached through encrypted SSH.
- **localhost / 127.0.0.1:** the computer or VM itself. On the VM, Nginx's
  loopback listener is not the student's laptop; a tunnel bridges them.
- **SSH tunnel:** forwards a local laptop port through the encrypted SSH
  connection to a VM-local port. It provides private access without opening
  Grafana or Prometheus to the Internet.

## 4. GitHub repository setup

1. **What:** use the exact repository the trainer assigned. **Why:** the OIDC
   trust is tied to its owner/repository/ref/environment. **Where:** GitHub in
   a browser and a terminal containing this project.
2. Create a feature branch, make a small change, and push it. Example (run from
   the project folder):

   ```powershell
   git switch -c feature/labassist-v2
   git status
   git add site tests scripts monitoring infra .github README.md SETUP.md evidence .gitignore
   git commit -m "Add LabAssist v2 and delivery scaffolding"
   git push -u origin feature/labassist-v2
   ```

   Linux/macOS use the same commands in Bash. Replace the branch/message if your
   team's workflow requires it. Expected: `git status` shows intended files,
   commit succeeds, and GitHub shows the new branch.
3. Open a PR targeting `main`; review the diff, ask for a teammate review, and
   ensure checks pass before merge. The trainer controls branch protection,
   required reviewers, environment rules, and deployment approvals. Never
   disable those protections to make a deployment easier.
4. Do not commit `*.tfvars`, `.terraform/`, state, plans, credentials, private
   keys, release ZIPs, or screenshots containing secrets. `.gitignore` is
   provided, but inspect `git status` before every commit.

**Linux/macOS:** the commands above are identical. Use `git status --short` to
review exact staged files before committing.

## 5. GitHub Actions variables and environments

### Variables

Navigate: **GitHub repository → Settings → Secrets and variables → Actions**.
Create repository **variables** only for non-secret values shared by the
repository, using trainer-supplied names and values. Examples include
`TERRAFORM_VERSION`, approved team name, resource group, location, VM name, and
artifact storage account/container. Do not invent a value. The CI workflow
requires `TERRAFORM_VERSION` to be set.

Environment variables are attached to a deployment environment and are
available only to jobs that declare that environment. Ask the trainer for the
exact environment name (for example `training-deploy`) and its required
reviewers/branch rules. Navigate **Settings → Environments → assigned
environment** to inspect, not weaken, the protection rules.

`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, and `AZURE_SUBSCRIPTION_ID` are identifiers
provided by the trainer, not client secrets. Use the names expected by
`azure/login`. Terraform's OIDC provider/backend settings use
`ARM_CLIENT_ID`, `ARM_TENANT_ID`, `ARM_SUBSCRIPTION_ID`, `ARM_USE_OIDC=true`,
and `ARM_USE_AZUREAD=true`. The trainer must confirm how to supply these values
without exposing them to PR jobs.

Never create or save `AZURE_CLIENT_SECRET`, service principal password, PAT,
SAS, storage account key, private SSH key, or personal credentials. The PR job
has `contents: read` only and never requests an OIDC token.

### Required cloud job gate

Before authoring the cloud job, get trainer confirmation of:

- the expected OIDC subject (protected branch or environment-bound subject);
- which job is permitted to request `id-token: write`;
- environment name and manual reviewers;
- least permissions required for the existing state container, artifact
  container, VM Run Command, and read-only outputs;
- exact reviewed action SHAs, Terraform/AzureRM versions, and team concurrency
  group name.

Never copy an OIDC subject from a different repository/team. The workflow now
contains a protected release job, but it must not be enabled until the trainer
configures the exact repository/environment trust, variables, permissions, and
remote-state migration.

## 6. Terraform configuration

Terraform describes infrastructure declaratively. A plan previews changes;
apply changes Azure. The existing resource group and identities are references,
not resources to create. `infra/main.tf` currently defines the VNet, subnet,
NSG, public IP, NIC, Linux VM, OS disk, existing identity attachment, bootstrap,
and storage account. The existing artifact container is retained with a
`destroy = false` removal declaration so Terraform will not delete or continue
managing it.

1. Review `infra/variables.tf` and copy
   `infra/team.auto.tfvars.example` to a team-specific `infra/<team>.tfvars`
   file that stays ignored. Replace every `REPLACE_...` using the checklist.
2. Review the existing stable resource addresses in `infra/main.tf`; do not
   rename existing resources or change immutable VM properties without a
   reviewed plan. Resources are tagged with `project=labassist`,
   `team=<TEAM_ID>`, `environment=training`, and `managed_by=terraform`. Do not
   create/manage an RG, UAMI, Entra app, role assignment, custom role, backend
   storage, or pre-existing artifact container in Terraform. The cloud-init
   `write_files` content stages the files in
   `/opt/labassist/bootstrap-config/` (Prometheus configs, Grafana dashboard,
   and `grafana-provisioning/`) and stage `verify.sh`, `deploy.sh`, and
   `rollback.sh` in `/opt/labassist/bootstrap-config/scripts/`. Stage
   `bootstrap.sh` as the cloud-init command, then run it after its required
   files are present. It installs `/usr/local/sbin/labassist-verify`,
   `labassist-deploy`, and `labassist-rollback`. Cloud-init must not wait on
   its own completion; the deployment script waits with `cloud-init status
   --wait` before installing an app release.
3. Keep port 22 restricted to trainer-approved source CIDRs. Do not create NSG
   inbound allows for HTTP, Grafana, Prometheus, or exporters. Use SSH
   tunneling. Preserve the VM and monitoring directory for v2.
4. Write only non-sensitive outputs: VM name, public IP if approved, VM resource
   ID, and existing RG name. Never output private values.
5. The checked-in Terraform/AzureRM pins and generated lock file must be reviewed
   against trainer-approved versions. Commit the generated lock file, never
   hand-write provider hashes. The workspace's current local state must be
   migrated to the approved remote backend by the trainer's procedure before
   the protected release workflow can plan or apply.

**Why stable names matter:** Terraform records resource addresses in the remote
state. Renaming or moving addresses can appear as destroy/create. If a plan
shows VM replacement, stop and request a review. Do not apply a replacement
just to ship the static app.

## 7. Remote Terraform state and OIDC

Remote state is Terraform's shared record of managed Azure resources. The
trainer-provided Azure Blob backend enables a per-team state file. Azure Blob
lease-based state locking prevents two applies from modifying the same state
simultaneously. A lock is protection, not an error to bypass. Never use
`-lock=false`, routine `force-unlock`, delete a state Blob, use storage keys/SAS,
or share a state key with another team.

Local PR checks use `terraform init -backend=false`; they cannot access real
state or Azure. Only the trainer-authorized protected cloud job may initialize
the real backend.

The authorized workflow must pass the exact trainer values at init (example
shape only; substitute actual values from trainer-protected variables):

```text
terraform init -input=false \
  -backend-config="resource_group_name=<EXISTING_BACKEND_RESOURCE_GROUP>" \
  -backend-config="storage_account_name=<TRAINER_STATE_ACCOUNT>" \
  -backend-config="container_name=<EXACT_TEAM_STATE_CONTAINER>" \
  -backend-config="key=<EXACT_TEAM_STATE_KEY>" \
  -backend-config="use_azuread_auth=true" \
  -backend-config="use_oidc=true" \
  -lock-timeout=5m
```

Run this only in the approved workflow, not from an unapproved laptop. OIDC
uses short-lived identity tokens; no client secret is needed. The backend
account/container/key must be exactly the team-specific values from the
trainer. Version v1 and v2 use the same key.

If Terraform reports a lock, identify the active job/run with the trainer. Wait
for it or follow the trainer's recovery procedure. Do not delete the lock or
force-unlock without explicit trainer direction and proof no operation is
active.

## 8. Local application verification

From the project root:

```powershell
node --test tests/tickets.test.js
python scripts/validate-assets.py
py -m http.server 8000 --bind 127.0.0.1 --directory site
```

Open a second PowerShell window:

```powershell
curl.exe -f http://localhost:8000/
curl.exe -f http://localhost:8000/health.json
curl.exe -f http://localhost:8000/version.json
```

Expected local test result: 9 tests pass (six baseline behavior cases and three
v2 cases). The uploaded starter did not contain its referenced original test
file, so the baseline tests in this project were reconstructed from the
assignment's stated behavior; they are not represented as the original tests.
HTTP requests return 200; health JSON says status `ok`, service `labassist`;
version JSON is `2.0.0` locally. Stop Python with Ctrl+C.

For Linux/macOS use:

```bash
node --test tests/tickets.test.js
python3 scripts/validate-assets.py
python3 -m http.server 8000 --bind 127.0.0.1 --directory site
```

In another terminal use `curl -f` instead of `curl.exe`. The static file server
is a local development check only; production is Nginx on the approved VM.

Reset in the browser to clear old v1 localStorage data. Expected v2:

- Reset: total 6, open 4, resolved 2, open high 2, visible 6.
- Priority High: visible L101, L103, L105 (including resolved L105).
- High + Network + search `Wi-Fi`: visible L103 only; high-open remains 2.
- Add High: count 3; resolve: 2; reopen: 3; reset returns to 2.

## 9. First cloud deployment (trainer approval required)

**Do not enable a live deployment until the trainer approves the exact plan,
OIDC subject, protected environment, permissions, and remote-state migration.**
The repository contains Terraform resources and a protected release workflow;
the cloud job is gated on GitHub variables and the configured environment.

The protected release job sequences:

1. Require successful `validate` and `package` dependencies and a protected
   `main` merge (or trainer-approved manual rollback/redeploy).
2. Declare the trainer-approved deployment environment and get its required
   approval. Give `id-token: write` only to this job; PR jobs stay
   `contents: read`.
3. Log in using the trainer-provided OIDC IDs and `azure/login`; configure
   AzureRM provider/backend OIDC; initialize the exact remote state backend.
4. Run validate and create `terraform plan -out=tfplan`. Inspect a sanitized
   action summary. Stop on destructive/unexpected changes; never publish the
   binary plan or state. Apply only the reviewed exact saved plan when
   authorized by the trainer.
5. Confirm no second-run changes before the app release where required.
6. Download the exact same-run package artifact, check its SHA-256, upload a
   unique ZIP/checksum pair to the existing private artifact container without
   overwrite, then call VM Run Command.
7. Check the VM's explicit deployment marker plus independent health/version/
   build/commit smoke checks. A successful Azure Run Command transport alone
   is not application success. Fail the job on missing marker or mismatch.
8. On failed smoke, restore the previous release, verify it, and still mark
   the attempted deployment failed. Include run ID/URL, commit, version, build,
   artifact, checksum, Terraform result, deployment result, smoke outcome, and
   real timestamp in the Actions summary.

Use one team/environment-specific concurrency group with
`cancel-in-progress: false` for all cloud-changing actions including rollback.
Never apply a PR plan, auto-destroy, or let app rollback alter Terraform state.

## 10. Azure VM verification

After an approved deployment, use the trainer-approved access method or VM
Run Command. On the VM, the evaluator/admin should verify:

```bash
sudo cloud-init status --wait
systemctl is-active walinuxagent || systemctl is-active waagent
sudo nginx -t
sudo systemctl status nginx --no-pager
curl -f http://127.0.0.1/
curl -f http://127.0.0.1/health.json
curl -f http://127.0.0.1/version.json
```

Expected: cloud-init completed, Azure agent active, Nginx active/config valid,
all HTTP calls return 200, health JSON reports `ok`, version/build/commit match
the exact package. The Nginx root is `/opt/labassist/current`, a symlink to a
versioned directory under `/opt/labassist/releases/`. Deployment extracts and
verifies a new release beside the prior one, then uses a same-filesystem atomic
symlink rename. Rollback switches to a retained release; it does not rebuild
source or modify Terraform state.

On failure, inspect `journalctl -u nginx -n 100 --no-pager`,
`journalctl -u cloud-final -n 100 --no-pager`, and
`/var/log/cloud-init-output.log`. Do not delete release directories until
trainer approval and evidence retention.

## 11. SSH tunneling

An SSH tunnel creates local listening ports on your laptop and forwards
connections through SSH to services on the VM. Nginx listens only on VM
loopback port 80. The local laptop port `8080` is chosen to avoid requiring
administrator privileges and maps to VM `127.0.0.1:80`. Grafana is VM-local
port 3000 and Prometheus is 9090; none is opened publicly.

### Windows PowerShell

Use the trainer-issued SSH user, private-key path on your machine, and VM public
IP (or approved bastion connection). Keep the key outside the repo:

```powershell
ssh -i "$HOME\.ssh\<TRAINER_PRIVATE_KEY_FILE>" -N `
  -L 8080:127.0.0.1:80 `
  -L 3000:127.0.0.1:3000 `
  -L 9090:127.0.0.1:9090 `
  <TRAINER_SSH_USER>@<VM_PUBLIC_IP>
```

Do not paste a private key into chat, GitHub, shell history, Terraform, or this
file. If the trainer's arrangement uses an SSH config/bastion, follow that exact
configuration rather than inventing a route.

While the command remains running, browse:

- `http://localhost:8080/` — app
- `http://localhost:3000/` — Grafana
- `http://localhost:9090/` — Prometheus (evaluator/admin access)

Press Ctrl+C to close. If local port 3000 is taken, use `-L 3300:127.0.0.1:3000`
and browse `http://localhost:3300/`. Do not open Grafana to the public Internet.

### Linux/macOS

Same command with `-i "$HOME/.ssh/<TRAINER_PRIVATE_KEY_FILE>"` and Bash
backslash continuations. Keep SSH restricted to the approved source IP CIDRs.

## 12. Grafana setup and access

Grafana must be private and use authenticated access. Bootstrap config binds it
to `127.0.0.1:3000` and provisions a Prometheus datasource and dashboard. Through
the tunnel, sign in with the trainer-provided initial account instructions.
Bootstrap creates a random initial Grafana password on the VM (not in
Terraform/cloud-init or logs) and stores it in the root-only file
`/root/.labassist-grafana-bootstrap-password`. With trainer approval, retrieve
it once through the SSH terminal using `sudo cat
/root/.labassist-grafana-bootstrap-password`; do not paste it in chat or capture
it in evidence. Sign in, immediately set a new password through Grafana's
account/security UI, then remove the one-time file with
`sudo rm /root/.labassist-grafana-bootstrap-password`. If the file is absent,
ask the authorized VM administrator to perform the interactive
`grafana-cli admin reset-admin-password` procedure using a secure prompt, not
command history. Create or request an evaluator Viewer account; do not share an
administrator login.

Open **Dashboards → LabAssist → LabAssist SRE Overview**. The seven panels show
application probe availability, HTTP latency (ms), CPU %, memory %, root disk
%, `probe_success`, and Prometheus scrape `up`. The dashboard annotation track
is enabled; add v1/v2/failure/recovery/rollback/redeploy annotations only with
actual timestamps and run/build IDs. Do not fabricate events.

Availability `avg_over_time(probe_success[5m]) * 100` is the observed fraction
of received samples. Missing samples are a separate alert and must not be
treated as success. A blackbox exporter being `up` means Prometheus can scrape
the exporter; `probe_success=1` means its HTTP probe succeeded. Neither alone
proves ticket persistence outside the browser or a backend is healthy; no
backend exists. Latency under 500 ms is a local lab reference, not an SLA.

## 13. Prometheus verification

Open Prometheus only through the SSH tunnel at `http://localhost:9090`.

1. Select **Status → Targets**. Expected targets include `prometheus`, `node`,
   `blackbox`, and `labassist-http`; they should be UP after bootstrap.
2. Query `probe_success{job="labassist-http"}`. Expected `1` when Nginx is
   serving health JSON and `0` during the approved outage.
3. Query `probe_duration_seconds{job="labassist-http"} * 1000` for milliseconds.
4. Query `up` to check scrape reachability separately.
5. Query `node_cpu_seconds_total`, `node_memory_MemAvailable_bytes`, and
   `node_filesystem_avail_bytes{mountpoint="/"}` for VM OS data.

The Blackbox exporter performs an HTTP GET on
`http://127.0.0.1/health.json`, requiring status 200 and a JSON status marker.
It proves HTTP reachability only. Node Exporter exposes host metrics. Exporter
health, target reachability, HTTP success, and functional correctness are
different checks.

## 14. Azure Monitor

Use Azure Portal navigation:

**Virtual Machines → [assigned VM] → Monitoring → Metrics**

Select the platform CPU metric, a time range aligned with the deployment/failure,
and an appropriate aggregation. Inspect any available platform health details.
For management-plane changes, open **Monitor → Activity Log** or the VM's
**Activity log** blade, set the same time range, and inspect relevant events.
Do not enable paid workspace/diagnostic services without approval.

Correlate the actual UTC timestamps for:

- GitHub Actions workflow/run/job (authoritative for pipeline status/duration);
- release metadata `version.json` and artifact checksum;
- Grafana app probe and host metrics;
- Prometheus probe/target status;
- Azure Monitor VM CPU/platform health;
- Azure Activity Log and VM Run Command event.

Grafana does not automatically monitor GitHub Actions run status. The dashboard
shows application/VM data only. Do not claim pipeline visibility in Grafana
unless a trainer-approved, separately authenticated integration is actually
implemented and evidenced.

## 15. Application v2 implementation

Use a feature branch/PR as the assigned workflow requires. Source release is
`2.0.0`. In the browser, click **Reset demo** first so previous v1 localStorage
does not affect the acceptance run.

Verify:

1. Default: 6 tickets visible; 4 open; 2 resolved; open-high count 2.
2. Select High: visible L101, L103, L105 (L105 stays visible despite resolved).
3. Select category Network, keep High, search `Wi-Fi`: only L103 and visible
   count 1; open-high remains 2.
4. Clear filters. Create High Computers ticket `Mouse broken`, location `Lab B`.
   It should receive L107 and open-high becomes 3. Refresh: it remains.
5. Resolve L107: count 2. Reopen: count 3. Blank title/location must be rejected.
6. Reset: values return to 6/4/2, open-high 2, filters to All/default.

Run `node --test tests/tickets.test.js`. Tests cover the six baseline behaviors and
three v2 behaviors. The source `version.json` has build `local`; packaged
workflow version metadata must contain the actual run-attempt build ID, commit
SHA, and run URL. Confirm live deployment values only after a real approved
pipeline run.

## 16. CI failure demonstration

Only use an isolated feature branch, never `main`.

1. Create a separate branch, for example
   `test/ci-failure-demo`; add one temporary failing assertion locally.
2. Run `node --test tests/tickets.test.js` and record the actual nonzero exit.
3. Push and open a PR. Verify the Actions validation job fails and there is no
   Azure login, OIDC token permission, cloud job, or deployment.
4. Fix/remove the temporary failing assertion, rerun tests, push, and verify
   PR CI passes.
5. Record PR and actual run links/status. Do not merge the intentionally failing
   commit or invent screenshots.

The exercise is not performed by this implementation.

## 17. Monitoring failure demonstration

**Only during the trainer-approved lab window, on the assigned VM.** First
record a UTC failure start timestamp and confirm normal state. Stop Nginx:

```bash
sudo systemctl stop nginx
```

Expected: `curl -f http://127.0.0.1/health.json` fails, `probe_success` becomes
0, and `LabAssistApplicationDown` transitions pending then firing after one
minute. Observe Grafana/Prometheus targets and capture real evidence.

Recover promptly:

```bash
sudo systemctl start nginx
sudo systemctl is-active nginx
curl -f http://127.0.0.1/health.json
```

Expected: service active, HTTP 200, probe returns 1, alert resolves after
successful samples. Record UTC healthy recovery time. Do not stop Prometheus,
destroy monitoring data, or expose ports publicly.

Alert meanings: **Normal** = expression not firing; **Pending** = condition is
true but `for` time has not elapsed; **Firing** = condition remained true long
enough; **Resolved** = condition cleared; **No Data** = missing/stale samples
or evaluation result unavailable. The missing-sample alert is distinct from
HTTP-down.

## 18. Rollback and redeployment

Rollback is an application artifact operation; it must not run Terraform. The
VM keeps versioned directories and exact original ZIP/checksum under
`/opt/labassist/releases/.artifacts/`. The approved workflow must select an
existing exact version/build and checksum; never rebuild old source.

1. Confirm trainer approval and select the retained release by version/build.
2. Verify its original ZIP SHA-256 against the retained checksum and recorded
   artifact identity.
3. Invoke the approved Run Command/rollback workflow; verify version, build,
   commit, health and Nginx. Preserve the former current release.
4. Redeploy the exact previously tested v2 artifact from the same GitHub
   Actions run/artifact, with no rebuild. Verify same checks and alert recovery.
5. Record failure-start and healthy-recovery UTC timestamps. Compute:
   `recovery time = healthy recovery timestamp - failure start timestamp`.

RTO (Recovery Time Objective) is a target agreed in advance; this measured
duration is one observed recovery, not an SLA or guarantee. The exercise is not
performed and no recovery time is claimed by this project.

## 19. Troubleshooting

Use read-only diagnostics first. Stop and involve the trainer before permissions,
state, firewall, identity, resource replacement, or destructive changes.

| Problem | Likely cause | Diagnostic | Safe action | Verify |
|---|---|---|---|---|
| Terraform init fails | Wrong CLI/provider version, registry/network failure, malformed config | `terraform version`; `terraform -chdir=infra init -backend=false` | Use approved version; check network and syntax; do not switch backend values | Offline init exits 0 |
| Backend authentication fails | Missing OIDC context, wrong client/tenant/subscription or Entra data role | Inspect protected job env names and sanitized Azure login output | Ask trainer to verify federated subject and existing permissions; no secrets/keys | Approved backend init succeeds |
| Terraform state locked | Concurrent apply or abandoned operation | Check Actions runs and trainer's lock procedure | Wait for active run; trainer decides stale lock handling; never delete blob or routine force-unlock | Next authorized plan acquires lease |
| Provider validation fails | Wrong AzureRM syntax/version or placeholder inputs | `terraform -chdir=infra validate` | Match exact approved provider; ask author to correct HCL; don't guess version | validate exits 0 |
| Provider registration error | Registration enabled or subscription policy | Inspect provider block and error text | Keep `resource_provider_registrations = "none"`; trainer handles registration | plan no longer requests provider registration |
| GitHub OIDC login fails | Wrong identity IDs, missing id-token permission or trust | Inspect failed login step and job permissions | Trainer confirms trust and IDs; only protected cloud job gets `id-token: write` | protected cloud job authenticates |
| OIDC subject mismatch | Wrong repo/ref/environment in trainer federated subject | Compare expected subject with run context; do not print token | Ask trainer to correct trust configuration; never create a new identity yourself | approved subject login succeeds |
| Environment approval pending | Required reviewer has not approved | Actions run → deployment job/environment | Wait for trainer reviewer; do not bypass environment protection | approval is recorded and job resumes |
| Insufficient Azure permissions | Trainer identity lacks scoped action | Azure error code and failed operation | Submit exact resource/action request to trainer; no role assignment creation | same authorized operation succeeds |
| VM creation fails | quota, SKU/region, policy, subnet conflict, missing permission | Review sanitized plan and Azure Activity Log | Stop; trainer checks quota/policy and approved SKU/network | plan/apply completes without replacement |
| VM Run Command fails | Agent offline, script exit nonzero, wrong resource target | VM agent status, run-command output, cloud-init logs | Wait for agent; correct script/target; do not treat transport success as app success | explicit `DEPLOY_OK` and smoke checks |
| VM identity cannot read Blob | Wrong UAMI or trainer permission/container | VM Run Command output; confirm attached identity resource ID | Trainer checks existing scoped data-plane permission and correct container | MI download exact ZIP/checksum succeeds |
| Blob upload fails | Wrong account/container, no OIDC CLI auth, name collision | `az account show`; inspect sanitized CLI error | Use approved Entra login and exact pre-created container; never use key/SAS | list exact uploaded blob metadata |
| Artifact checksum mismatch | Different ZIP, truncated transfer, wrong checksum pair | `sha256sum -c <artifact>.sha256` | Re-download the same run artifact; do not deploy; preserve logs | hash matches exact ZIP |
| Nginx fails to start | Invalid config, missing site path, port conflict | `sudo nginx -t`; `sudo journalctl -u nginx -n 80 --no-pager` | Fix config/path under approved release; avoid broad permission changes | `systemctl is-active nginx`; local HTTP 200 |
| Nginx returns 404 | Wrong active symlink, missing file/root path, URL mismatch | `readlink -f /opt/labassist/current`; `ls -l` assets | Restore known good retained release; verify archive root entries | `curl -f http://127.0.0.1/` |
| Nginx returns 403 | File/directory permissions or wrong ownership | `namei -l /opt/labassist/current/index.html`; Nginx error log | Make static files world-readable/traversable (not writable); don't chmod 777 | local root and asset HTTP 200 |
| health.json unavailable | Release missing file, Nginx down, probe URL mismatch | `curl -i http://127.0.0.1/health.json`; check site directory | Restore exact healthy release; validate probe target config | HTTP 200 and JSON status `ok` |
| version.json mismatch | Wrong artifact/build/commit or stale browser/server | `curl -fsS http://127.0.0.1/version.json`; inspect run artifact | Redeploy exact artifact for intended run, never edit evidence by hand | fields match run metadata |
| SSH timeout | Source IP not allowlisted, wrong IP, routing/VM stopped | `Test-NetConnection <VM_IP> -Port 22` (PowerShell); `ssh -vv` | Confirm trainer-approved source CIDR and access path; do not open SSH globally | SSH authenticates on TCP 22 |
| SSH permission denied | Wrong username/key/permissions or trainer access expired | `ssh -vv -i <key> <user>@<ip>` | Use trainer-issued account/key; protect key; request access renewal | SSH session/tunnel connects |
| Grafana inaccessible | Tunnel absent/wrong local port/service not active | `curl.exe -I http://localhost:3000` or `systemctl status grafana-server` | Recreate tunnel, check local port conflict and VM service | Grafana login page via tunnel |
| Grafana datasource fails | Prometheus down/wrong datasource URL | Grafana datasource test; `curl -f http://127.0.0.1:9090/-/ready` on VM | Check Prometheus service/config and local URL; keep it private | datasource test succeeds |
| Prometheus target DOWN | Exporter service/config/port issue | Status → Targets; `systemctl status prometheus` | Check `journalctl` and loopback listener; fix config and reload | target UP and query returns samples |
| Blackbox probe fails | Nginx down, URL/module mismatch, exporter down | `curl -f http://127.0.0.1:9115/probe?target=http://127.0.0.1/health.json&module=http_2xx` | Check exporter, URL and 200 health payload; don't disable failure checks | `probe_success` is 1 |
| Node Exporter unavailable | Service stopped or wrong target | `systemctl status prometheus-node-exporter`; check target `up` | Restart approved service; inspect exporter log | target UP and node metrics return |
| Grafana alert not firing | Rule not loaded, no samples, `for` interval not elapsed | Prometheus `/alerts`; Grafana alert view; query expression | Check rule path/validity and sample state; wait full `for` time | expected pending→firing; resolution on recovery |
| CI tests fail | Regression, wrong Node version, stale test data | Actions failed test output; `node --test tests/tickets.test.js` | Reproduce locally, fix on feature branch, push; no bypass | all tests pass in PR |
| Terraform detects VM replacement | Changed immutable field/address/name or drift | Inspect sanitized plan replacement markers (`-/+`) | Stop and request trainer/reviewer analysis; do not apply | approved plan retains same VM |
| Rollback fails | Target release absent, ZIP hash mismatch, Nginx unhealthy | Check release identity metadata and exact stored ZIP SHA | Do not rebuild old source; select valid retained artifact or ask trainer | rollback marker plus expected health/version |

For every fix, record the actual diagnosis, safe change, verifying command, and
run link. Never copy secrets or token-bearing logs into evidence.

## 20. Evidence collection

Use `evidence/README.md` to track the complete rubric. Capture actual browser,
Actions, Azure Portal, Prometheus, Grafana, and VM command output only after the
event really occurs. Include UTC timestamps, run URLs, commit, exact artifact
name/hash and expected output. Redact tenant/subscription identifiers if the
trainer requires it; never capture credentials, private keys, raw state,
binary plans, tokens, or personal ticket data. Do not claim a cloud deployment,
alert, rollback, or mark without its real evidence.

## 21. Cost management

- **VM compute:** accrues while running. Deallocate only with trainer approval
  and after evidence/demo is complete.
- **Managed OS disk:** usually continues to incur storage charges after VM
  deallocation.
- **Public IP:** may continue to incur charges depending on SKU/assignment.
- **Storage:** existing state and artifact containers may have usage/transaction
  costs; do not delete shared storage.
- **Monitoring:** local Prometheus/Grafana consumes VM CPU/disk; optional Azure
  Monitor/Log Analytics ingestion may cost extra. Do not add workspaces or
  paid services without approval.
- **Cleanup:** trainer reviews cleanup. Only after explicit authorization,
  create and inspect a destroy plan for the exact team state/resources. Never
  destroy shared RG, remote state account/container/blob, artifact container,
  identities, or team resources belonging to others. A stopped/deallocated VM
  is not the same as deleted resources.

## 22. Final submission checklist

- [ ] Assigned repository URL and team member contributions
- [ ] Six baseline tests and at least three meaningful v2 tests
- [ ] Local static site and expected v2 acceptance results
- [ ] Trainer-authored Terraform resources, exact versions and generated lock file
- [ ] Remote backend with exact team state key and lease locking
- [ ] Sanitized reviewed plan/apply and unchanged second plan evidence
- [ ] Protected CI/CD workflow authored and trainer-reviewed
- [ ] PR CI failure blocked deployment; fixed CI passed
- [ ] Versioned root-index ZIP and SHA-256 from the exact workflow run
- [ ] Approved OIDC evidence, Blob upload, VM managed-identity download
- [ ] VM Run Command deployment marker and HTTP smoke evidence
- [ ] Grafana dashboard, Prometheus targets, alert pending/firing/resolved evidence
- [ ] Azure Monitor metrics/Activity Log correlation
- [ ] v2 live release/build/commit verified without VM replacement
- [ ] Exact-artifact rollback and v2 redeployment
- [ ] Actual failure start/recovery timestamps and measured recovery duration
- [ ] Trainer-approved cost and cleanup plan

**Remaining trainer/team work:** the trainer must provide exact remote-state
account/container/key, approve state migration, set GitHub OIDC and protected
environment variables, grant scoped permissions, review the pinned action SHA,
and approve the first live plan. No cloud release or screenshot evidence is
claimed unless it is collected in the evidence folders. The supplied starter
upload did not include its referenced `tests/tickets.test.js`; this project
includes tests authored against the described contract rather than claiming the
missing original file was run.
