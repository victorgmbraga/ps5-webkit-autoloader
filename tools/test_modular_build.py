#!/usr/bin/env python3
"""Verify the modular Wobkot/Relapse homescreen staging tree."""

import os
import subprocess
import sys
import tempfile


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOADER = os.path.join(ROOT, "third_party", "ps5-webkit-remote-loader")


def require(condition, message):
    if not condition:
        raise AssertionError(message)


with tempfile.TemporaryDirectory() as temporary:
    output = os.path.join(temporary, "page")
    os.makedirs(os.path.join(output, "payloads", "lua"))
    open(os.path.join(output, "payloads", "lua", "relapse.lua"), "wb").close()
    elfldr = os.path.join(temporary, "kstuff-launcher.elf")
    with open(elfldr, "wb") as stream:
        stream.write(b"\x7fELFtest")

    subprocess.run([
        sys.executable, os.path.join(ROOT, "tools", "build_modular_page.py"),
        "--output-dir", output,
        "--loader-dir", LOADER,
        "--version", "test",
        "--build-time", "test",
        "--elfldr-bin", elfldr,
        "--elfldr-name", "kstuff-launcher.elf",
    ], cwd=ROOT, check=True)

    def present(relative):
        return os.path.isfile(os.path.join(output, relative))

    require(present("vendor/wobkot/src/userland.js"), "Wobkot userland was not staged")
    require(present("vendor/wobkot/src/kernel.js"), "deferred Wobkot kernel was not staged")
    require(not present("vendor/wobkot/host.py"), "upstream Wobkot host was staged")
    require(not present("vendor/wobkot/src/ps4/impl.js"), "unused PS4 runtime was staged")
    require(present("payloads/autoloader.js"), "selection orchestrator was not staged")
    require(present("payloads/relapse.js"), "Wobkot Relapse wrapper was not staged")
    require(not present("payloads/poops.js"), "retired Poops payload was staged")
    require(not present("payloads/autoload.js"), "PC-host autoload.js was staged")
    require(not present("payloads/lua/relapse.lua"), "stale Lua Relapse survived the clean build")
    require(not os.path.isdir(os.path.join(output, "offsets")), "retired Poops offsets were staged")
    for retired in ("firmware.js", "rop.js", "webkit.js", "main.js", "kexp.js", "utils/rop_slave.js"):
        require(not present("src/" + retired), "retired runtime file was staged: " + retired)
    require(not present("shared/README.md"), "shared README was staged in AppCache")

    with open(os.path.join(output, "index.html"), encoding="utf-8") as stream:
        html = stream.read()
    order = [
        html.find("src/wobkot_bootstrap.js"),
        html.find("vendor/wobkot/src/misc.js"),
        html.find("vendor/wobkot/src/ps5/impl.js"),
        html.find("vendor/wobkot/src/userland.js"),
        html.find("src/wobkot_adapter.js"),
        html.find('name: "autoloader.js"'),
    ]
    require(all(position >= 0 for position in order), "modular index is missing Wobkot or orchestrator")
    require(order == sorted(order), "Wobkot scripts or first payload are out of order")

    missing = subprocess.run([
        sys.executable, os.path.join(ROOT, "tools", "build_modular_page.py"),
        "--output-dir", os.path.join(temporary, "missing"),
        "--loader-dir", LOADER,
        "--version", "test",
        "--build-time", "test",
        "--elfldr-bin", os.path.join(temporary, "does-not-exist.elf"),
        "--elfldr-name", "kstuff-launcher.elf",
    ], cwd=ROOT, capture_output=True, text=True)
    require(missing.returncode != 0, "missing --elfldr-bin must fail instead of staging stock elfldr")

print("Modular Wobkot + Relapse staging passed")
