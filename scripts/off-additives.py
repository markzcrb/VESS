#!/usr/bin/env python3
"""Builds VESS/Resources/off-additives.json from Open Food Facts' additives
taxonomy (© Open Food Facts contributors, Open Database License).

Download: https://static.openfoodfacts.org/data/taxonomies/additives.json
Usage:    scripts/off-additives.py [taxonomy.json]
          Without a file it downloads the taxonomy itself.

Per E-number additive (the tags OFF puts in a product's `additives_tags`,
"en:e330"): the E-number, the English name, the functions (OFF's
`additives_classes`) and EFSA's overexposure risk ("high", "moderate" or
"no") only where the taxonomy has it. Nothing else, nothing inferred.
"""
import email.utils
import json
import pathlib
import re
import sys
import urllib.request

URL = "https://static.openfoodfacts.org/data/taxonomies/additives.json"
OUT = pathlib.Path(__file__).resolve().parent.parent / "VESS/Resources/off-additives.json"
TAG = re.compile(r"^en:e\d+[a-z]*$")
RISKS = {"en:high": "high", "en:moderate": "moderate", "en:no": "no"}


def load(argv):
    """The taxonomy and its version (the server's Last-Modified date)."""
    if len(argv) > 1:
        path = pathlib.Path(argv[1])
        return json.loads(path.read_text(encoding="utf-8")), f"file {path.name}"
    request = urllib.request.Request(URL, headers={"User-Agent": "UMEVA build script (scripts/off-additives.py)"})
    with urllib.request.urlopen(request, timeout=60) as response:
        modified = response.headers.get("Last-Modified")
        version = email.utils.parsedate_to_datetime(modified).date().isoformat() if modified else "unknown"
        return json.loads(response.read().decode("utf-8")), version


def build(taxonomy):
    additives = []
    for tag, entry in sorted(taxonomy.items(), key=lambda item: natural(item[0])):
        if not TAG.match(tag):
            continue
        full = entry.get("name", {}).get("en")
        if not full:
            continue
        # "E102 - Tartrazine" → E102, Tartrazine.
        code, _, name = full.partition(" - ")
        if not name:
            code, name = tag[3:].upper(), full
        row = {"tag": tag, "e": code.strip(), "name": name.strip()}
        classes = [c.strip()[3:] for c in entry.get("additives_classes", {}).get("en", "").split(",")
                   if c.strip().startswith("en:")]
        if classes:
            row["fn"] = classes
        risk = RISKS.get(entry.get("efsa_evaluation_overexposure_risk", {}).get("en"))
        if risk:
            row["risk"] = risk
        additives.append(row)
    return additives


def natural(tag):
    """en:e100 < en:e100i < en:e101 < en:e1100."""
    match = re.match(r"^en:e(\d+)(.*)$", tag)
    return (int(match.group(1)), match.group(2)) if match else (sys.maxsize, tag)


def main():
    taxonomy, version = load(sys.argv)
    additives = build(taxonomy)
    out = {
        "source": "Open Food Facts additives taxonomy, © Open Food Facts contributors, ODbL",
        "url": URL,
        "version": version,
        "additives": additives,
    }
    OUT.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    risks = {r: sum(1 for a in additives if a.get("risk") == r) for r in RISKS.values()}
    print(f"version {version}: {len(additives)} additives ({len(taxonomy)} taxonomy entries); "
          f"risk {risks}; {OUT.stat().st_size:,} bytes")


if __name__ == "__main__":
    main()
