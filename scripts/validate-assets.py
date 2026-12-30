#!/usr/bin/env python3
"""Dependency-free checks for packaged static asset references and formats."""
from html.parser import HTMLParser
import json
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
site = root / "site"


class DocumentParser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.refs = []
        self.errors = []

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "script" and attrs.get("src"):
            self.refs.append(attrs["src"])
        if tag == "link" and attrs.get("href"):
            self.refs.append(attrs["href"])

    def error(self, message):
        self.errors.append(message)


def fail(message):
    print(f"asset validation failed: {message}", file=sys.stderr)
    raise SystemExit(1)


html_path = site / "index.html"
if not html_path.is_file():
    fail("site/index.html is missing")
parser = DocumentParser()
try:
    parser.feed(html_path.read_text(encoding="utf-8"))
    parser.close()
except Exception as exc:
    fail(f"HTML parser error: {exc}")
if parser.errors:
    fail("; ".join(parser.errors))
for ref in parser.refs:
    if "://" in ref or ref.startswith(("/", "#")):
        continue
    if not (site / ref).is_file():
        fail(f"index.html references missing asset: {ref}")
if not re.search(r"<html\b[^>]*lang=", html_path.read_text(encoding="utf-8"), re.I):
    fail("index.html should declare its document language")

css = (site / "styles.css").read_text(encoding="utf-8")
if css.count("{") != css.count("}") or not css.strip():
    fail("styles.css is empty or has unbalanced braces")

for path in list(site.glob("*.json")) + [root / "monitoring" / "grafana-dashboard.json"]:
    try:
        json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        fail(f"invalid JSON in {path.relative_to(root)}: {exc}")

print("Static HTML references, CSS structure, and JSON files are valid.")
