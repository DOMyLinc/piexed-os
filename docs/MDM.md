# AEGIS-OS MDM — Android and iOS device management

Version 9.1.0 · v5 · Built and engineered by Piexed Inc Core Engineer.

AEGIS-OS does **not** run iOS apps. It does **not** run Android apps
natively. Android apps run only inside a bhyve Linux VM. What AEGIS-Server does
is **manage** Android and iOS devices through MDM (Mobile Device Management).

- iOS/iPadOS: MicroMDM or NanoMDM + APNs.
- Android: Android Enterprise (DPC) via a managed Google account.
- Both: certificate-based Wi-Fi and VPN profiles, passcode policy, FIDO2 /
  WebAuthn login to AEGIS services, remote wipe.

---

## 1. What works and what does not

| Capability | iOS | Android | Note |
|---|---|---|---|
| Enroll device | Yes (APNs + MDM profile) | Yes (Android Enterprise) | device must trust the MDM. |
| Push Wi-Fi profile | Yes | Yes | WPA2-Enterprise cert. |
| Push VPN profile | Yes | Yes | WireGuard profile. |
| Passcode / encryption policy | Yes | Yes | |
| Remote lock / wipe | Yes | Yes | Requires enrolled + supervised (iOS) / device owner (Android). |
| App management | Yes (VPP) | Yes (managed Play) | AEGIS does not host the app stores. |
| WebAuthn login to Shield | Yes | Yes | browser based. |
| Run iOS apps on AEGIS | **No** | — | impossible. |
| Run Android apps on AEGIS | — | **No** (native) | bhyve VM only. |

---

## 2. iOS setup (MicroMDM)

### 2.1 Requirements

- A public HTTPS hostname for the MDM (`mdm.aegis.example`).
- An Apple Push Notification service (APNs) certificate. Get it from the
  Apple Push Certificates Portal with an MDM vendor CSR.
- A TLS certificate for the MDM server.
- A FreeBSD server or jail.

### 2.2 Install MicroMDM

```sh
pkg install -y micromdm || {
  # Build from source (Go is native on FreeBSD):
  git clone https://github.com/micromdm/micromdm.git /usr/local/src/micromdm
  cd /usr/local/src/micromdm && go build -o /usr/local/bin/micromdm ./cmd/micromdm
}
install -d /usr/local/etc/mdm /var/db/micromdm
install -m 0600 config/mdm/micromdm.env.example /usr/local/etc/aegis-mdm.env
```

Edit `/usr/local/etc/aegis-mdm.env` and fill in the APNs cert/key, TLS cert,
and a strong API key. Real values belong in Vault under `kv/aegis/mdm/*`.

```sh
chmod 0600 /usr/local/etc/aegis-mdm.env
sysrc micromdm_enable=YES
service micromdm start
```

### 2.3 Enroll an iPhone/iPad

1. Open `https://mdm.aegis.example/enroll` in Safari on the device.
2. Install the MDM profile. The device checks in with APNs.
3. Confirm the device in MicroMDM:

```sh
sh scripts/mdm-enroll.sh list
```

4. Push the AEGIS profile (Wi-Fi + VPN + hardening):

```sh
sh scripts/mdm-enroll.sh enroll ios <UDID> config/mdm/aegis-mdm.mobileconfig.template
```

Replace `__SSID__` and `__VPN_PAYLOAD__` first. The profile sets
`PayloadRemovalDisallowed`, so the user cannot remove it. Keep a recovery
path: the MDM can always remove it.

### 2.4 Verify

- Device shows "This device is managed by Piexed Inc".
- Wi-Fi joins `aegis-corp` with a certificate.
- VPN comes up automatically.
- Shield login works with WebAuthn/Passkeys.
- `mdmctl get devices` lists the device.

---

## 3. Android setup (Android Enterprise)

### 3.1 Requirements

- A managed Google account and an Android Enterprise enrollment token.
- A DPC (device policy controller). MicroMDM does not manage Android; use
  Google's Android Management API, or a self-hosted DPC such as Headwind MDM
  running in a bhyve Linux VM.
- The policy file `config/mdm/android-enterprise.json`.

### 3.2 Enroll

1. Create an enterprise and enrollment token in the Android Enterprise
   console (or via the Android Management API).
2. On the device, install the DPC and scan the enrollment QR code.
3. Import the policy:

```sh
sh scripts/mdm-enroll.sh enroll android <SERIAL> config/mdm/android-enterprise.json
```

4. Verify the device is device-owner, passcode policy is active, camera is
   disabled, and the WireGuard VPN is always-on.

### 3.3 Honest limit

Android Enterprise requires Google services. On a de-Googled Android build,
use a self-hosted DPC and test each policy. Do not claim full management
without a check.

---

## 4. Security model

- MDM traffic is TLS 1.3 only. Pin the MDM CA on managed devices.
- The MDM server runs in a jail, with rctl caps and pf rules. Only 443 is
  reachable, and only from the internet through Cloudflare Tunnel or a
  restricted admin network.
- APNs certificate and Android tokens live in Vault. Never commit them.
- Enrollment requires a one-time token, user identity (SSO), and device
  attestation where supported (iOS DeviceCheck, Android Play Integrity).
- Remote wipe is audited: `aegis-core log "mdm wipe <device> by <user>"`.
- MDM cannot read app data on modern iOS/Android without supervision and
  user consent. Say so; do not imply total visibility.

---

## 5. Test matrix (MDM)

| Test | Pass criteria |
|---|---|
| iOS enroll | device appears in `mdm-enroll.sh list` |
| iOS profile push | Wi-Fi + VPN + passcode active |
| iOS wipe | device erases and leaves MDM |
| Android enroll | device is device-owner |
| Android policy | passcode, camera off, VPN on |
| Android wipe | device factory resets |
| Cert expiry | alert 30 days before APNs/TLS expiry |
| Jail isolation | MDM jail cannot read host `/etc/master.passwd` |

These tests need real devices. In this repository they are **not run**. Run
them on a FreeBSD host with test devices and record evidence in
`docs/TEST_MATRIX.md`.
