#!/bin/sh
# Piexed AEGIS OS 9.1.0 -- FreeBSD installer.
#
# This is the real installer. It asks a small number of questions, writes a
# bsdinstall script, and runs bsdinstall on the selected disk. The target gets
# the FreeBSD base, ZFS root, the selected AEGIS profile and the animated boot.
#
# Interactive:   sh installer/aegis-installer.sh
# Answer file:   sh installer/aegis-installer.sh --auto answers/server.env
# Dry run:       sh installer/aegis-installer.sh --auto answers/server.env --dry-run
# Check only:    sh installer/aegis-installer.sh --check
#
# The disk is erased. There is no undo.

set -u

VERSION="9.1.0"
TITLE="Piexed AEGIS OS $VERSION Installer"
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
CONFIG=""
ANSWER=""
DRY_RUN=0
CHECK_ONLY=0
KEEP=0
UI=""
UMASK_SET=""

if command -v bsddialog >/dev/null 2>&1; then
    UI="bsddialog"
elif command -v dialog >/dev/null 2>&1; then
    UI="dialog"
fi

die() {
    printf 'ERROR: %s\n' "$1" >&2
    exit 1
}

say() {
    printf '%s\n' "$1"
}

usage() {
    cat <<EOF
$TITLE

Usage:
  sh installer/aegis-installer.sh                 interactive installer
  sh installer/aegis-installer.sh --auto FILE     read an answer file
  sh installer/aegis-installer.sh --auto FILE --dry-run
  sh installer/aegis-installer.sh --check         check tools and payload only
  sh installer/aegis-installer.sh --auto FILE --dry-run --keep
                                                   keep the generated script
  sh installer/aegis-installer.sh --help

Answer file variables:
  AEGIS_PROFILE=desktop|server|cloud
  AEGIS_DISK=ada0
  AEGIS_HOSTNAME=aegis
  AEGIS_USERNAME=aegis
  AEGIS_PASSWORD_HASH='\$6\$...'   (or AEGIS_ASK_PASSWORD=yes)
  AEGIS_ASK_PASSWORD=yes
  AEGIS_SSH_PUBLIC_KEY='ssh-ed25519 ...'
  AEGIS_SSH_KEY_FILE=/path/to/key.pub
  AEGIS_ENCRYPT=yes|no
  AEGIS_NET_MODE=dhcp|static
  AEGIS_IFACE=em0
  AEGIS_IP=192.0.2.10
  AEGIS_NETMASK=255.255.255.0
  AEGIS_GATEWAY=192.0.2.1
  AEGIS_DNS="1.1.1.1 9.9.9.9"
  AEGIS_TZ=UTC
  AEGIS_SWAP_SIZE=2g
  AEGIS_NO_REBOOT=yes

Cloud means the Server profile plus cloud-init when the package is available.
Android apps are not installed by this OS. Use MDM or a bhyve Linux VM.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --auto) [ "$#" -ge 2 ] || die "--auto needs a file"; ANSWER="$2"; shift 2 ;;
        --dry-run) DRY_RUN=1; shift ;;
        --check) CHECK_ONLY=1; shift ;;
        --keep) KEEP=1; shift ;;
        --output) [ "$#" -ge 2 ] || die "--output needs a file"; CONFIG="$2"; shift 2 ;;
        --help|-h) usage; exit 0 ;;
        *) die "unknown option: $1 (use --help)" ;;
    esac
done

# ---------------------------------------------------------------------------
# UI helpers
# ---------------------------------------------------------------------------

ui_backtitle() {
    if [ "$UI" = "dialog" ]; then
        printf '%s' "--backtitle $TITLE"
    fi
}

ui_msg() {
    title="$1"; text="$2"
    if [ -n "$UI" ]; then
        if [ "$UI" = "dialog" ]; then
            dialog --stdout --backtitle "$TITLE" --title "$title" \
                --msgbox "$text" 16 78
        else
            bsddialog --backtitle "$TITLE" --title "$title" \
                --msgbox "$text" 16 78
        fi
    else
        printf '\n== %s ==\n%s\n\n' "$title" "$text"
        printf 'Press Enter to continue: '
        read -r _ || true
    fi
}

ui_menu() {
    title="$1"; text="$2"; default="$3"; shift 3
    if [ -n "$UI" ]; then
        if [ "$UI" = "dialog" ]; then
            dialog --stdout --backtitle "$TITLE" --title "$title" \
                --default-item "$default" --menu "$text" 18 78 10 "$@"
        else
            bsddialog --backtitle "$TITLE" --title "$title" \
                --default-item "$default" --menu "$text" 18 78 10 "$@"
        fi
        return $?
    fi
    printf '\n== %s ==\n%s\n\n' "$title" "$text"
    while [ "$#" -gt 0 ]; do
        printf '  %s  %s\n' "$1" "$2"
        shift 2
    done
    printf 'Choice [%s]: ' "$default"
    read -r choice || choice=""
    [ -n "$choice" ] || choice="$default"
    printf '%s\n' "$choice"
}

