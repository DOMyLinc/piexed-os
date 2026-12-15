# Legacy Ubuntu server recipe and FreeBSD server profile

The current FreeBSD server profile is developed on the
[`freebuff/6909c053aae4909729d75d0c` branch](https://github.com/DOMyLinc/piexed-os/tree/freebuff/6909c053aae4909729d75d0c);
see its [server build guide](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/BUILD.md)
and [cloud notes](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/CLOUD.md).

The `scripts/build-server.sh` in this `main` branch is a **separate legacy
Ubuntu 22.04 recipe**, not the FreeBSD server edition. Its generated image has
not been verified as bootable or safe to deploy.

## Included in the build recipe

The script attempts to install common server and administration packages,
including OpenSSH, Nginx, Apache, MariaDB, PostgreSQL, PHP, Redis, UFW,
fail2ban, and monitoring utilities. Package installation in a recipe does not
mean each service is configured, secured, or appropriate for your workload.

## Important warning for the legacy Ubuntu recipe

**Do not install this build on an internet-facing or production server.** The
current script creates a known `piexed` / `piexed` password and passwordless
sudo, enables SSH with password authentication, listens on all interfaces, and
allows SSH, HTTP, and HTTPS through its firewall configuration. Several
services are enabled at build time. These defaults are unsuitable for a
public-facing host.

## Voluntary support

The server edition is intended to be free with every feature available. The
suggested one-time contribution is $10 USD, but support is optional and any
amount (including $0) is welcome. Payment does not unlock features, purchase a
license, or include support or uptime guarantees. See the
[donation options](../preview/donation.html).

## What is needed before deployment

The project needs a non-interactive, reproducible server image; unique secure
user provisioning; SSH key-based setup with password login disabled by default;
least-privilege service configuration; network exposure documentation;
upgrade and backup testing; and independent security review. Do not treat this
experimental recipe as a supported server product until those release blockers
are resolved.
