# LabAssist

LabAssist is a static HTML/CSS/JavaScript training app. Tickets are stored in
the visitor's browser; there is no application backend or database. The Azure
VM serves the app through loopback-only Nginx. Grafana, Prometheus, and both
exporters also bind to loopback and are reached through an SSH tunnel.

## Repository map

- `site/`: app source, browser-local ticket model, health/version metadata.
- `tests/`: baseline and v2 behavior tests.
- `infra/`: AzureRM VM/network configuration, bootstrap template, remote state
  backend declaration, and team variable example. The artifact container is
  pre-existing and is deliberately retained rather than destroyed by Terraform.
- `scripts/`: repeatable bootstrap, package deployment, smoke verification, and
  exact-artifact rollback.
- `monitoring/`: Prometheus, Blackbox Exporter, Grafana provisioning/dashboard,
  and alert rules.
- `.github/workflows/ci-cd.yml`: read-only PR CI/package checks plus a protected
  OIDC release job for main, redeploy, and rollback.
- `evidence/`: folders and instructions for collecting real, redacted evidence.
- `SETUP.md`: detailed first-time setup, troubleshooting, and safety guidance.

## Local validation

Requirements: Node.js 20+, Python 3, Bash, and the repository-pinned Terraform
CLI. These checks do not authenticate to Azure or change cloud resources.

```bash
node --test tests/tickets.test.js
python3 scripts/validate-assets.py
for file in scripts/*.sh; do bash -n "$file"; done
terraform -chdir=infra fmt -check -recursive
terraform -chdir=infra init -backend=false -input=false
terraform -chdir=infra validate
```

Run the app locally:

```bash
python3 -m http.server 8000 --bind 127.0.0.1 --directory site
```

Browse to `http://127.0.0.1:8000/`; stop only this local development server with
Ctrl+C. LocalStorage data remains in that browser until reset or cleared.

## Version 1 and 2

Version 2.0.0 preserves the v1 ticket behavior and adds a combined priority,
category, and text filter; a live visible-ticket count; and an open-High count
computed from all current tickets. Resolved High tickets remain visible when
filtering by High. Reset the demo before an acceptance run, then verify initial
totals `6/4/2`, open High `2`, create/resolve/reopen behavior, refresh
persistence, and reset behavior.

Main-branch deployment packages the checked-in `site/version.json` version,
stamps the exact run/build/commit metadata, then uses the protected workflow.
`workflow_dispatch` supports validation-only checks, deploy, exact-artifact
redeploy, and rollback. Validation-only skips packaging and Azure entirely. Use
the original Actions artifact and run ID when redeploying; do not rebuild an old
release from source.

## Protected cloud configuration

Before enabling the release job, configure the trainer-approved GitHub
deployment environment and variables. Required values include `GH_ENV_NAME`,
`TEAM_ID`, `TERRAFORM_VERSION`, `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`,
`AZURE_SUBSCRIPTION_ID`, `RG_NAME`, `LOCATION`, `VM_NAME`, `VM_SIZE`,
`ADMIN_USERNAME`, `SSH_PUBLIC_KEY`, `ALLOWED_SSH_CIDRS` (JSON array),
`VNET_ADDRESS_SPACE` (JSON array), `SUBNET_ADDRESS_PREFIX`, `UAMI_RESOURCE_ID`,
`VM_UAMI_CLIENT_ID`, `ARTIFACT_STORAGE_ACCOUNT`, and `ARTIFACT_CONTAINER`.
Remote state also requires `TFSTATE_RESOURCE_GROUP`, `TFSTATE_SA`,
`TFSTATE_CONTAINER`, and the team-specific `TFSTATE_KEY`.

The Actions identity needs trainer-approved Azure RBAC at the narrowest scopes.
The VM identity needs Blob Data Reader on the private artifact container. PR
jobs have `contents: read` only and never receive an OIDC token. The release job
uses `id-token: write` only after the protected environment approval. The first
remote-state use must follow the trainer's state-migration process; the job
refuses to apply if the expected existing resources are absent from remote
state. Never put credentials, client secrets, SAS tokens, or storage keys in
GitHub variables, files, or evidence.

## SSH tunnel

Use the trainer-issued username and current VM public IP. Keep the private key
outside the repository:

```bash
ssh -i "$HOME/.ssh/labassist_ed25519" -N \
  -L 127.0.0.1:8080:127.0.0.1:80 \
  -L 127.0.0.1:3000:127.0.0.1:3000 \
  -L 127.0.0.1:9090:127.0.0.1:9090 \
  azureuser@<VM_PUBLIC_IP>
```

Use `http://127.0.0.1:8080/` for LabAssist, `http://127.0.0.1:3000/` for
Grafana, and `http://127.0.0.1:9090/` for Prometheus. Do not add public NSG
rules for these ports. The NSG permits SSH only from the trainer-approved CIDRs.

## Release and rollback commands

These are operator commands only after trainer approval, identity/RBAC setup,
GitHub protection, and remote-state migration. They are documented here, not
run by local validation.

Deploy the current main-branch source as v2.0.0:

