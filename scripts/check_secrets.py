#!/usr/bin/env python3
"""Secret and signing-key guard for QiblaPoint.

Scans staged git blobs (--staged) or all tracked repository files (--all)
to prevent Garmin developer keys, private keys, API tokens, .env files, or
signed binaries from ever being committed.
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import PurePosixPath


FORBIDDEN_EXTENSIONS = {
    ".der",
    ".pem",
    ".key",
    ".p12",
    ".pfx",
    ".jks",
    ".keystore",
    ".pkcs8",
    ".secret",
    ".secrets",
    ".iq",
    ".prg",
}

ALLOWED_ENV_NAMES = {
    ".env.example",
    ".env.template",
    ".env.sample",
}

IMAGE_EXTENSIONS = {
    ".png",
    ".jpg",
    ".jpeg",
    ".gif",
    ".webp",
    ".ico",
}

# Build regexes cleanly so this file does not trip over literal token prefixes.
CONTENT_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    (
        "PEM private key block",
        re.compile(r"-----BEGIN (?:" + r"[A-Z0-9 ]+ )?PRIVATE KEY-----"),
    ),
    (
        "AWS access key ID",
        re.compile(r"\b(?:AK" + r"IA|AS" + r"IA)[0-9A-Z]{16}\b"),
    ),
    (
        "GitHub personal/OAuth token",
        re.compile(r"\b(?:gh" + r"p|gh" + r"o|gh" + r"u|gh" + r"s|gh" + r"r)_[A-Za-z0-9]{36}\b"),
    ),
    (
        "GitHub fine-grained PAT",
        re.compile(r"\bgithub_" + r"pat_[A-Za-z0-9_]{22,}\b"),
    ),
    (
        "Google API key",
        re.compile(r"\bAI" + r"za[0-9A-Za-z\-_]{35}\b"),
    ),
    (
        "OpenAI / Anthropic / Stripe secret key",
        re.compile(r"\bsk-(?:proj-|ant-)?[A-Za-z0-9_-]{24,}\b|\bsk_" + r"live_[0-9A-Za-z]{24,}\b"),
    ),
    (
        "Slack token",
        re.compile(r"\bxox" + r"[baprs]-[0-9A-Za-z-]{10,}\b"),
    ),
    (
        "Hardcoded secret/credential assignment",
        re.compile(
            r"""(?i)\b(?:password|passwd|api_?key|secret_?key|access_?token|private_?key|client_?secret)\s*[:=]\s*["'][^"'\s]{8,}["']"""
        ),
    ),
    (
        "Hardcoded local user home path",
        re.compile(r"(?:/home/|/Users/)(?!user/|username/|yourname/|runner/)[A-Za-z0-9._-]+/"),
    ),
]


def run_git(args: list[str], binary: bool = False) -> bytes | str:
    proc = subprocess.run(
        ["git", *args],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=True,
    )
    return proc.stdout if binary else proc.stdout.decode("utf-8", errors="replace")


def check_forbidden_path(path: str) -> str | None:
    p = PurePosixPath(path)
    name = p.name
    lower_name = name.lower()
    lower_parts = [part.lower() for part in p.parts]
    suffix = p.suffix.lower()

    if suffix in FORBIDDEN_EXTENSIONS:
        return f"Forbidden file extension '{suffix}'"

    if "developer_key" in lower_name:
        return "Forbidden Garmin developer key filename"

    if lower_name == ".env" or (
        lower_name.startswith(".env.") and lower_name not in ALLOWED_ENV_NAMES
    ):
        return "Forbidden .env file"

    if lower_name in {"id_rsa", "id_ed25519"} or lower_name.startswith(
        ("id_rsa.", "id_ed25519.")
    ):
        return "Forbidden SSH private key filename"

    if lower_name == "credentials.json" or (
        lower_name.endswith(".json")
        and ("credentials" in lower_name or lower_name.startswith("service-account"))
    ):
        return "Forbidden credentials JSON file"

    if any(part in {"secrets", ".garmin"} for part in lower_parts[:-1]):
        return "Forbidden secrets/.garmin directory"

    return None


def is_der_private_key(blob: bytes) -> bool:
    """Detect PKCS#8 or RSA DER private keys even if renamed."""
    # ASN.1 DER SEQUENCE with 2-byte length (typical for 2048/4096-bit RSA DER keys)
    if len(blob) < 128 or not blob.startswith(b"\x30\x82"):
        return False

    openssl = shutil.which("openssl")
    if not openssl:
        return False

    for cmd in (
        [openssl, "pkey", "-inform", "DER", "-noout"],
        [openssl, "rsa", "-inform", "DER", "-noout"],
    ):
        proc = subprocess.run(
            cmd,
            input=blob,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        if proc.returncode == 0:
            return True
    return False


def scan_blob(path: str, blob: bytes) -> list[str]:
    findings: list[str] = []

    path_reason = check_forbidden_path(path)
    if path_reason:
        findings.append(f"{path}: {path_reason}")

    suffix = PurePosixPath(path).suffix.lower()
    if suffix not in IMAGE_EXTENSIONS and is_der_private_key(blob):
        findings.append(f"{path}: Binary DER private key detected (possible renamed developer_key.der)")

    # Skip scanning text patterns inside this scanner script itself
    if path == "scripts/check_secrets.py":
        return findings

    # Skip binary files (NUL byte heuristic) for regex scanning
    if b"\x00" in blob[:8192]:
        return findings

    text = blob.decode("utf-8", errors="replace")
    for line_no, line in enumerate(text.splitlines(), start=1):
        for label, pattern in CONTENT_PATTERNS:
            if pattern.search(line):
                findings.append(f"{path}:{line_no}: {label}")

    return findings


def list_files(mode: str) -> list[str]:
    if mode == "staged":
        out = run_git(["diff", "--cached", "--name-only", "--diff-filter=ACMR"])
        return [line for line in str(out).splitlines() if line.strip()]
    if mode == "all":
        out = run_git(["ls-files"])
        return [line for line in str(out).splitlines() if line.strip()]
    raise ValueError(f"Unsupported mode: {mode}")


def read_blob(mode: str, path: str) -> bytes:
    if mode == "staged":
        return bytes(run_git(["show", f":{path}"], binary=True))
    with open(path, "rb") as fh:
        return fh.read()


def main() -> int:
    parser = argparse.ArgumentParser(description="Scan repository files for secrets and signing keys.")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--staged", action="store_true", help="Scan staged files in the git index")
    group.add_argument("--all", action="store_true", help="Scan all tracked files in the repository")
    args = parser.parse_args()

    mode = "staged" if args.staged else "all"
    files = list_files(mode)

    all_findings: list[str] = []
    for path in files:
        if mode == "all" and not os.path.isfile(path):
            continue
        blob = read_blob(mode, path)
        all_findings.extend(scan_blob(path, blob))

    if all_findings:
        print("SECRET SCAN FAILED! Blocked potential secret or signing key:", file=sys.stderr)
        for item in all_findings:
            print(f"  - {item}", file=sys.stderr)
        print(
            "\nRemove the secret before committing. Keep Garmin signing keys outside this repo (e.g. ~/.Garmin/developer_key.der).",
            file=sys.stderr,
        )
        return 1

    print(f"Secret scan passed ({len(files)} {'staged' if mode == 'staged' else 'tracked'} file(s) checked).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
