#===============================================================================
# Piẻxed OS - MASTER BUILD SYSTEM
# Version: 1.0.0 Professional Edition
# Zero Bugs - All Features - Jarvis AI - 300+ Tools
#===============================================================================

VERSION ?= 1.2.0
# Colors
GREEN = \033[0;32m
BLUE = \033[0;34m
CYAN = \033[0;36m
NC = \033[0m

all: build

## build - Build desktop, server, and Android packages
build: build-desktop build-server build-android

build-desktop:
	@echo "$(CYAN)=== Building Piẻxed OS Desktop $(VERSION) ===$(NC)"
	@sudo bash scripts/build-iso.sh "$(VERSION)" desktop

build-server:
	@echo "$(CYAN)=== Building Piẻxed OS Server $(VERSION) ===$(NC)"
	@sudo bash scripts/build-iso.sh "$(VERSION)" server

build-android:
	@echo "$(CYAN)=== Packaging Piẻxed OS Android $(VERSION) ===$(NC)"
	@mkdir -p dist/android
	@OUTPUT_DIR="$(CURDIR)/dist/android" bash scripts/build-android.sh "$(VERSION)"
	@tar -czf "dist/piexed-os-$(VERSION)-android.tar.gz" -C dist/android piexed-android-install.sh piexed-android-launch.sh piexed-android-x11.sh

## clean - Clean build
clean:
	@rm -rf dist output build workspace 2>/dev/null || true
	@echo "Cleaned!"

## upload - Upload to GitHub
upload:
	@echo "Upload to GitHub:"
	@echo "1. Go to: https://github.com/new"
	@echo "2. Create repo 'piexed-os'"
	@echo "3. Upload files"

## test-oracle - Test instructions
test-oracle:
	@echo "=== Test in Oracle VM ==="
	@echo "1. Create VM: Ubuntu 64-bit, 4GB RAM, 40GB"
	@echo "2. Mount ISO from dist/"
	@echo "3. Boot the live desktop and launch Install Piẻxed OS"

## info - Show info
info:
	@echo "=== Piẻxed OS v$(VERSION) ==="
	@ls -lh dist/*.iso 2>/dev/null || echo "No ISO"

## help - Help
help:
	@echo ""
	@echo "Piẻxed OS v$(VERSION) - Multi-edition Build"
	@echo ""
	@echo "make build VERSION=1.2.0         - Build all editions"
	@echo "make build-desktop VERSION=1.2.0 - Build desktop ISO"
	@echo "make build-server VERSION=1.2.0  - Build server ISO"
	@echo "make build-android VERSION=1.2.0 - Package Android installer"
	@echo "make clean       - Clean"
	@echo "make test-oracle - Test in Oracle"
	@echo "make info        - Show ISO"
	@echo ""