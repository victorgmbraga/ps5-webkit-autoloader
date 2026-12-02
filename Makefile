# Native installer for the offline homescreen app.
PYTHON := python3
LOADER ?= $(if $(wildcard third_party/ps5-webkit-remote-loader/installer/common/common.mk),third_party/ps5-webkit-remote-loader,../..)
INSTALLER_COMMON := $(LOADER)/installer/common
include $(INSTALLER_COMMON)/common.mk
SDK := /opt/ps5-payload-sdk
CC := $(SDK)/bin/prospero-clang
STRIP := $(SDK)/bin/prospero-strip
TARGET := $(SDK)/target
CFLAGS := -Os -Wall -ffunction-sections -fdata-sections -Iinclude -I$(INSTALLER_COMMON) -I$(TARGET)/include
LDFLAGS := -Wl,--gc-sections
LIBS := $(TARGET)/lib/libmicrohttpd.a -L$(TARGET)/lib -lpthread \
        -lSceNetCtl -lSceUserService -lSceSystemService -lSceAppInstUtil
# The shared installer helper follows symlinks while clearing WebKit data;
# use the hardened product-specific cleaner instead.
COMMON_SRCS := $(filter-out $(INSTALLER_COMMON)/webkit_cleaner.c,$(INSTALLER_COMMON_SRCS))
SRCS := src/main.c src/http_server.c src/http_policy.c src/webkit_cleaner.c $(COMMON_SRCS)
ELF := installer.elf

# One version per make invocation, including dirty-tree builds.
ifndef BUILD_VERSION
BUILD_VERSION := $(shell $(PYTHON) tools/gen_version.py --print)
endif
export BUILD_VERSION

ifndef BUILD_TITLE
BUILD_TITLE := $(shell $(PYTHON) tools/gen_version.py --title)
endif

# Modular homescreen page carrying autoloader.js and the embedded kstuff-ng
# launcher.
KSTUFF_TAG ?= v1.00
KSTUFF_BIN := build/deps/kstuff.elf
KSTUFF_LAUNCHER := build/deps/kstuff-launcher.elf
KSTUFF_LAUNCHER_NAME := kstuff-launcher.elf
export KSTUFF_TAG
APP_PAGE := build/autoloader/index.html
STAGE := frontend/dist
REGISTRY := include/file_registry.h include/file_registry.c
ICONS := assets/icon0.png
INSTALLER_LOGO := frontend/installer-page/logo.svg

# Optional cache-repair hardware test builds; use make clean all when changing.
SIMULATE ?= 0
ifneq ($(SIMULATE),0)
CFLAGS += -DINSTALLER_SIMULATE_CACHE_CORRUPTION=$(SIMULATE)
endif

all: $(ELF)

version:
	$(PYTHON) tools/gen_version.py

print-version:
	@echo $(BUILD_VERSION)

test:
	$(PYTHON) tools/test_modular_build.py
	$(PYTHON) tools/test_http_policy.py
	$(PYTHON) tools/test_webkit_cleaner.py
	node tools/test_installer.js
	node tools/test_selection_flow.js

# Run on Linux or in the SDK container; PS5 services are stubbed.
test-native:
	$(PYTHON) $(LOADER)/tools/installer_common_test.py

icons: $(ICONS) $(INSTALLER_LOGO)
assets/icon0.png: assets/icon.svg tools/gen_icons.py
	$(PYTHON) tools/gen_icons.py

$(INSTALLER_LOGO): assets/icon.svg
	cp $< $@

payload-deps:
	./tools/download_deps.sh

$(KSTUFF_BIN):
	./tools/download_deps.sh
	@test -s $@

$(KSTUFF_LAUNCHER): $(KSTUFF_BIN) launcher/bootstrap.c tools/build_kstuff_launcher.sh $(wildcard third_party/ps5-elfldr/*.c third_party/ps5-elfldr/*.h)
	./tools/build_kstuff_launcher.sh

# Homescreen page: kstuff-ng is embedded in the launcher, so there is no target
# payload and no runtime listener.
page: $(KSTUFF_LAUNCHER)
	@mkdir -p build/autoloader
	$(PYTHON) tools/build_modular_page.py \
	    --output-dir build/autoloader \
	    --loader-dir $(LOADER) \
	    --title "$(BUILD_TITLE)" \
	    --version $(BUILD_VERSION) \
	    --elfldr-name $(KSTUFF_LAUNCHER_NAME) \
	    --elfldr-bin $(KSTUFF_LAUNCHER)

registry: version page $(INSTALLER_LOGO)
	rm -rf $(STAGE)
	@mkdir -p $(STAGE)/app/$(BUILD_VERSION)
	cp frontend/installer-page/index.html $(INSTALLER_LOGO) $(STAGE)/
	cp frontend/pointer/index.html $(STAGE)/app/index.html
	cp -R build/autoloader/. $(STAGE)/app/$(BUILD_VERSION)/
	@echo "$(BUILD_VERSION)" > $(STAGE)/VERSION
	$(PYTHON) tools/gen_file_registry.py $(STAGE) $(word 1,$(REGISTRY)) $(word 2,$(REGISTRY))

$(ELF): registry icons $(SRCS) $(wildcard include/*.h) $(wildcard src/*.h) $(INSTALLER_COMMON_HEADERS)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $(SRCS) include/file_registry.c $(LIBS)
	$(STRIP) $@

dev: page
	$(PYTHON) -m http.server 8123 --bind 127.0.0.1 --directory build/autoloader

clean:
	rm -rf $(STAGE) build/autoloader
	rm -f $(ELF) $(REGISTRY) include/wkali_version.h $(KSTUFF_LAUNCHER)

.PHONY: all version print-version test test-native icons payload-deps page registry dev clean
