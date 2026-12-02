#!/usr/bin/env bash
# Download the pinned kstuff-ng runtime asset. The verified digest sidecar is
# cached under build/deps/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# kstuff-ng is embedded into the homescreen launcher by build_kstuff_launcher.sh.
KSTUFF_REPO="EchoStretch/kstuff-ng"
DEFAULT_KSTUFF_TAG="v1.00"
DEFAULT_KSTUFF_SHA256="bcd6374418c96c1c52cee0bc2d1940e45d997e4ecd4f81ef032db65ca9aa195c"
KSTUFF_TAG="${KSTUFF_TAG:-$DEFAULT_KSTUFF_TAG}"
if [ -z "${KSTUFF_SHA256+x}" ]; then
    if [ "$KSTUFF_TAG" = "$DEFAULT_KSTUFF_TAG" ]; then
        KSTUFF_SHA256="$DEFAULT_KSTUFF_SHA256"
    else
        KSTUFF_SHA256=""
    fi
fi
KSTUFF_DEST="$ROOT/build/deps/kstuff.elf"

# Fetch the pinned release, verify the payload, and download it if needed.
download_release() {
    local repo="$1" tag="$2" dest="$3" pinned_sha="$4"
    python3 - "$repo" "$tag" "$dest" "$pinned_sha" <<'PY'
import gzip
import hashlib
import json
import os
import sys
import time
import urllib.request

repo, tag, dest, pinned_sha = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4].lower()
sidecar = dest + ".sha256"  # "<tag> <sha256>" cached after a successful verify
github_token = os.environ.get("GITHUB_TOKEN", "").strip()

def sha256_of(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

# Offline fast path: asset + verified hash (pinned or cached sidecar).
if os.path.isfile(dest):
    if pinned_sha and sha256_of(dest) == pinned_sha:
        with open(sidecar, "w") as f:
            f.write(f"{tag} {pinned_sha}\n")
        print(f"{os.path.basename(dest)} already present and verified ({tag}).")
        sys.exit(0)
    if not pinned_sha and os.path.isfile(sidecar):
        with open(sidecar) as f:
            parts = f.read().split()
        st_tag, st_hash = (parts[0], parts[1]) if len(parts) == 2 else ("", "")
        if st_tag == tag and st_hash and sha256_of(dest) == st_hash:
            print(f"{os.path.basename(dest)} already present and verified ({tag}).")
            sys.exit(0)
    print("Existing asset does not match the pinned release - re-checking...")

def fetch(url, attempts=5):
    """Fetch a URL, tolerating GitHub's flaky release CDN.

    Two things break urllib against github.com release downloads:
      - http.client adds `Accept-Encoding: identity` when unset, and the asset
        CDN (release-assets.githubusercontent.com) deterministically drops those
        connections. We send `gzip` and decompress by hand.
      - The CDN also intermittently closes connections before responding, so we
        retry with a short backoff.
    """
    last = None
    for i in range(attempts):
        headers = {
            "User-Agent": "ps5-webkit-autoloader-build",
            "Accept-Encoding": "gzip",
        }
        if github_token and url.startswith("https://api.github.com/"):
            headers["Authorization"] = f"Bearer {github_token}"
        req = urllib.request.Request(url, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                data = resp.read()
                if resp.headers.get("Content-Encoding", "").lower() == "gzip":
                    data = gzip.decompress(data)
                return data
        except Exception as exc:
            last = exc
            time.sleep(1 + i)
    raise last

try:
    release = json.loads(fetch(f"https://api.github.com/repos/{repo}/releases/tags/{tag}"))
except Exception as exc:
    print(f"Error: could not fetch release {tag} ({exc}).", file=sys.stderr)
    sys.exit(1)

expected_name = os.path.basename(dest)
ext = os.path.splitext(dest)[1]
assets = release.get("assets", [])
exact = [a for a in assets if a.get("name") == expected_name]
if len(exact) == 1:
    asset = exact[0]
else:
    matching_ext = [a for a in assets if a.get("name", "").endswith(ext)]
    if len(matching_ext) == 1:
        asset = matching_ext[0]
    elif len(matching_ext) > 1:
        names = ", ".join(a.get("name", "") for a in matching_ext)
        print(f"Error: release {tag} has multiple {ext} assets ({names}) and no {expected_name}.", file=sys.stderr)
        sys.exit(1)
    else:
        print(f"Error: release {tag} has no {ext} asset.", file=sys.stderr)
        sys.exit(1)

api_digest = asset.get("digest", "")
api_digest = api_digest.split(":", 1)[-1].lower() if ":" in api_digest else api_digest.lower()

if pinned_sha and api_digest and api_digest != pinned_sha:
    print(
        f"Error: release {tag} API digest ({api_digest}) does not match pinned sha256 ({pinned_sha}).",
        file=sys.stderr,
    )
    sys.exit(1)

digest = pinned_sha or api_digest
if not digest:
    print(
        f"Error: release {tag} has no sha256 digest; set KSTUFF_SHA256 to verify the download.",
        file=sys.stderr,
    )
    sys.exit(1)

# Already downloaded and matching the expected digest? Just cache the digest.
if os.path.isfile(dest) and sha256_of(dest) == digest:
    with open(sidecar, "w") as f:
        f.write(f"{tag} {digest}\n")
    print(f"{os.path.basename(dest)} already present and verified ({tag}).")
    sys.exit(0)

url = asset["browser_download_url"]
print(f"Fetching release metadata for {repo}@{tag}...")
print(f"Downloading {url} ...")
os.makedirs(os.path.dirname(dest), exist_ok=True)
tmp = dest + ".tmp"
try:
    data = fetch(url)
except Exception as exc:
    print(f"Error: download failed ({exc}).", file=sys.stderr)
    sys.exit(1)
with open(tmp, "wb") as f:
    f.write(data)

actual = hashlib.sha256(data).hexdigest()
if actual != digest:
    os.remove(tmp)
    print(f"Error: sha256 mismatch (got {actual}, expected {digest}).", file=sys.stderr)
    sys.exit(1)
print(f"sha256 verified: {actual}")

os.replace(tmp, dest)
with open(sidecar, "w") as f:
    f.write(f"{tag} {digest}\n")
print(f"{os.path.basename(dest)} ready ({tag}): {dest}")
PY
}

download_release "$KSTUFF_REPO" "$KSTUFF_TAG" "$KSTUFF_DEST" "$KSTUFF_SHA256"
