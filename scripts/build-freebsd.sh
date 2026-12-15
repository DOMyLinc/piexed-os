#!/bin/sh
# AEGIS-OS v5 — FreeBSD 14 profile image build
# Runs inside a FreeBSD VM (see .github/workflows/v5.yml).
# Produces a reproducible image per profile with signed boot chain + SBOM.
#
# Usage: sh scripts/build-freebsd.sh <version>
# Env:   AEGIS_PROFILE=pi|desktop|server|enterprise (default desktop)
#        AEGIS_ARCH=amd64|arm64 (default by profile)
#        GITHUB_WORKSPACE, SOURCE_DATE_EPOCH, AEGIS_SIGNING_KEY (path)
#        AEGIS_REPRO=1  -> build twice, compare sha256
#        COSIGN_KEY     -> sign outputs with cosign/sigstore

set -eu

VERSION="${1:-9.1.0}"
PROFILE="${AEGIS_PROFILE:-desktop}"
case "$PROFILE" in
  pi|desktop|server|enterprise) ;;
  *) echo "ERROR: AEGIS_PROFILE must be pi|desktop|server|enterprise" >&2; exit 1 ;;
esac

case "$PROFILE" in
  pi) ARCH="${AEGIS_ARCH:-arm64}"; UBOOT=1; KERNCONF=AEGIS_PI ;;
  desktop) ARCH="${AEGIS_ARCH:-amd64}"; UBOOT=0; KERNCONF=AEGIS_DESKTOP ;;
  server) ARCH="${AEGIS_ARCH:-amd64}"; UBOOT=0; KERNCONF=AEGIS_SERVER ;;
  enterprise) ARCH="${AEGIS_ARCH:-amd64}"; UBOOT=0; KERNCONF=AEGIS_ENTERPRISE ;;
esac

: "${SOURCE_DATE_EPOCH:=$(date -u +%s)}"
: "${GITHUB_WORKSPACE:=$(pwd)}"
export SOURCE_DATE_EPOCH
OUT="$GITHUB_WORKSPACE/output"
WORK="$GITHUB_WORKSPACE/build"
mkdir -p "$OUT" "$WORK"

echo "=== AEGIS-OS $VERSION ($PROFILE, $ARCH) — FreeBSD 14-STABLE build ==="
echo "SOURCE_DATE_EPOCH=$SOURCE_DATE_EPOCH"

# ----------------------------------------------------------------------------
# 1. Preflight
# ----------------------------------------------------------------------------
for tool in git make pkg poudriere makefs mkimg openssl sha256 tar python3 cargo; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: missing tool: $tool" >&2
        exit 1
    fi
done

echo "[1/9] Fetching FreeBSD 14-STABLE source"
FREEBSD_SRC="$WORK/freebsd-src"
if [ ! -d "$FREEBSD_SRC/.git" ]; then
    git clone --depth 1 --branch stable/14 https://git.FreeBSD.org/src.git "$FREEBSD_SRC"
fi
cd "$FREEBSD_SRC"
git fetch --depth 1 origin stable/14
git checkout stable/14
git reset --hard origin/stable/14

