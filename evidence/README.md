# LabAssist evidence tracker

This is a checklist, not evidence. No screenshots, run IDs, timestamps, alert
events, or measured recovery time are stored here yet. Add files only after the
event actually occurs. Redact secrets, account identifiers when required,
personal data, and unrelated browser content. Never store private keys, tokens,
raw Terraform state, or binary plan files.

## Evidence folders

- `local/`: test output, local browser acceptance, and static asset checks.
- `terraform/`: sanitized plan/apply summaries and remote-state/locking proof.
- `github/`: PR checks, protected environment approvals, and artifact metadata.
- `monitoring/`: Grafana, Prometheus, alert state, and Azure Monitor evidence.
- `releases/`: deployment, rollback, redeployment, and measured RTO records.

## Rubric checklist

- [ ] Local checks pass: Node tests, static assets, shell syntax, Terraform fmt/init/validate.
- [ ] v2 browser acceptance: initial counts 6/4/2, open High 2, combined filters, create/resolve/reopen/refresh/reset.
- [ ] Remote backend uses the trainer's exact team key and Azure Blob lease locking.
- [ ] Sanitized Terraform plan/apply and unchanged follow-up plan.
- [ ] PR CI is read-only; PR jobs do not request OIDC or access Azure.
- [ ] Versioned package has root `index.html`, stamped version/build/commit/run URL, and verified SHA-256.
- [ ] Protected OIDC deployment uses the approved subject/environment and no client secret.
- [ ] Private artifact upload and VM managed-identity download are verified.
- [ ] VM reports `DEPLOY_OK`; independent health/version/build/commit smoke checks pass.
- [ ] Grafana dashboard and Prometheus targets/queries are verified.
- [ ] Application-down and missing-sample alerts are shown pending/firing/resolved as applicable.
- [ ] Azure Monitor VM metrics and Activity Log events are correlated with actual UTC timestamps.
- [ ] Feature-branch failure blocks release, then corrected CI passes.
- [ ] Trainer-approved Nginx outage is restored promptly; real alert and recovery timestamps are recorded.
- [ ] Rollback and exact-artifact redeployment are verified; observed RTO is calculated from real times.

The Actions run is authoritative for workflow status and duration. Grafana does
not automatically show GitHub Actions state. Annotations must use actual UTC
timestamps and run/build IDs; do not fabricate events or results.