ui_input() {
    title="$1"; text="$2"; default="$3"
    if [ -n "$UI" ]; then
        if [ "$UI" = "dialog" ]; then
            dialog --stdout --backtitle "$TITLE" --title "$title" \
                --inputbox "$text" 12 78 "$default"
        else
            bsddialog --backtitle "$TITLE" --title "$title" \
                --inputbox "$text" 12 78 "$default"
        fi
        return $?
    fi
    printf '\n%s\n' "$text"
    printf 'Value [%s]: ' "$default"
    read -r value || value=""
    [ -n "$value" ] || value="$default"
    printf '%s\n' "$value"
}

ui_password() {
    title="$1"; text="$2"
    if [ -n "$UI" ]; then
        if [ "$UI" = "dialog" ]; then
            dialog --stdout --backtitle "$TITLE" --title "$title" \
                --passwordbox "$text" 10 78
        else
            bsddialog --backtitle "$TITLE" --title "$title" \
                --passwordbox "$text" 10 78
        fi
        return $?
    fi
    printf '\n%s\n' "$text"
    printf 'Password: '
    stty -echo 2>/dev/null || true
    read -r pass || pass=""
    stty echo 2>/dev/null || true
    printf '\n'
    printf '%s\n' "$pass"
}

ui_yesno() {
    title="$1"; text="$2"
    if [ -n "$UI" ]; then
        if [ "$UI" = "dialog" ]; then
            dialog --stdout --backtitle "$TITLE" --title "$title" \
                --yesno "$text" 12 78
        else
            bsddialog --backtitle "$TITLE" --title "$title" \
                --yesno "$text" 12 78
        fi
        return $?
    fi
    printf '\n%s [y/N]: ' "$text"
    read -r answer || answer=""
    case "$answer" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}

# ---------------------------------------------------------------------------
# Validation and discovery
# ---------------------------------------------------------------------------

valid_hostname() {
    printf '%s' "$1" | grep -Eq '^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$'
}

valid_user() {
    printf '%s' "$1" | grep -Eq '^[a-z_][a-z0-9_-]{0,31}$' && [ "$1" != "root" ]
}

valid_ipv4() {
    printf '%s' "$1" | awk -F. '
        NF != 4 { exit 1 }
        { for (i = 1; i <= 4; i++) if ($i !~ /^[0-9]+$/ || $i < 0 || $i > 255) exit 1 }
    '
}

valid_disk() {
    printf '%s' "$1" | grep -Eq '^[A-Za-z0-9]+$'
}