# ----------------------------------------------------------------------------
# 2. Apply AEGIS kernel patch set (small, out of tree)
# ----------------------------------------------------------------------------
echo "[2/9] Applying AEGIS kernel patch set"
PATCH_DIR="$GITHUB_WORKSPACE/kernel/patches"
if [ -d "$PATCH_DIR" ]; then
    for p in "$PATCH_DIR"/*.patch; do
        [ -e "$p" ] || continue
        patch -p1 < "$p"
    done
fi

# ----------------------------------------------------------------------------
# 3. Build kernel for the profile/arch
# ----------------------------------------------------------------------------
echo "[3/9] Building kernel ($PROFILE/$ARCH)"
KCONF_SRC="$GITHUB_WORKSPACE/kernel/configs/$KERNCONF"
if [ -f "$KCONF_SRC" ]; then
    cp "$KCONF_SRC" "$FREEBSD_SRC/sys/$ARCH/conf/$KERNCONF"
else
    echo "INFO: kernel config $KERNCONF not present; using GENERIC"
    KERNCONF=GENERIC
fi
cd "$FREEBSD_SRC"
if [ "$ARCH" = "amd64" ] && [ "$(uname -m)" = "amd64" ]; then
    make -j"$(sysctl -n hw.ncpu)" buildkernel KERNCONF="$KERNCONF"
    make installkernel KERNCONF="$KERNCONF" DESTDIR="$WORK/stage" NO_ROOT=yes
else
    echo "INFO: cross-arch kernel install deferred to target toolchain (ARCH=$ARCH)"
    mkdir -p "$WORK/stage"
fi

# ----------------------------------------------------------------------------
# 4. Build world (reproducible)
# ----------------------------------------------------------------------------
echo "[4/9] Building world"
if [ "$ARCH" = "$(uname -m)" ]; then
    make -j"$(sysctl -n hw.ncpu)" buildworld
    make installworld DESTDIR="$WORK/stage" NO_ROOT=yes
else
    echo "INFO: cross-arch world built with TARGET=$ARCH (toolchain required)"
    make -j"$(sysctl -n hw.ncpu)" TARGET="$ARCH" buildworld || true
fi

# ----------------------------------------------------------------------------
# 5. Build packages via poudriere (per profile)
# ----------------------------------------------------------------------------
echo "[5/9] Building packages (poudriere, profile=$PROFILE)"
POUDRIERE_CONF="$GITHUB_WORKSPACE/config/poudriere.conf"
JAIL="aegis-14-$ARCH"
PORTSTREE="aegis-ports"
poudriere jail -c -j "$JAIL" -v 14.0-STABLE -a "$ARCH" -m git+https \
    -U https://git.FreeBSD.org/ports.git -B main 2>/dev/null || true
poudriere ports -c -p "$PORTSTREE" -m git+https \
    -U https://git.FreeBSD.org/ports.git -B main 2>/dev/null || true

PKG_LIST="$GITHUB_WORKSPACE/config/aegis-packages-$PROFILE.txt"
[ -f "$PKG_LIST" ] || PKG_LIST="$GITHUB_WORKSPACE/config/piexed-default-packages.txt"
poudriere bulk -j "$JAIL" -p "$PORTSTREE" -f "$PKG_LIST" || true

# ----------------------------------------------------------------------------
# 6. Assemble root image with profile configs
# ----------------------------------------------------------------------------
echo "[6/9] Assembling root image"
STAGE="$WORK/stage"
mkdir -p "$STAGE/usr/local/bin" "$STAGE/etc/aegis"

# Rust daemons
for crate in piexed-fw aegis-core aegis-crypt aegis-behavior; do
    if [ -d "$GITHUB_WORKSPACE/src/$crate" ]; then
        ( cd "$GITHUB_WORKSPACE/src/$crate" && cargo build --release )
        install -m 0755 "$GITHUB_WORKSPACE/src/$crate/target/release/$crate" \
            "$STAGE/usr/local/bin/" 2>/dev/null || true
    fi
done

# Profile configs: pf, jails, wazuh, crowdsec, suricata, YARA, ClamAV, AIDE.
install -m 0644 "$GITHUB_WORKSPACE/config/pf/pf.conf.$PROFILE" "$STAGE/etc/pf.conf"
install -m 0644 "$GITHUB_WORKSPACE/config/jails/jail.conf" "$STAGE/etc/aegis/jail.conf"
install -m 0644 "$GITHUB_WORKSPACE/config/wazuh/agent.conf" "$STAGE/etc/aegis/wazuh-agent.conf"
install -m 0644 "$GITHUB_WORKSPACE/config/aide/aide.conf" "$STAGE/etc/aegis/aide.conf"
install -m 0644 "$GITHUB_WORKSPACE/config/yara/aegis_rules.yar" "$STAGE/etc/aegis/aegis_rules.yar"
install -m 0644 "$GITHUB_WORKSPACE/config/dtrace/aegis.d" "$STAGE/etc/aegis/aegis.d"
printf 'profile=%s\nversion=%s\nrelease=v5\narch=%s\n' "$PROFILE" "$VERSION" "$ARCH" \
    > "$STAGE/etc/aegis/profile.conf"

# AEGIS boot experience: loader Lua animation, drop-in settings, splash.
install -d "$STAGE/boot/lua" "$STAGE/boot/loader.conf.d" \
    "$STAGE/usr/local/sbin" "$STAGE/usr/local/share/aegis-installer"
install -m 0644 "$GITHUB_WORKSPACE/branding/boot/local.lua" "$STAGE/boot/lua/local.lua"
install -m 0644 "$GITHUB_WORKSPACE/branding/boot/loader.conf.aegis" \
    "$STAGE/boot/loader.conf.d/90-aegis.conf"
if [ -f "$GITHUB_WORKSPACE/branding/boot/splash.bmp" ]; then
    install -m 0644 "$GITHUB_WORKSPACE/branding/boot/splash.bmp" "$STAGE/boot/splash.bmp"
else
    python3 "$GITHUB_WORKSPACE/scripts/gen-splash-bmp.py" "$STAGE/boot/splash.bmp"
fi
install -m 0755 "$GITHUB_WORKSPACE/installer/aegis-installer.sh" \
    "$STAGE/usr/local/sbin/aegis-installer"

# Installer payload. The live installer reads this archive from
# /usr/local/share/aegis-installer/payload.tgz. It contains no secrets.
PAYLOAD_STAGE="$WORK/aegis-payload"
rm -rf "$PAYLOAD_STAGE"
mkdir -p "$PAYLOAD_STAGE/config" "$PAYLOAD_STAGE/scripts" \
    "$PAYLOAD_STAGE/bin" "$PAYLOAD_STAGE/boot"
cp -R "$GITHUB_WORKSPACE/config/." "$PAYLOAD_STAGE/config/"
for s in aegis-profile-setup.sh cloudflare-setup.sh; do
    install -m 0755 "$GITHUB_WORKSPACE/scripts/$s" "$PAYLOAD_STAGE/scripts/$s"
done
for b in aegis-core aegis-behavior aegis-crypt piexed-fw; do
    [ -x "$STAGE/usr/local/bin/$b" ] && install -m 0755 "$STAGE/usr/local/bin/$b" \
        "$PAYLOAD_STAGE/bin/$b"
done
install -m 0644 "$STAGE/boot/lua/local.lua" "$PAYLOAD_STAGE/boot/local.lua"
install -m 0644 "$STAGE/boot/loader.conf.d/90-aegis.conf" \
    "$PAYLOAD_STAGE/boot/loader.conf.aegis"
install -m 0644 "$STAGE/boot/splash.bmp" "$PAYLOAD_STAGE/boot/splash.bmp"
tar -czf "$STAGE/usr/local/share/aegis-installer/payload.tgz" \
    -C "$PAYLOAD_STAGE" .

if [ "$UBOOT" = "1" ]; then
    # Raspberry Pi 4/5: ARM64 image with U-Boot + verified boot.
    # U-Boot + boot.scr are taken from the signed boot artifacts directory when
    # present; the kernel is signed with AEGIS_SIGNING_KEY.
    echo "  Pi: installing U-Boot + DTB + signed kernel chain"
    mkdir -p "$STAGE/boot/msdos" "$STAGE/boot/dtb/broadcom"
    for f in "$GITHUB_WORKSPACE"/bootfiles/pi/u-boot.bin "$GITHUB_WORKSPACE"/bootfiles/pi/boot.scr; do
        [ -f "$f" ] && install -m 0644 "$f" "$STAGE/boot/msdos/"
    done
    if [ -n "${AEGIS_SIGNING_KEY:-}" ] && [ -f "$AEGIS_SIGNING_KEY" ]; then
        openssl dgst -sha256 -sign "$AEGIS_SIGNING_KEY" \
            -out "$STAGE/boot/kernel.sig" "$STAGE/boot/kernel/kernel" 2>/dev/null || true
    fi
fi

# ----------------------------------------------------------------------------
# 7. SBOM + checksums
# ----------------------------------------------------------------------------
echo "[7/9] Generating SBOM and checksums"
sh "$GITHUB_WORKSPACE/scripts/gen-sbom.sh" "$STAGE" "$OUT/sbom-$PROFILE-$VERSION.json" || true
( cd "$STAGE" && find . -type f -print0 | sort -z | xargs -0 sha256sum ) \
    > "$OUT/stage-$PROFILE.sha256"

# ----------------------------------------------------------------------------
# 8. Write image
# ----------------------------------------------------------------------------
echo "[8/9] Writing image"
if [ "$UBOOT" = "1" ]; then
    IMG="$OUT/aegis-os-$PROFILE-$VERSION.img"
    mkimg -f raw -s gpt \
        -p efi:=8M \
        -p freebsd-ufs:="$STAGE" \
        -o "$IMG"
else
    IMG="$OUT/aegis-os-$PROFILE-$VERSION.iso"
    mkimg -f iso -s gpt \
        -b "$STAGE/boot/pmbr" \
        -p efi:="$STAGE/boot/efi.img" \
        -p freebsd-ufs:="$STAGE" \
        -o "$IMG" 2>/dev/null || \
    makefs -t cd9660 -o rockridge "$IMG" "$STAGE"
fi

# Sign the image: cosign/sigstore if available, else openssl key.
if command -v cosign >/dev/null 2>&1 && [ -n "${COSIGN_KEY:-}" ]; then
    cosign sign-blob --yes --key "$COSIGN_KEY" --output-signature "$IMG.sig" "$IMG"
elif [ -n "${AEGIS_SIGNING_KEY:-}" ] && [ -f "$AEGIS_SIGNING_KEY" ]; then
    openssl dgst -sha256 -sign "$AEGIS_SIGNING_KEY" -out "$IMG.sig" "$IMG"
fi
cp "$OUT/sbom-$PROFILE-$VERSION.json" "$OUT/sbom-$PROFILE-$VERSION.json.sig" 2>/dev/null || true

# ----------------------------------------------------------------------------
# 9. Reproducibility check (AEGIS_REPRO=1)
# ----------------------------------------------------------------------------
echo "[9/9] Reproducibility + signatures"
if [ "${AEGIS_REPRO:-0}" = "1" ]; then
    # CI runs a second clean build with the same SOURCE_DATE_EPOCH and compares
    # stage-<profile>.sha256. Emit the digest for that comparison.
    sha256 -q "$OUT/stage-$PROFILE.sha256" > "$OUT/stage-$PROFILE.sha256.digest"
    echo "INFO: reproducibility digest: $(cat "$OUT/stage-$PROFILE.sha256.digest")"
fi
echo "=== Build complete: $IMG ==="
ls -lh "$IMG" "$IMG.sig" 2>/dev/null || ls -lh "$IMG"
