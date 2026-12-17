BINARY_NAME=dclock
SOURCE_DIR=cmd/dclock
BUILD_DIR=bin

GO=go
# QTRUNTIME=1 builds libdux-qt-runtime from the dux-qt-runtime submodule and embeds it.
QTRUNTIME ?= $(or $(QTBASE),0)
QTRUNTIME_SRC ?= ../../dux-qt-runtime
QTRUNTIME_BUILD ?= ../../build/dux-qt-runtime
QTRUNTIME_LIB = $(QTRUNTIME_BUILD)/src/libdux-qt-runtime.so.0
QTRUNTIME_EMBED_DIR = internal/qtruntimeembed/lib
QTRUNTIME_CRASH ?= $(if $(wildcard /usr/lib*/cmake/cpptrace /usr/lib/*/cmake/cpptrace /usr/local/lib*/cmake/cpptrace),ON,OFF)
SHELL_DIR=../quickshell
EMBED_DIR = internal/shellembed/dist

BASE_VERSION=$(or $(shell git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//'),0.1.0)
COMMIT_COUNT=$(shell git rev-list --count HEAD 2>/dev/null || echo "0")
COMMIT_HASH=$(shell git rev-parse --short=8 HEAD 2>/dev/null || echo "unknown")
VERSION?=$(BASE_VERSION)+git$(COMMIT_COUNT).$(COMMIT_HASH)
BUILD_TIME?=$(shell date -u '+%Y-%m-%d_%H:%M:%S')
COMMIT?=$(COMMIT_HASH)

BUILD_LDFLAGS=-ldflags='-s -w -X main.Version=$(VERSION) -X main.BuildTime=$(BUILD_TIME) -X main.Commit=$(COMMIT)'

ifeq ($(QTRUNTIME),0)
QTRUNTIME_DEP =
QTRUNTIME_TAG =
else
QTRUNTIME_DEP = qtruntime
QTRUNTIME_TAG = withqtruntime
endif

.PHONY: all build dev qtruntime clean-qtruntime sync-shell clean test fmt vet deps help

all: build

qtruntime:
	@test -f $(QTRUNTIME_SRC)/CMakeLists.txt || git -C ../.. submodule update --init dux-qt-runtime 2>/dev/null || true
	@test -f $(QTRUNTIME_SRC)/CMakeLists.txt || { \
		echo "dux-qt-runtime source not found at $(QTRUNTIME_SRC)."; \
		echo "Install the dux-qt-runtime package and build with QTRUNTIME=0, or clone"; \
		echo "https://github.com/duxlabs-dev/dux-qt-runtime to $(QTRUNTIME_SRC)."; \
		exit 1; }
	@cmake -S $(QTRUNTIME_SRC) -B $(QTRUNTIME_BUILD) -GNinja -DCMAKE_BUILD_TYPE=Release -DDUX_QT_BASE_COMPAT=OFF -DCRASH_HANDLER=$(QTRUNTIME_CRASH) \
		-DDISTRIBUTOR=dux-apps-source -DGIT_REVISION=$$(git -C $(QTRUNTIME_SRC) rev-parse --short=8 HEAD 2>/dev/null || echo unknown)
	cmake --build $(QTRUNTIME_BUILD)
	@mkdir -p $(QTRUNTIME_EMBED_DIR)
	@strip --strip-unneeded -o $(QTRUNTIME_EMBED_DIR)/libdux-qt-runtime.so.0 $(QTRUNTIME_LIB)
	@sha256sum $(QTRUNTIME_EMBED_DIR)/libdux-qt-runtime.so.0 | cut -c1-16 > $(QTRUNTIME_EMBED_DIR)/.dankrev

sync-shell:
	@test -f $(SHELL_DIR)/shell.qml || { echo "quickshell missing at $(SHELL_DIR)"; exit 1; }
	@mkdir -p $(EMBED_DIR)
	@find $(EMBED_DIR) -mindepth 1 ! -name .placeholder -delete
	@tar -C $(SHELL_DIR) --exclude=.qmlls.ini -chf - . | tar -C $(EMBED_DIR) -xf -
	@rm -rf $(EMBED_DIR)/scripts $(EMBED_DIR)/tests $(EMBED_DIR)/.claude
	@rm -f $(EMBED_DIR)/translations/extract_translations.py

build: sync-shell $(QTRUNTIME_DEP)
	@echo "Building $(BINARY_NAME)..."
	@mkdir -p $(BUILD_DIR)
	CGO_ENABLED=0 $(GO) build -tags 'withshell $(QTRUNTIME_TAG)' $(BUILD_LDFLAGS) -o $(BUILD_DIR)/$(BINARY_NAME) ./$(SOURCE_DIR)
	@echo "Build complete: $(BUILD_DIR)/$(BINARY_NAME)"

dev: $(QTRUNTIME_DEP)
	@mkdir -p $(BUILD_DIR)
	CGO_ENABLED=0 $(GO) build -tags '$(QTRUNTIME_TAG)' -o $(BUILD_DIR)/$(BINARY_NAME) ./$(SOURCE_DIR)

clean:
	@rm -rf $(BUILD_DIR)
	@test ! -d $(EMBED_DIR) || find $(EMBED_DIR) -mindepth 1 ! -name .placeholder -delete
	@test ! -d $(QTRUNTIME_EMBED_DIR) || find $(QTRUNTIME_EMBED_DIR) -mindepth 1 ! -name .placeholder -delete

clean-qtruntime:
	@rm -rf $(QTRUNTIME_BUILD)

test:
	CGO_ENABLED=0 $(GO) test ./...

fmt:
	$(GO) fmt ./...

vet:
	CGO_ENABLED=0 $(GO) vet ./...

deps:
	$(GO) mod tidy
	$(GO) mod download

help:
	@echo "Targets: build dev qtruntime clean-qtruntime sync-shell clean test fmt vet deps"
	@echo "QTRUNTIME=1 embeds libdux-qt-runtime from the submodule; QTRUNTIME=0 loads an installed dux-qt-runtime"