live_disk() {
    if [ "$(uname -s)" != "FreeBSD" ]; then
        return 0
    fi
    rootdev="$(mount -p 2>/dev/null | awk '$2 == "/" { print $1; exit }')"
    case "$rootdev" in
        /dev/cd*) printf 'cd0\n'; return 0 ;;
        /dev/*)
            printf '%s\n' "${rootdev#/dev/}" | sed -E 's/(s[0-9]+[a-z]?|p[0-9]+|[0-9]+)$//'
            return 0
            ;;
    esac
}

detect_iface() {
    iface="$(route -n get default 2>/dev/null | awk '/interface:/{print $2; exit}')"
    if [ -z "$iface" ] && command -v ifconfig >/dev/null 2>&1; then
        iface="$(ifconfig -l 2>/dev/null | tr ' ' '\n' | grep -v '^lo0$' | head -1)"
    fi
    printf '%s\n' "$iface"
}

list_disks() {
    if command -v geom >/dev/null 2>&1; then
        geom disk list 2>/dev/null | awk '
            /^Geom name:/ { name = $3 }
            /^Mediasize:/ { size = $3; gsub(/[()]/, "", size); printf "%s  %s\n", name, size }
        ' | grep -E '^(ada|da|nvd|vtbd|sd)[0-9]+' || true
    fi
}

# ---------------------------------------------------------------------------
# Question flow
# ---------------------------------------------------------------------------

ask_profile() {
    default="${PROFILE:-desktop}"
    while :; do
        PROFILE="$(ui_menu "Choose edition" \
"Choose the edition for this machine.\n\nDesktop: Shield, desktop apps, FIDO2.\nServer: headless, Wazuh, Suricata, jails.\nCloud: Server plus cloud-init, SSH key only." \
            "$default" \
            desktop "Desktop - daily work, Shield GUI" \
            server  "Server - headless, IDS, jails" \
            cloud   "Cloud - server image, cloud-init")" || die "installer cancelled"
        case "$PROFILE" in desktop|server|cloud) break ;; esac
    done
    default="$PROFILE"
}

ask_disk() {
    disks="$(list_disks)"
    [ -n "$disks" ] || die "no install disk found"
    live="$(live_disk || true)"
    default="${DISK:-$(printf '%s\n' "$disks" | awk 'NR==1{print $1}')}"
    ui_msg "Available disks" "$disks

The selected disk will be erased."
    while :; do
        DISK="$(ui_input "Install disk" \
"Enter the disk name only.\nExample: ada0, nvd0, da0, vtbd0.\n\n$disks" "$default")" || die "installer cancelled"
        valid_disk "$DISK" || { ui_msg "Invalid disk" "Use a disk name such as ada0."; continue; }
        if [ -n "$live" ] && [ "$DISK" = "$live" ]; then
            ui_msg "Refused" "The live installer is on $DISK. Choose another disk."
            continue
        fi
        if [ "$(uname -s)" = "FreeBSD" ] && [ ! -e "/dev/$DISK" ]; then
            ui_msg "Not found" "/dev/$DISK does not exist."
            continue
        fi
        break
    done
    default="$DISK"
}

ask_identity() {
    default="${HOSTNAME:-aegis}"
    while :; do
        HOSTNAME="$(ui_input "Computer name" "Hostname for this system." "$default")" || die "installer cancelled"
        valid_hostname "$HOSTNAME" && break
        ui_msg "Invalid hostname" "Use letters, digits and hyphens. Do not start or end with a hyphen."
    done

    default="${USERNAME:-aegis}"
    while :; do
        USERNAME="$(ui_input "Account" "Your administrator account name. Root login stays locked." "$default")" || die "installer cancelled"
        valid_user "$USERNAME" && break
        ui_msg "Invalid user" "Use lower-case letters, digits, underscore or hyphen. Do not use root."
    done

    TZ="${TZ:-UTC}"
    while :; do
        TZ="$(ui_input "Timezone" "Enter a zoneinfo name, for example UTC, Europe/London, Africa/Accra." "$TZ")" || die "installer cancelled"
        if [ "$(uname -s)" != "FreeBSD" ] || [ -f "/usr/share/zoneinfo/$TZ" ]; then
            break
        fi
        ui_msg "Invalid timezone" "No /usr/share/zoneinfo/$TZ on this system."
    done
}

ask_password() {
    if [ -n "${PASSWORD_HASH:-}" ]; then
        return 0
    fi
    while :; do
        pass1="$(ui_password "Password" "Enter the password for $USERNAME. Minimum 8 characters.")" || die "installer cancelled"
        pass2="$(ui_password "Confirm password" "Enter the same password again.")" || die "installer cancelled"
        if [ ${#pass1} -lt 8 ]; then
            ui_msg "Too short" "Use at least 8 characters."
            continue
        fi
        if [ "$pass1" != "$pass2" ]; then
            ui_msg "No match" "The two passwords differ."
            continue
        fi
        PASSWORD_HASH="$(printf '%s' "$pass1" | openssl passwd -6 -stdin 2>/dev/null)" ||
            die "could not hash password (openssl passwd -6)"
        unset pass1 pass2
        return 0
    done
}

ask_network() {
    default="${NET_MODE:-dhcp}"
    NET_MODE="$(ui_menu "Network" "Use automatic DHCP, or enter a static IPv4 address." \
        "$default" dhcp "Automatic (DHCP)" static "Static IPv4")" || die "installer cancelled"

    if [ -z "${IFACE:-}" ]; then
        IFACE="$(detect_iface)"
    fi
    [ -n "$IFACE" ] || IFACE="em0"
    IFACE="$(ui_input "Network interface" \
        "Interface name. Use vtnet0 on many cloud hosts." "$IFACE")" || die "installer cancelled"

    if [ "$NET_MODE" = "static" ]; then
        while :; do
            IP="${IP:-192.0.2.10}"
            IP="$(ui_input "IPv4 address" "Address for $IFACE." "$IP")" || die "installer cancelled"
            valid_ipv4 "$IP" && break
            ui_msg "Invalid address" "Enter a valid IPv4 address."
        done
        NETMASK="${NETMASK:-255.255.255.0}"
        NETMASK="$(ui_input "Netmask" "IPv4 netmask." "$NETMASK")" || die "installer cancelled"
        GATEWAY="${GATEWAY:-192.0.2.1}"
        while :; do
            GATEWAY="$(ui_input "Gateway" "Default gateway." "$GATEWAY")" || die "installer cancelled"
            valid_ipv4 "$GATEWAY" && break
            ui_msg "Invalid gateway" "Enter a valid IPv4 address."
        done
        DNS="${DNS:-1.1.1.1}"
        DNS="$(ui_input "DNS" "Space-separated DNS servers." "$DNS")" || die "installer cancelled"
    fi
}

ask_ssh() {
    if [ -z "${SSH_PUBLIC_KEY:-}" ] && [ -n "${SSH_KEY_FILE:-}" ]; then
        [ -f "$SSH_KEY_FILE" ] || die "SSH key file not found: $SSH_KEY_FILE"
        SSH_PUBLIC_KEY="$(head -1 "$SSH_KEY_FILE")"
    fi

    if [ -z "${SSH_PUBLIC_KEY:-}" ]; then
        if [ "$PROFILE" = "server" ] || [ "$PROFILE" = "cloud" ]; then
            ui_msg "SSH key required" "Server and Cloud installs use key-only SSH.\nHave your public key ready."
        fi
        answer="$(ui_input "SSH public key" \
            "Paste one public key line. Leave empty for Desktop if you do not need SSH." "")" ||
            die "installer cancelled"
        SSH_PUBLIC_KEY="$answer"
    fi

    if [ -n "${SSH_PUBLIC_KEY:-}" ]; then
        key_type="$(printf '%s\n' "$SSH_PUBLIC_KEY" | awk '{print $1}')"
        key_blob="$(printf '%s\n' "$SSH_PUBLIC_KEY" | awk '{print $2}')"
        case "$key_type" in
            ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256|ecdsa-sha2-nistp384|ecdsa-sha2-nistp521) ;;
            *) die "invalid SSH public key type" ;;
        esac
        printf '%s' "$key_blob" | grep -Eq '^[A-Za-z0-9+/]+={0,2}$' ||
            die "invalid SSH public key data"
        SSH_PUBLIC_KEY="$key_type $key_blob"
        SSHD_ENABLE=yes
    else
        SSHD_ENABLE=no
    fi
}

ask_encryption() {
    case "$PROFILE" in
        desktop) default=yes ;;
        *) default="${ENCRYPT:-no}" ;;
    esac
    if ui_yesno "Disk encryption" \
"Encrypt the ZFS root with GELI?\n\nYes is stronger. You must type the passphrase at every boot. bsdinstall will ask for it next."; then
        ENCRYPT=yes
    else
        ENCRYPT=no
    fi
}

interactive() {
    PROFILE="${PROFILE:-desktop}"
    ui_msg "Piexed AEGIS OS $VERSION" \
"Welcome to the Piexed AEGIS OS installer.\n\nThis installs FreeBSD with the AEGIS security core.\nThe disk you choose will be erased.\n\nDesktop, Server and Cloud share one security core."
    ask_profile
    ask_disk
    ask_identity
    ask_password
    ask_network
    ask_ssh
    ask_encryption
    review
    generate_config
    run_install
}

# ---------------------------------------------------------------------------
# Summary and answer file
# ---------------------------------------------------------------------------

review() {
    ui_msg "Ready to install" \
"Edition:     $PROFILE
Disk:        /dev/$DISK (all data erased)
Hostname:    $HOSTNAME
User:        $USERNAME (wheel)
Root:        locked after sudo is installed
SSH:         $SSHD_ENABLE
Encryption:  $ENCRYPT
Network:     $NET_MODE ($IFACE)
Timezone:    $TZ
Boot:        animated Piexed AEGIS OS loader

If encryption is yes, bsdinstall asks for the disk passphrase next." \
        || die "installer cancelled"
    ui_yesno "Erase /dev/$DISK?" \
"Every partition and file on /dev/$DISK will be destroyed.\n\nContinue?" ||
        die "installer cancelled"
}

# ---------------------------------------------------------------------------
# Payload
# ---------------------------------------------------------------------------

build_payload() {
    if [ -n "${AEGIS_PAYLOAD_ARCHIVE:-}" ] && [ -f "$AEGIS_PAYLOAD_ARCHIVE" ]; then
        PAYLOAD="$AEGIS_PAYLOAD_ARCHIVE"
        return 0
    fi
    for candidate in /usr/local/share/aegis-installer/payload.tgz \
        "$ROOT/build/aegis-install-payload.tgz"; do
        if [ -f "$candidate" ]; then
            PAYLOAD="$candidate"
            return 0
        fi
    done

    [ -d "$ROOT/config" ] || die "payload not found; run from the release media or set AEGIS_PAYLOAD_ARCHIVE"
    stage="$(mktemp -d)" || die "mktemp failed"
    mkdir -p "$stage/config" "$stage/scripts" "$stage/bin" "$stage/boot"
    cp -R "$ROOT/config/." "$stage/config/"
    for s in aegis-profile-setup.sh cloudflare-setup.sh; do
        [ -f "$ROOT/scripts/$s" ] && cp "$ROOT/scripts/$s" "$stage/scripts/$s"
    done
    for b in aegis-core aegis-behavior aegis-crypt piexed-fw; do
        if [ -x "$ROOT/src/$b/target/release/$b" ]; then
            cp "$ROOT/src/$b/target/release/$b" "$stage/bin/$b"
        fi
    done
    if [ "$(uname -s)" = "FreeBSD" ] && [ ! -x "$stage/bin/aegis-core" ]; then
        rm -rf "$stage"
        die "AEGIS daemons are not built. Run 'make build-rust' on FreeBSD first."
    fi
    [ -f "$ROOT/branding/boot/local.lua" ] && cp "$ROOT/branding/boot/local.lua" "$stage/boot/local.lua"
    [ -f "$ROOT/branding/boot/loader.conf.aegis" ] && cp "$ROOT/branding/boot/loader.conf.aegis" "$stage/boot/loader.conf.aegis"
    if [ -f "$ROOT/branding/boot/splash.bmp" ]; then
        cp "$ROOT/branding/boot/splash.bmp" "$stage/boot/splash.bmp"
    elif command -v python3 >/dev/null 2>&1 && [ -f "$ROOT/scripts/gen-splash-bmp.py" ]; then
        python3 "$ROOT/scripts/gen-splash-bmp.py" "$stage/boot/splash.bmp" >/dev/null 2>&1 || true
    fi

    PAYLOAD="$(mktemp "${TMPDIR:-/tmp}/aegis-payload.XXXXXX")" || die "mktemp failed"
    tar -czf "$PAYLOAD" -C "$stage" . || die "could not create payload"
    rm -rf "$stage"
}

# ---------------------------------------------------------------------------
# Generate bsdinstall script
# ---------------------------------------------------------------------------

generate_config() {
    valid_user "$USERNAME" || die "invalid username"
    valid_hostname "$HOSTNAME" || die "invalid hostname"
    valid_disk "$DISK" || die "invalid disk"
    [ -n "${PASSWORD_HASH:-}" ] || die "password not set (use AEGIS_ASK_PASSWORD=yes or AEGIS_PASSWORD_HASH)"
    printf '%s' "$PASSWORD_HASH" | grep -Eq '^\$6\$[A-Za-z0-9./$]+$' ||
        die "AEGIS_PASSWORD_HASH must be a SHA-512 crypt hash made by openssl passwd -6"
    case "$NET_MODE" in dhcp|static) ;; *) die "AEGIS_NET_MODE must be dhcp or static" ;; esac
    printf '%s' "$IFACE" | grep -Eq '^[A-Za-z0-9_.]+$' || die "invalid network interface"
    printf '%s' "$TZ" | grep -Eq '^[A-Za-z0-9_+/-]+$' || die "invalid timezone"
    printf '%s' "$DNS" | grep -Eq '^[0-9. ]+$' || die "invalid DNS server list"
    if [ "$NET_MODE" = "static" ]; then
        valid_ipv4 "$IP" || die "AEGIS_IP is not a valid IPv4 address"
        valid_ipv4 "$NETMASK" || die "AEGIS_NETMASK is not a valid IPv4 address"
        valid_ipv4 "$GATEWAY" || die "AEGIS_GATEWAY is not a valid IPv4 address"
        [ -n "$DNS" ] || die "AEGIS_DNS is empty"
    fi
    case "$ENCRYPT" in yes|no) ;; *) die "AEGIS_ENCRYPT must be yes or no" ;; esac
    if [ "$(uname -s)" = "FreeBSD" ]; then
        live="$(live_disk || true)"
        [ -z "$live" ] || [ "$DISK" != "$live" ] || die "refusing to install onto the live media disk $live"
        [ -f "/usr/share/zoneinfo/$TZ" ] || die "unknown timezone: $TZ"
    fi
    if [ "$PROFILE" = "server" ] || [ "$PROFILE" = "cloud" ]; then
        [ "$SSHD_ENABLE" = "yes" ] || die "server and cloud installs need an SSH public key"
    fi

    build_payload

    if [ -z "$CONFIG" ]; then
        CONFIG="$(mktemp "${TMPDIR:-/tmp}/aegis-installerconfig.XXXXXX")" || die "mktemp failed"
    fi
    umask 077
    PROFILE_SETUP="$PROFILE"
    [ "$PROFILE" = "cloud" ] && PROFILE_SETUP="server"
    IFACE="${IFACE:-$(detect_iface)}"
    [ -n "$IFACE" ] || IFACE="em0"
    DNS="${DNS:-1.1.1.1 9.9.9.9}"
    SWAP_SIZE="${SWAP_SIZE:-2g}"
    case "$SWAP_SIZE" in *[!0-9gGmM]*) die "invalid swap size" ;; esac
    CLOUD_MODE=no
    [ "$PROFILE" = "cloud" ] && CLOUD_MODE=yes

    {
        cat <<EOF
# Piexed AEGIS OS $VERSION -- generated by aegis-installer.
# This file is mode 0600 and is removed after a successful install.
export ZFSBOOT_VDEV_TYPE="stripe"
export ZFSBOOT_DISKS="$DISK"
export ZFSBOOT_POOL_NAME="zroot"
export ZFSBOOT_SWAP_SIZE="$SWAP_SIZE"
export ZFSBOOT_SWAP_ENCRYPTION="$( [ "$ENCRYPT" = yes ] && echo YES || echo NO )"
export ZFSBOOT_GELI_ENCRYPTION="$( [ "$ENCRYPT" = yes ] && echo YES || echo NO )"
export nonInteractive="YES"
DISTRIBUTIONS="kernel.txz base.txz"

#!/bin/sh
# Post-install script. Runs inside the new system.
set -u
PATH=/sbin:/bin:/usr/sbin:/usr/bin:/usr/local/sbin:/usr/local/bin
export PATH

VERSION="$VERSION"
PROFILE="$PROFILE"
PROFILE_SETUP="$PROFILE_SETUP"
HOSTNAME="$HOSTNAME"
USERNAME="$USERNAME"
DISK="$DISK"
ENCRYPT="$ENCRYPT"
USER_HASH='$PASSWORD_HASH'
SSHD_ENABLE="$SSHD_ENABLE"
SSH_PUBLIC_KEY="$SSH_PUBLIC_KEY"
NET_MODE="$NET_MODE"
IFACE="$IFACE"
IP="$IP"
NETMASK="$NETMASK"
GATEWAY="$GATEWAY"
DNS="$DNS"
TZ="$TZ"
CLOUD_MODE="$CLOUD_MODE"

die() { echo "AEGIS install error: \$1" >&2; exit 1; }

# Decode the reviewed AEGIS payload from this script.
cat > /tmp/aegis-payload.b64 <<'AEGIS_PAYLOAD_9_1_0_END'
EOF
        openssl base64 -in "$PAYLOAD"
        cat <<'AEGIS_POST_END'
AEGIS_PAYLOAD_9_1_0_END
openssl base64 -d -in /tmp/aegis-payload.b64 -out /tmp/aegis-payload.tgz ||
    die "could not decode payload"
rm -f /tmp/aegis-payload.b64
mkdir -p /usr/local/share/aegis
tar -xzf /tmp/aegis-payload.tgz -C /usr/local/share/aegis ||
    die "could not extract payload"
rm -f /tmp/aegis-payload.tgz

# Identity and boot configuration.
sysrc hostname="$HOSTNAME"
tzsetup -s "$TZ" >/dev/null 2>&1 || true

if ! pw usershow -n "$USERNAME" >/dev/null 2>&1; then
    pw useradd -n "$USERNAME" -m -s /bin/sh -G wheel -c "Piexed AEGIS administrator" ||
        die "could not create user $USERNAME"
fi
printf '%s\n' "$USER_HASH" | pw usermod -n "$USERNAME" -H 0 ||
    die "could not set user password"
printf '%s\n' "$USER_HASH" | pw usermod -n root -H 0 ||
    die "could not set root password"

# Network for the installed system. Package installs run in the chroot, so
# make sure DNS resolves even before the first DHCP lease on the target.
case "$NET_MODE" in
    dhcp)
        sysrc "ifconfig_${IFACE}=DHCP"
        if [ ! -s /etc/resolv.conf ]; then
            printf 'nameserver %s\n' $DNS > /etc/resolv.conf
        fi
        ;;
    static)
        sysrc "ifconfig_${IFACE}=inet $IP netmask $NETMASK"
        sysrc defaultrouter="$GATEWAY"
        printf 'nameserver %s\n' $DNS > /etc/resolv.conf
        ;;
esac

# SSH is key-only when enabled. Desktop can leave it off.
if [ "$SSHD_ENABLE" = "yes" ]; then
    sysrc sshd_enable=YES
    install -d -m 0700 "/home/$USERNAME/.ssh"
    printf '%s\n' "$SSH_PUBLIC_KEY" > "/home/$USERNAME/.ssh/authorized_keys"
    chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/.ssh"
    chmod 0600 "/home/$USERNAME/.ssh/authorized_keys"
    sed -i '' 's/^[#[:space:]]*PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
    sed -i '' 's/^[#[:space:]]*PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
    grep -q '^PasswordAuthentication no' /etc/ssh/sshd_config ||
        printf '\nPasswordAuthentication no\n' >> /etc/ssh/sshd_config
    grep -q '^PermitRootLogin no' /etc/ssh/sshd_config ||
        printf 'PermitRootLogin no\n' >> /etc/ssh/sshd_config
else
    sysrc sshd_enable=NO
fi

# Bootstrap pkg so sudo and the profile can install. Root is locked only after
# sudo works; if the network is down, root still has the chosen password.
ASSUME_ALWAYS_YES=YES pkg bootstrap -f >/dev/null 2>&1 || true
if pkg install -y sudo ca_root_nss >/dev/null 2>&1; then
    install -d -m 0750 /usr/local/etc/sudoers.d
    printf '%%wheel ALL=(ALL:ALL) ALL\n' > /usr/local/etc/sudoers.d/10-aegis
    chmod 0440 /usr/local/etc/sudoers.d/10-aegis
    pw lock root
fi
sysrc ntpd_enable=YES
sysrc ntpd_sync_on_start=YES

# Apply the selected AEGIS profile. Configs and binaries come from the payload.
if [ -x /usr/local/share/aegis/scripts/aegis-profile-setup.sh ]; then
    sh /usr/local/share/aegis/scripts/aegis-profile-setup.sh "$PROFILE_SETUP" ||
        die "AEGIS profile setup failed"
else
    die "AEGIS profile setup script missing from payload"
fi

# Cloud edition: install cloud-init when the package is available. The AWS
# Terraform path uses the official cloud-init AMI and does not depend on this.
if [ "$CLOUD_MODE" = "yes" ]; then
    for p in py312-cloud-init py311-cloud-init cloud-init; do
        if pkg install -y "$p" >/dev/null 2>&1; then
            sysrc cloudinit_enable=YES 2>/dev/null || true
            break
        fi
    done
fi

# Animated loader + static splash. If the splash is missing, disable the
# bitmap path rather than leave a broken reference.
install -d -m 0755 /boot/lua /boot/loader.conf.d
if [ -f /usr/local/share/aegis/boot/local.lua ]; then
    install -m 0644 /usr/local/share/aegis/boot/local.lua /boot/lua/local.lua
fi
if [ -f /usr/local/share/aegis/boot/loader.conf.aegis ]; then
    install -m 0644 /usr/local/share/aegis/boot/loader.conf.aegis \
        /boot/loader.conf.d/90-aegis.conf
fi
if [ -f /usr/local/share/aegis/boot/splash.bmp ]; then
    install -m 0644 /usr/local/share/aegis/boot/splash.bmp /boot/splash.bmp
else
    sed -i '' 's/^splash_bmp_load=.*/splash_bmp_load="NO"/' /boot/loader.conf.d/90-aegis.conf 2>/dev/null || true
    sed -i '' 's/^bitmap_load=.*/bitmap_load="NO"/' /boot/loader.conf.d/90-aegis.conf 2>/dev/null || true
