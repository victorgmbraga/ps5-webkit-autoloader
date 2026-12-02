#!/usr/bin/env python3
"""Compile and run the loopback-server request-policy unit test."""

import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    compiler = (shutil.which(os.environ.get("HOST_CC", "cc"))
                or shutil.which("clang") or shutil.which("gcc"))
    if not compiler:
        raise SystemExit("A native C compiler is required.")

    with tempfile.TemporaryDirectory(prefix="wkal-http-policy-") as directory:
        binary = os.path.join(directory, "test-http-policy")
        subprocess.run(
            [
                compiler,
                "-D_GNU_SOURCE",
                "-Wall",
                "-Werror",
                "-I" + os.path.join(ROOT, "include"),
                "-I" + os.path.join(ROOT, "src"),
                os.path.join(ROOT, "src", "http_policy.c"),
                os.path.join(ROOT, "tools", "test_http_policy.c"),
                "-o",
                binary,
            ],
            check=True,
        )
        subprocess.run([binary], check=True)

    print("HTTP policy checks passed: origin allow-list, POST-only actions and request marker.")


if __name__ == "__main__":
    sys.exit(main())
