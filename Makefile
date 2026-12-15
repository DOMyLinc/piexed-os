#===============================================================================
# Piexed AEGIS Flavour Distro — MASTER BUILD SYSTEM
# Base: FreeBSD 14-STABLE · Version: 9.1.0 Apple flavour · Release: v5
# Built and engineered by Piexed Inc Core Engineer (Team Dankyi)
# One security core, four profiles: pi / desktop / server / enterprise
#===============================================================================

VERSION = 9.1.0
RELEASE = v5
OUTPUT_DIR = output
export PATH := $(HOME)/.cargo/bin:$(PATH)

GREEN = \033[0;32m
BLUE = \033[0;34m
CYAN = \033[0;36m
NC = \033[0m

all: build

## build - Build default (desktop) image on a FreeBSD host
build:
	@echo "$(CYAN)=== Building Piexed AEGIS $VERSION ($(RELEASE)) ===$(NC)"
	@sh scripts/build-profile.sh desktop $(VERSION)

## aegis-pi - ARM64 image for Raspberry Pi 4/5 (U-Boot, OTP attestation)
aegis-pi:
	@echo "$(CYAN)=== AEGIS-Pi build ===$(NC)"
	@sh scripts/build-profile.sh pi $(VERSION)

## aegis-desktop - x86_64/ARM64 desktop image (Shield GUI, FIDO2, TPM)
aegis-desktop:
	@echo "$(CYAN)=== AEGIS-Desktop build ===$(NC)"
	@sh scripts/build-profile.sh desktop $(VERSION)

## aegis-server - headless server image (Wazuh manager, Suricata)
aegis-server:
	@echo "$(CYAN)=== AEGIS-Server build ===$(NC)"
	@sh scripts/build-profile.sh server $(VERSION)

## aegis-enterprise - cluster image (Ansible, Terraform, SSO, multi-tenant)
aegis-enterprise:
	@echo "$(CYAN)=== AEGIS-Enterprise build ===$(NC)"
	@sh scripts/build-profile.sh enterprise $(VERSION)

## build-rust - Build Rust daemons
build-rust:
	@for c in piexed-fw aegis-core aegis-crypt aegis-behavior; do \
	  echo "$(CYAN)building $$c$(NC)"; \
	  (cd src/$$c && cargo build --release) || exit 1; \
	done

## installer-check - Check installer script, UI, boot assets and splash
installer-check:
	@mkdir -p build
	@python3 scripts/check-installer-ui.py
	@sh -n installer/aegis-installer.sh installer/install.sh installer/piexed-installer.sh
	@python3 scripts/gen-splash-bmp.py build/splash-check.bmp
	@python3 -c "import struct; b=open('build/splash-check.bmp','rb').read(30); assert b[:2]==b'BM'; w,h=struct.unpack('<ii',b[18:26]); assert (w,h)==(640,400), (w,h); assert struct.unpack('<H',b[28:30])[0]==8"
	@echo "installer: OK"

## test - Run all tests
test:
	@cd src/piexed-fw && cargo test
	@cd src/aegis-core && cargo test
	@cd src/aegis-crypt && cargo build --release
	@cd src/aegis-behavior && cargo test
	@sh -n scripts/build-freebsd.sh scripts/build-profile.sh scripts/aegis-profile-setup.sh \
	  scripts/cloudflare-setup.sh scripts/mdm-enroll.sh scripts/tenant-create.sh \
	  scripts/audit-export.sh scripts/geoip-update.sh scripts/gen-sbom.sh \
	  scripts/phase1-verify.sh scripts/aegis-v5-verify.sh \
	  scripts/cloud-bootstrap.sh scripts/cloud-bundle.sh && echo "scripts: OK"
	@python3 -c "import html.parser" && echo "python: OK"
	@sh scripts/cloud-check.sh
	@$(MAKE) installer-check

## verify-v5 - Check all v5 deliverables and per-profile configs
verify-v5:
	@sh scripts/aegis-v5-verify.sh

## cloud-check - Check cloud docs, AWS module and bootstrap invariants
cloud-check:
	@sh scripts/cloud-check.sh

## verify-hardening - Phase 1 hardening check (run on FreeBSD host)
verify-hardening:
	@sh scripts/phase1-verify.sh

## sbom - Generate SBOM for a staged root
sbom:
	@sh scripts/gen-sbom.sh build/stage output/sbom-$(VERSION).json

## clean - Clean build
clean:
	@rm -rf output build 2>/dev/null || true
	@echo "Cleaned!"

## info - Show info
info:
	@echo "=== Piexed AEGIS Flavour Distro v$(VERSION) ($(RELEASE)) ==="
	@ls -lh output/*.iso output/*.img 2>/dev/null || echo "No image"

## help - Help
help:
	@echo ""
	@echo "Piexed AEGIS Flavour Distro v$(VERSION) ($(RELEASE)) — Apple flavour"
	@echo "Built and engineered by Piexed Inc Core Engineer"
	@echo ""
	@echo "make aegis-pi         - ARM64 image for Raspberry Pi 4/5"
	@echo "make aegis-desktop    - x86_64/ARM64 desktop image"
	@echo "make aegis-server     - headless server image"
	@echo "make aegis-enterprise - multi-node cluster image"
	@echo "make build            - Default (desktop) build"
	@echo "make build-rust       - Build Rust daemons"
	@echo "make test             - Run tests (incl. installer and behavioral engine)"
	@echo "make installer-check  - Check installer, UI, boot animation assets"
	@echo "make verify-v5        - Check docs/configs/profiles and installer assets"
	@echo "make cloud-check      - Check cloud docs and AWS module"
	@echo "make verify-hardening - Phase 1 hardening check (FreeBSD)"
	@echo "make sbom             - Generate SBOM"
	@echo "make clean            - Clean"
	@echo "make info             - Show images"
	@echo ""