fi

install -d -m 0755 /etc/aegis
{
    echo "profile=$PROFILE"
    echo "version=9.1.0"
    echo "installed_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "disk=$DISK"
    echo "encrypted=$ENCRYPT"
} > /etc/aegis/install.conf
chmod 0644 /etc/aegis/install.conf

# The work is done. Remove the temporary answer script contents on the target.
rm -f /tmp/installscript

echo
echo "Piexed AEGIS OS $VERSION installed on $DISK."
echo "Profile: $PROFILE"
echo "User: $USERNAME"
echo "SSH: $SSHD_ENABLE"
echo "Encryption: $ENCRYPT"
echo "Reboot when ready."
AEGIS_POST_END
    } > "$CONFIG"
    chmod 0600 "$CONFIG"
    trap 'if [ "$KEEP" -eq 0 ]; then rm -f "$CONFIG" "${PAYLOAD:-}" 2>/dev/null || true; fi' EXIT
}

run_install() {
    say "Generated installer script: $CONFIG"
    if [ "$DRY_RUN" -eq 1 ]; then
        say "DRY RUN: bsdinstall was not started."
        say "Review: sh -n \"$CONFIG\" is not enough because it runs in bsdinstall."
        say "No disk was changed."
        return 0
    fi
    [ "$(uname -s)" = "FreeBSD" ] || die "the real installer must run on FreeBSD"
    [ "$(id -u)" -eq 0 ] || die "run the installer as root"
    command -v bsdinstall >/dev/null 2>&1 || die "bsdinstall not found"
    say "Starting bsdinstall. The disk /dev/$DISK will be erased."
    bsdinstall script "$CONFIG" || die "bsdinstall failed; read /tmp/bsdinstall_log and /var/log/bsdinstall_log"
    rm -f "$CONFIG"
    if [ "${NO_REBOOT:-no}" = "yes" ]; then
        say "Install complete. Reboot manually."
        return 0
    fi
    if [ -n "$UI" ] && ui_yesno "Install complete" "Piexed AEGIS OS $VERSION is installed.\n\nReboot now?"; then
        reboot
    else
        say "Install complete. Run 'reboot' when ready."
    fi
}

