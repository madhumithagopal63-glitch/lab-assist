Alert rules are provisioned in Prometheus from /etc/prometheus/alert-rules.yml.
Grafana's Prometheus datasource exposes these rules and their firing state;
use Grafana alert views for evaluator access. Keeping the expressions in
Prometheus avoids a second, divergent rule engine and explicitly distinguishes
missing probe data from a failed HTTP probe.
