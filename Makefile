#===============================================================================
# Piẻxed OS - experimental build entry points
#===============================================================================

VERSION = 1.0.0
OUTPUT_DIR = output

# Colors
GREEN = \033[0;32m
BLUE = \033[0;34m
CYAN = \033[0;36m
NC = \033[0m

all: build

## build - Build ISO (Main)
build:
	@echo "$(CYAN)=== Building Piẻxed OS ===$(NC)"
	@chmod +x scripts/master-build.sh
	@sudo scripts/master-build.sh

## clean - Clean build
clean:
	@rm -rf output build workspace 2>/dev/null || true
	@echo "Cleaned!"

## upload - Upload to GitHub
upload:
	@echo "This project already exists at https://github.com/DOMyLinc/piexed-os"
	@echo "See UPLOAD.md for the contribution and website publishing guide."

## test-oracle - Test instructions
test-oracle:
	@echo "No verified bootable installer image is currently available."
	@echo "Do not install generated images on a physical or production system."
	@echo "Read docs/README.md and docs/SECURITY.md before testing in a disposable VM."

## info - Show info
info:
	@echo "=== Piẻxed OS v$(VERSION) ==="
	@ls -lh output/*.iso 2>/dev/null || echo "No ISO"

## help - Help
help:
	@echo ""
	@echo "Piẻxed OS experimental build"
	@echo ""
	@echo "make build       - Run experimental desktop build (requires review and root)"
	@echo "make clean       - Remove local build output"
	@echo "make test-oracle - Show current VM testing status"
	@echo "make info        - List generated ISO artifacts"
	@echo ""
	@echo "Current artifacts are not verified bootable or safe to install."
	@echo "Read docs/README.md and docs/SECURITY.md first."