check_environment() {
    [ "$(uname -s)" = "FreeBSD" ] || say "INFO: not FreeBSD; only --check/--dry-run work here"
    command -v bsdinstall >/dev/null 2>&1 || say "INFO: bsdinstall not found (real install needs it)"
    command -v openssl >/dev/null 2>&1 || die "openssl not found"
    command -v tar >/dev/null 2>&1 || die "tar not found"
    [ -n "$UI" ] && say "UI: $UI" || say "UI: text fallback"
    for f in "$ROOT/branding/boot/local.lua" "$ROOT/branding/boot/loader.conf.aegis"; do
        [ -f "$f" ] || die "missing $f"
    done
    [ -d "$ROOT/config" ] || die "missing config directory"
    [ -f "$ROOT/scripts/aegis-profile-setup.sh" ] || die "missing profile setup script"
    say "Payload source: present"
    say "Boot animation: present"
}

load_answers() {
    [ -f "$ANSWER" ] || die "answer file not found: $ANSWER"
    [ "$(id -u)" -eq 0 ] || [ -r "$ANSWER" ] || die "answer file is not readable"
    . "$ANSWER"

    PROFILE="${AEGIS_PROFILE:-desktop}"
    DISK="${AEGIS_DISK:-ada0}"
    HOSTNAME="${AEGIS_HOSTNAME:-aegis}"
    USERNAME="${AEGIS_USERNAME:-aegis}"
    PASSWORD_HASH="${AEGIS_PASSWORD_HASH:-}"
    ASK_PASSWORD="${AEGIS_ASK_PASSWORD:-no}"
    SSH_PUBLIC_KEY="${AEGIS_SSH_PUBLIC_KEY:-}"
    SSH_KEY_FILE="${AEGIS_SSH_KEY_FILE:-}"
    ENCRYPT="${AEGIS_ENCRYPT:-no}"
    NET_MODE="${AEGIS_NET_MODE:-dhcp}"
    IFACE="${AEGIS_IFACE:-}"
    IP="${AEGIS_IP:-}"
    NETMASK="${AEGIS_NETMASK:-255.255.255.0}"
    GATEWAY="${AEGIS_GATEWAY:-}"
    DNS="${AEGIS_DNS:-1.1.1.1 9.9.9.9}"
    TZ="${AEGIS_TZ:-UTC}"
    SWAP_SIZE="${AEGIS_SWAP_SIZE:-2g}"
    NO_REBOOT="${AEGIS_NO_REBOOT:-yes}"
    SSHD_ENABLE=no
    [ -n "$SSH_PUBLIC_KEY" ] || [ -n "$SSH_KEY_FILE" ] && SSHD_ENABLE=yes

    case "$PROFILE" in desktop|server|cloud) ;; *) die "AEGIS_PROFILE must be desktop, server or cloud" ;; esac
    if [ "$ASK_PASSWORD" = "yes" ] && [ -z "$PASSWORD_HASH" ]; then
        [ -t 0 ] || die "AEGIS_ASK_PASSWORD=yes needs a terminal, or set AEGIS_PASSWORD_HASH"
        ask_password
    fi
    if [ -z "${SSH_PUBLIC_KEY:-}" ] && [ -n "${SSH_KEY_FILE:-}" ]; then
        [ -f "$SSH_KEY_FILE" ] || die "SSH key file not found: $SSH_KEY_FILE"
        SSH_PUBLIC_KEY="$(head -1 "$SSH_KEY_FILE")"
    fi
    if [ -n "${SSH_PUBLIC_KEY:-}" ]; then
        key_type="$(printf '%s\n' "$SSH_PUBLIC_KEY" | awk '{print $1}')"
        key_blob="$(printf '%s\n' "$SSH_PUBLIC_KEY" | awk '{print $2}')"
        case "$key_type" in
            ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256|ecdsa-sha2-nistp384|ecdsa-sha2-nistp521) ;;
            *) die "invalid SSH public key type" ;;
        esac
        printf '%s' "$key_blob" | grep -Eq '^[A-Za-z0-9+/]+={0,2}$' ||
            die "invalid SSH public key data"
        SSH_PUBLIC_KEY="$key_type $key_blob"
        SSHD_ENABLE=yes
    fi
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

if [ "$CHECK_ONLY" -eq 1 ]; then
    check_environment
    exit 0
fi

if [ -n "$ANSWER" ]; then
    load_answers
    if [ "$PROFILE" != "desktop" ] && [ "$SSHD_ENABLE" != "yes" ]; then
        die "Server/Cloud need AEGIS_SSH_PUBLIC_KEY"
    fi
    generate_config
    run_install
else
    interactive
fi
