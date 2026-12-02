#!/usr/bin/env bash
# Build a one-shot kstuff-ng launcher from the pinned ps5-elfldr sources.
# No socksrv/listener is built: bootstrap.c spawns the embedded kstuff ELF.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SDK="${PS5_PAYLOAD_SDK:-/opt/ps5-payload-sdk}"
CC="$SDK/bin/prospero-clang"
STRIP="$SDK/bin/prospero-strip"
LOADER="$ROOT/third_party/ps5-elfldr"
KSTUFF="$ROOT/build/deps/kstuff.elf"
OUT="$ROOT/build/deps/kstuff-launcher.elf"
WORK="$ROOT/build/kstuff-launcher"

if [ ! -x "$CC" ]; then
    echo "Error: PS5 SDK not found at $SDK (set PS5_PAYLOAD_SDK)." >&2
    exit 1
fi
if [ ! -s "$KSTUFF" ]; then
    echo "Error: $KSTUFF is missing; run ./tools/download_deps.sh first." >&2
    exit 1
fi
if [ ! -f "$LOADER/elfldr.c" ]; then
    echo "Error: ps5-elfldr submodule is not initialised." >&2
    exit 1
fi

rm -rf "$WORK"
mkdir -p "$WORK"
cp "$LOADER"/*.c "$LOADER"/*.h "$WORK"/
cp "$ROOT/launcher/bootstrap.c" "$WORK/bootstrap.c"
cp "$KSTUFF" "$WORK/kstuff.elf"

cat > "$WORK/Makefile" <<'EOF'
PS5_PAYLOAD_SDK ?= /opt/ps5-payload-sdk
include $(PS5_PAYLOAD_SDK)/toolchain/prospero.mk

CFLAGS += -Wall -Werror -O1

all: kstuff-launcher.elf

bootstrap.o: bootstrap.c kstuff.elf
	$(CC) $(CFLAGS) -c -o $@ bootstrap.c
main.o: main.c bootstrap.elf
	$(CC) $(CFLAGS) -c -o $@ main.c
elfldr.o: elfldr.c
	$(CC) $(CFLAGS) -c -o $@ elfldr.c
pt.o: pt.c
	$(CC) $(CFLAGS) -c -o $@ pt.c
notify.o: notify.c
	$(CC) $(CFLAGS) -c -o $@ notify.c

bootstrap.elf: bootstrap.o elfldr.o pt.o notify.o
	$(CC) -o $@ $^
	$(STRIP) $@

kstuff-launcher.elf: main.o elfldr.o pt.o notify.o
	$(CC) -o $@ $^
	$(STRIP) $@

clean:
	rm -f *.o *.elf
EOF

make -C "$WORK" -j"$(nproc)" kstuff-launcher.elf
cp "$WORK/kstuff-launcher.elf" "$OUT"
echo "Built $OUT"
