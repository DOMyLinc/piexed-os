# Build script notes

The scripts in this directory are experimental and perform privileged system
changes. They currently target Ubuntu 22.04 Linux on amd64; they do not build a
FreeBSD system.

Before attempting a build, use the repository's
[step-by-step project guide](../docs/README.md) and read the
[security review](../docs/SECURITY.md). Build only in a disposable Ubuntu VM.
The current workflow has not produced a verified, bootable installer image.

Do not run the included installer, hardening scripts, or server image on a
production machine. Known issues include default credentials, passwordless
sudo, automatic login, enabled SSH, destructive disk operations, and fixed
`/dev/sda` assumptions. See [server edition notes](../docs/SERVER.md) before
reviewing `build-server.sh`.
