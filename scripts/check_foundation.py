#!/usr/bin/env python3
from __future__ import annotations

from pathlib import Path
import re
import os
import sys

ROOT = Path(__file__).resolve().parents[1]
REQUIRED_FILES = [
    "LICENSE",
    "IP_CLEANROOM",
    "README.md",
    "CONTRIBUTING.md",
    "DEPENDENCY_POLICY.md",
    ".github/pull_request_template.md",
    ".github/ISSUE_TEMPLATE/bug_report.md",
    ".github/ISSUE_TEMPLATE/feature_request.md",
    ".github/workflows/ci.yml",
    ".gitignore",
]
STRICT_FOUNDATION_ONLY_PATHS = ["Sources", "Tests", "cmdtab.xcodeproj", "CmdTab.xcodeproj"]
REQUIRED_README_PHRASES = [
    "not affiliated",
    "clean-room",
    "macOS 14.0",
    "MIT",
]
REQUIRED_CLEANROOM_PHRASES = [
    "Allowed inputs",
    "Prohibited inputs",
    "Required contribution attestation",
    "Review checklist",
]
BRAND_CONFUSION_PATTERN = re.compile(r"\bAltTab\b", re.IGNORECASE)


def fail(message: str) -> None:
    print(f"foundation check failed: {message}", file=sys.stderr)
    raise SystemExit(1)


def read_required(path: str) -> str:
    file_path = ROOT / path
    if not file_path.exists():
        fail(f"missing required file: {path}")
    if file_path.is_dir():
        fail(f"required file is a directory: {path}")
    return file_path.read_text(encoding="utf-8")


def main() -> None:
    for path in REQUIRED_FILES:
        read_required(path)

    if os.environ.get("CMDTAB_FOUNDATION_STRICT") == "1":
        for path in STRICT_FOUNDATION_ONLY_PATHS:
            if (ROOT / path).exists():
                fail(f"product source path exists before foundation checkpoint: {path}")

    readme = read_required("README.md")
    for phrase in REQUIRED_README_PHRASES:
        if phrase not in readme:
            fail(f"README.md missing phrase: {phrase}")

    cleanroom = read_required("IP_CLEANROOM")
    for phrase in REQUIRED_CLEANROOM_PHRASES:
        if phrase not in cleanroom:
            fail(f"IP_CLEANROOM missing section: {phrase}")

    pr_template = read_required(".github/pull_request_template.md")
    if "Clean-room attestation" not in pr_template:
        fail("PR template missing clean-room attestation")

    dependency_policy = read_required("DEPENDENCY_POLICY.md")
    if "GPL" not in dependency_policy or "Not allowed" not in dependency_policy:
        fail("dependency policy missing incompatible-license gate")

    for path in REQUIRED_FILES:
        text = read_required(path)
        if path == "README.md":
            for line_number, line in enumerate(text.splitlines(), start=1):
                if BRAND_CONFUSION_PATTERN.search(line) and "not affiliated" not in line:
                    fail(f"README.md has AltTab reference outside non-affiliation context on line {line_number}")
            continue
        if BRAND_CONFUSION_PATTERN.search(text):
            fail(f"unexpected AltTab brand reference outside allowed non-affiliation context: {path}")

    print("foundation check passed")


if __name__ == "__main__":
    main()
