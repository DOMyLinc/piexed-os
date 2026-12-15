#!/usr/bin/env bash
set -euo pipefail

readonly ubuntu_release="jammy"
readonly architecture="amd64"

if [[ $# -lt 1 || $# -gt 2 || ! "$1" =~ ^[0-9A-Za-z][0-9A-Za-z.+_-]{0,63}$ ]]; then
    echo "Usage: sudo $0 VERSION [desktop|server]" >&2
    exit 2
fi

if [[ "$EUID" -ne 0 ]]; then
    echo "Run this script as root (for example: sudo $0 1.2.0 desktop)." >&2
    exit 1
fi

readonly version="$1"
readonly edition="${2:-desktop}"
case "$edition" in
    desktop|server) ;;
    *)
        echo "Edition must be desktop or server." >&2
        exit 2
        ;;
esac
readonly codename="${edition^} Edition"
readonly hostname="piexed-${edition}"
readonly build_root="$(mktemp -d "${TMPDIR:-/tmp}/piexed-build.XXXXXXXX")"
readonly rootfs="$build_root/rootfs"
readonly iso_root="$build_root/iso"
readonly output_dir="${OUTPUT_DIR:-$PWD/dist}"

cleanup() {
    for path in "$rootfs/dev" "$rootfs/proc" "$rootfs/sys"; do
        if mountpoint -q "$path"; then
            umount -R "$path"
        fi
    done
    rm -rf "$build_root"
}
trap cleanup EXIT

mkdir -p "$rootfs" "$iso_root/.disk" "$iso_root/casper" "$iso_root/boot/grub" "$output_dir"

debootstrap \
    --arch="$architecture" \
    --variant=minbase \
    --components=main,restricted,universe,multiverse \
    "$ubuntu_release" "$rootfs" \
    http://archive.ubuntu.com/ubuntu/

cp --remove-destination /etc/resolv.conf "$rootfs/etc/resolv.conf"
cat > "$rootfs/etc/apt/sources.list" <<'EOF'
deb http://archive.ubuntu.com/ubuntu jammy main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-updates main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-security main restricted universe multiverse
EOF

mount --bind /dev "$rootfs/dev"
mount --bind /dev/pts "$rootfs/dev/pts"
mount -t proc proc "$rootfs/proc"
mount -t sysfs sysfs "$rootfs/sys"

chroot "$rootfs" /usr/bin/env DEBIAN_FRONTEND=noninteractive apt-get update
common_packages=(
    ca-certificates
    casper
    locales
    network-manager
    sudo
    systemd-sysv
    ubiquity
    ubuntu-standard
    linux-generic
)
desktop_packages=(
    arc-theme
    fonts-ubuntu
    gparted
    lightdm
    lightdm-gtk-greeter
    papirus-icon-theme
    ubiquity-frontend-gtk
    xfce4
    xfce4-goodies
)
server_packages=(
    fail2ban
    htop
    mariadb-server
    nginx
    openssh-server
    postgresql
    tmux
    ufw
)
edition_packages=("${desktop_packages[@]}")
if [[ "$edition" == server ]]; then
    edition_packages+=("${server_packages[@]}")
fi
chroot "$rootfs" /usr/bin/env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    "${common_packages[@]}" "${edition_packages[@]}"

chroot "$rootfs" /usr/sbin/locale-gen en_US.UTF-8
chroot "$rootfs" /usr/sbin/update-initramfs -u -k all

if [[ "$edition" == server ]]; then
    sed -i 's/^IPV6=.*/IPV6=yes/' "$rootfs/etc/default/ufw"
    sed -i 's/^DEFAULT_INPUT_POLICY=.*/DEFAULT_INPUT_POLICY="DROP"/' "$rootfs/etc/default/ufw"
    sed -i 's/^ENABLED=.*/ENABLED=yes/' "$rootfs/etc/ufw/ufw.conf"
fi

