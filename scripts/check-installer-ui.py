#!/usr/bin/env python3
"""Check the Piexed AEGIS OS installer UI and boot assets.

This is a static check. It does not run bsdinstall and does not boot the loader.
"""

from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
ERRORS = []


def require(path: str, needles: list[str]) -> str:
    p = ROOT / path
    if not p.is_file():
        ERRORS.append(f"missing file: {path}")
        return ""
    text = p.read_text(encoding="utf-8")
    for needle in needles:
        if needle not in text:
            ERRORS.append(f"{path}: missing {needle!r}")
    return text


ui = require(
    "installer/ui/index.html",
    [
        "Piexed AEGIS OS",
        "9.1.0",
        "Preview only",
        "AEGIS_ASK_PASSWORD=yes",
        "aegis-installer.sh --auto",
        "boot/welcome.html",
        "Desktop",
        "Server",
        "Cloud",
    ],
)

boot = require(
    "branding/boot/welcome.html",
    [
        "Piexed AEGIS OS 9.1.0",
        "v9.1.0",
        "prefers-reduced-motion",
        "Secure desktop, server and cloud.",
    ],
)

require(
    "installer/aegis-installer.sh",
    [
        "bsdinstall script",
        "ZFSBOOT_GELI_ENCRYPTION",
        "--dry-run",
        "local.lua",
        "openssl passwd -6",
        "AEGIS_ASK_PASSWORD",
    ],
)

require("branding/boot/local.lua", ["Piexed AEGIS OS", "loader.delay", "menu.autoboot"])
require("branding/boot/loader.conf.aegis", ["Piexed AEGIS OS 9.1.0", "splash.bmp"])


def check_js(html: str, name: str) -> None:
    blocks = re.findall(r"<script(?:\s[^>]*)?>(.*?)</script>", html, re.S | re.I)
    if not blocks:
        ERRORS.append(f"{name}: no inline script found")
        return
    node = shutil.which("node")
    if not node:
        print(f"SKIP node syntax check for {name}: node not installed")
        return
    for i, block in enumerate(blocks):
        with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as f:
            f.write(block)
            tmp = f.name
        try:
            run = subprocess.run([node, "--check", tmp], capture_output=True, text=True)
            if run.returncode != 0:
                ERRORS.append(f"{name}: script {i} syntax error: {run.stderr.strip()}")
        finally:
            Path(tmp).unlink(missing_ok=True)


check_js(ui, "installer/ui/index.html")
check_js(boot, "branding/boot/welcome.html")

for answer in ("desktop", "server", "cloud"):
    require(f"installer/answers/{answer}.env", ["AEGIS_PROFILE=", "AEGIS_ASK_PASSWORD=yes"])

if ERRORS:
    for error in ERRORS:
        print(f"FAIL: {error}")
    sys.exit(1)

print("PASS: installer UI, boot assets and answer files")