```bash
gh workflow run ci-cd.yml --ref main -f action=deploy
gh run list --workflow ci-cd.yml --branch main --limit 1
```

The protected release job initializes the exact trainer-provided remote backend,
checks that existing resources are present in remote state, creates a saved
plan, rejects plans containing deletes/replacements, and applies that exact plan.
Do not run local `terraform apply` against a separate local state.

To deploy v1, redeploy its exact original Actions artifact and run ID:

```bash
gh workflow run ci-cd.yml --ref main \
  -f action=redeploy \
  -f source_run_id=<ORIGINAL_V1_RUN_ID> \
  -f artifact_name=<EXACT_V1_ARTIFACT_NAME>
```

To redeploy v2, use its exact successful run and artifact in the same command
shape, substituting the v2 run ID and artifact name. Roll back to a retained
release by its version-build ID and original ZIP checksum:

```bash
gh workflow run ci-cd.yml --ref main \
  -f action=rollback \
  -f release_id=<VERSION-BUILD_ID> \
  -f expected_sha256=<64_CHARACTER_LOWERCASE_SHA256>
```

The deploy script verifies the ZIP/checksum and metadata, extracts into a new
versioned directory, and switches `current` atomically. It retains the previous
release and attempts automatic restoration if smoke verification fails. Record
failure and healthy-recovery UTC timestamps; measured recovery time is
`recovery_timestamp - failure_timestamp`, not an SLA.

## Failure exercises and evidence

Run the deliberate CI failure only on a feature branch. Add a temporary failing
test, verify PR CI fails without Azure login/deployment, remove the test, then
verify CI passes; never merge the failing commit. Run the brief Nginx outage
exercise only in a trainer-approved lab window, record the UTC start, stop and
restart Nginx (not the VM), and verify alert firing and recovery. Capture real
workflow links, outputs, and timestamps in the matching `evidence/` folder.
The temporary test must not be merged to `main`:

```bash
git switch -c test/ci-failure-demo
cat > tests/ci-failure-demo.test.js <<'EOF'
const test = require("node:test");
const assert = require("node:assert/strict");
test("intentional CI failure demonstration", () => assert.fail("expected failure"));
EOF
git add tests/ci-failure-demo.test.js
git commit -m "Demonstrate PR CI failure"
git push -u origin test/ci-failure-demo
gh pr create --base main --head test/ci-failure-demo --title "Demonstrate CI failure" --body "Temporary test to verify PR checks block release. Remove after observing failure."
```

After observing the PR check fail without Azure login/deployment, remove the
test and push a passing revision. Do not merge the failing revision:

```bash
rm tests/ci-failure-demo.test.js
git add -u tests/ci-failure-demo.test.js
git commit -m "Remove CI failure demonstration"
git push
```

Only during a trainer-approved alert exercise, record the failure time, stop
Nginx (not the VM), observe the alert, then immediately restore Nginx:

```bash
FAILURE_UTC="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FAILURE_EPOCH="$(date -u +%s)"
az vm run-command invoke -g "$RG_NAME" -n "$VM_NAME" --command-id RunShellScript \
  --scripts 'sudo systemctl stop nginx'
# Observe probe_success=0 and the alert through the SSH tunnels.
az vm run-command invoke -g "$RG_NAME" -n "$VM_NAME" --command-id RunShellScript \
  --scripts 'sudo systemctl start nginx && sudo systemctl is-active nginx && curl -fsS http://127.0.0.1/health.json'
RECOVERY_UTC="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
RECOVERY_EPOCH="$(date -u +%s)"
printf 'failure_utc=%s recovery_utc=%s observed_seconds=%s\n' \
  "$FAILURE_UTC" "$RECOVERY_UTC" "$((RECOVERY_EPOCH - FAILURE_EPOCH))"
```

For a rollback RTO capture, start timing immediately before the approved
workflow request and stop after verifying the expected release is healthy:

```bash
FAILURE_UTC="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FAILURE_EPOCH="$(date -u +%s)"
gh workflow run ci-cd.yml --ref main -f action=rollback \
  -f release_id=<VERSION-BUILD_ID> \
  -f expected_sha256=<64_CHARACTER_LOWERCASE_SHA256>
# Wait for the protected run and verify its ROLLBACK_OK and VERIFY_OK outputs.
RECOVERY_UTC="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
RECOVERY_EPOCH="$(date -u +%s)"
printf 'failure_utc=%s recovery_utc=%s observed_seconds=%s\n' \
  "$FAILURE_UTC" "$RECOVERY_UTC" "$((RECOVERY_EPOCH - FAILURE_EPOCH))"
```

Capture real workflow links, outputs, and timestamps in the matching
`evidence/` folder. Never fabricate screenshots, recovery times, deployment
results, or annotations.

## Post-screenshot cleanup

Keep the VM, Nginx, Prometheus, exporters, Grafana, storage, and state resources
running and intact for screenshots and evaluation. Do not run destroy, delete,
stop, deallocate, or state/container removal commands from this repository.
Cleanup is a separate, manually requested action after screenshots and trainer
approval; it is intentionally not automated here.