printf '%s\n' "$hostname" > "$rootfs/etc/hostname"
printf '127.0.0.1 localhost\n127.0.1.1 %s\n' "$hostname" > "$rootfs/etc/hosts"
printf 'PIEXED_VERSION="%s"\nPIEXED_CODENAME="%s"\n' "$version" "$codename" > "$rootfs/etc/piexed-version"
mkdir -p "$rootfs/etc/lightdm" "$rootfs/etc/xdg/xfce4/xfconf/xfce-perchannel-xml"
cat > "$rootfs/etc/lightdm/lightdm-gtk-greeter.conf" <<'EOF'
[greeter]
background = #1A1A2E
theme-name = Arc-Dark
icon-theme-name = Papirus-Dark
font-name = Ubuntu 12
EOF
cat > "$rootfs/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Arc-Dark"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
  </property>
</channel>
EOF
cat > "$rootfs/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="theme" type="string" value="Arc-Dark"/>
  <property name="title_alignment" type="string" value="center"/>
</channel>
EOF
mkdir -p "$rootfs/usr/share/applications"
cat > "$rootfs/usr/share/applications/piexed-installer.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Install Piẻxed OS
Comment=Install Piẻxed OS on this computer
Exec=ubiquity gtk_ui
Icon=system-software-install
Terminal=false
Categories=System;
EOF

chroot "$rootfs" /usr/bin/env DEBIAN_FRONTEND=noninteractive apt-get clean
rm -rf "$rootfs/var/lib/apt/lists/"* "$rootfs/tmp/"* "$rootfs/var/tmp/"*
rm -f "$rootfs/etc/machine-id" "$rootfs/var/lib/dbus/machine-id"
find "$rootfs/etc/ssh" -maxdepth 1 -name 'ssh_host_*' -delete 2>/dev/null || true
printf '0\n' > "$iso_root/casper/filesystem.size"
chroot "$rootfs" dpkg-query -W -f='${binary:Package} ${Version}\n' > "$iso_root/casper/filesystem.manifest"

for path in "$rootfs/dev" "$rootfs/proc" "$rootfs/sys"; do
    if mountpoint -q "$path"; then
        umount -R "$path"
    fi
done

du -sx --block-size=1 "$rootfs" | cut -f1 > "$iso_root/casper/filesystem.size"
mksquashfs "$rootfs" "$iso_root/casper/filesystem.squashfs" -noappend -comp xz -b 1M -e 'dev/*' 'proc/*' 'sys/*' 'run/*' 'tmp/*'

kernel="$(find "$rootfs/boot" -maxdepth 1 -type f -name 'vmlinuz-*' -printf '%f\n' | sort -V | tail -n1)"
initrd="$(find "$rootfs/boot" -maxdepth 1 -type f -name 'initrd.img-*' -printf '%f\n' | sort -V | tail -n1)"
if [[ -z "$kernel" || -z "$initrd" ]]; then
    echo "No Linux kernel or initramfs was found in the build root." >&2
    exit 1
fi
cp "$rootfs/boot/$kernel" "$iso_root/casper/vmlinuz"
cp "$rootfs/boot/$initrd" "$iso_root/casper/initrd"
printf 'Piẻxed OS %s - Ubuntu 22.04 LTS\n' "$version" > "$iso_root/.disk/info"
printf 'live\\n' > "$iso_root/.disk/cd_type"

cat > "$iso_root/boot/grub/grub.cfg" <<EOF
set default=0
set timeout=10

menuentry "Try or Install Piẻxed OS ${codename}" {
    linux /casper/vmlinuz boot=casper quiet splash ---
    initrd /casper/initrd
}

menuentry "Try or Install Piẻxed OS ${codename} (safe graphics)" {
    linux /casper/vmlinuz boot=casper nomodeset ---
    initrd /casper/initrd
}
EOF

iso="$output_dir/piexed-os-${version}-${edition}-${architecture}.iso"
grub-mkrescue -o "$iso" "$iso_root" -- -volid "PIEXED_${edition^^}"
if [[ ! -s "$iso" ]]; then
    echo "ISO creation failed: $iso" >&2
    exit 1
fi
if [[ -n "${SUDO_UID:-}" && -n "${SUDO_GID:-}" ]]; then
    chown "$SUDO_UID:$SUDO_GID" "$output_dir" "$iso"
fi
printf 'Built %s (%s bytes)\n' "$iso" "$(stat -c '%s' "$iso")"
