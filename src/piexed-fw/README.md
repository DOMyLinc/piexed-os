# piexed-fw

Enterprise firewall daemon for Piexed OS. Default-deny inbound, interface zones,
per-service rate limits, IPv4 reputation blocklist, atomic nftables application,
append-only audit log, local control socket.

Zero Rust dependencies. One external program: `nft` (Linux). On FreeBSD the backend must target `pf`; see the note below.

## Build and test

```bash
cargo build --release        # target/release/piexed-fw
cargo test                   # policy parser, compiler, decisions, rate limits
```

## Check a policy without root

```bash
./target/release/piexed-fw --config config/piexed-fw.conf --check
```

Print the compiled ruleset, change nothing.

## Run

```bash
sudo ./target/release/piexed-fw --config /etc/piexed/fw.conf
```

`--dry-run` writes the ruleset to a temp file and prints it, without loading it.
Use it to test policy on a live machine.

The shipped systemd unit is `packages/piexed-firewall/piexed-fw.service`.

## Policy language

One directive per line. `#` starts a comment. A policy file cannot execute code.

```
zone local iface lo     trust 100 policy accept
zone lan   iface enp3s0 trust 90  policy drop
zone wan   iface wlp2s0 trust 10  policy drop

allow lan 22/tcp rate 6/m
allow wan 443/tcp
ping wan
block 185.220.101.0/24

backend nftables
log /var/log/piexed/fw.jsonl
socket /run/piexed/fw.sock
log-drops on
```

- A rule is `allow <zone> <port>/<tcp|udp|icmp> [rate <n>/<s|m|h>]`.
- `ping <zone>` allows ICMP echo with a 5/second limit.
- Zone policy applies only to traffic that no rule allows.
- Zones with trust 80 or higher may forward to each other. Nothing else forwards.
- Interface and zone names are validated, so policy cannot inject nftables syntax.

## Control socket

Unix socket, mode 0660, no TCP listener. Commands: `status`, `reload`,
`block <cidr>`, `unblock <cidr>`, `panic`, `unpanic`,
`check <zone> <tcp|udp|icmp> <port> <ipv4>`, `help`, `quit`.

```bash
piexed-fw-ctl status
piexed-fw-ctl check wan tcp 22 203.0.113.5
piexed-fw-ctl panic
```

`check` runs the same decision code the unit tests cover, including rate limits.

## FreeBSD note

Piexed OS 9.0.1 is based on FreeBSD 14-STABLE. FreeBSD uses `pf`, not nftables.
The daemon now supports a `pf` backend: set `backend pf` in the policy. The same
compiler decision logic drives both backends. Use `backend nftables` on Linux
compat, `backend pf` on FreeBSD.

## What this starter does not do yet

These are deliberate gaps, tracked in `docs/ROADMAP.md`:

1. **Peer identity on the control socket.** Access control is file permissions and
   group membership. Phase 1 adds `SO_PEERCRED` checks and signed admin sessions.
2. **IPv6 blocklist.** Only IPv4 CIDRs are parsed. IPv6 needs a separate nftables
   set with 128-bit keys; the compiler will not silently ignore it.
3. **Egress policy.** The output chain collects counters but accepts everything.
   Egress allowlists are a Phase 1 profile.
4. **Policy persistence of runtime changes.** `block` and `panic` live in memory.
   `panic` resets on restart by design; persistent blocks belong in the policy file.
5. **Feed ingestion.** Nothing downloads threat feeds. Phase 1 adds a signed,
   rate-limited updater. An unsigned feed would be a remote code path into the
   firewall, so it is not in the starter.

## Safety notes

- Test with `--check` and `--dry-run` before a live load. A wrong ruleset can lock
  you out of SSH. Keep a local console or serial access.
- `nft -f` replaces the whole `inet piexed_fw` table. Do not put unrelated rules
  in that table.
- Requires nftables 0.9 or newer (meters, `inet` family, interval sets).

## Titanium-grade features (Cloudflare-style at L3/L4)

- Default deny on all interfaces.
- Per-source rate limits (token bucket) and connection tracking.
- Stealth-scan detection: NULL, XMAS, FIN, SYN+FIN, fragmented packets.
- Fragment reassembly (`scrub`).
- Reputation blocklists as interval sets / pf tables (atomic update).
- Panic mode: one command closes all ingress.
- Append-only audit log with hash chain.
