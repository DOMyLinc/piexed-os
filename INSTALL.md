# Installation status

**There is no independently verified installer image at this time.** The
FreeBSD installer and profile build are under development on the
[`freebuff/6909c053aae4909729d75d0c` branch](https://github.com/DOMyLinc/piexed-os/tree/freebuff/6909c053aae4909729d75d0c).
The latest end-to-end workflow has not completed successfully. Sample security
evidence is illustrative, not proof of a real hardware installation.

The default `main` branch still contains a legacy Ubuntu installer. Do not
mistake it for the FreeBSD installer or use it to install the FreeBSD system.

Do not flash generated artifacts to USB, select a real disk in the experimental
installer, or use these scripts on a machine that contains data you need. The
installer uses destructive disk commands, includes hard-coded `/dev/sda`
references, and has not been validated with its advertised partitioning and
encryption options. Build recipes also contain known default credentials.

## Safe project exploration

1. For FreeBSD development, follow the branch's
   [FreeBSD build guide](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/BUILD.md)
   on a disposable FreeBSD host or VM.
2. Take a snapshot before cloning or building.
3. Read the FreeBSD branch's [limits](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/LIMITS.md)
   and [installer notes](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/INSTALLER.md).
4. Do not connect the VM to a public or bridged network.
5. Only test an image in a disposable VM after a maintainer verifies that it
   boots; use a throwaway virtual disk with no data to preserve.

The FreeBSD branch contains an installer guide, but a fully validated,
production-ready installation path has not yet been established. Do not treat
any `.iso` artifact as installable or production-ready until real boot/install
evidence is published.
