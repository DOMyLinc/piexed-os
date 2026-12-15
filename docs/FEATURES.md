# Piexed OS - Feature Inventory

Piexed AEGIS 9.1.0 (Apple flavour) on FreeBSD 14-STABLE. Privacy-first, no telemetry.

## Core (1-20)
1. FreeBSD 14-STABLE kernel base
2. Piexed patch set (auto-patch)
3. Titanium-grade pf firewall (piexed-fw)
4. Stealth scan defence (NULL/XMAS/FIN/SYN+FIN)
5. Default-deny inbound policy
6. Zone-based forwarding (trust >= 80)
7. Atomic policy transaction (nftables/pf)
8. Rate limiting (SSH 6/min)
9. Blocklist with TTL
10. Panic mode (lockdown)
11. Audit log (JSONL, append-only)
12. Unix socket control (piexed-fw-ctl)
13. Auto-update (pkg/freebsd-update)
14. Kernel auto-patch (piexed-kpatch)
15. rc.d service scripts
16. Hardened service units
17. No telemetry, no tracking
18. Open source (BSD-2 / GPL-3)
19. Privacy-first defaults
20. Encrypted volumes (GELI)

## Desktop (21-40)
21. Mac-like desktop shell
22. Animated boot splash
23. Lock screen
24. Menu bar
25. Dock with magnification
26. Spotlight (global search)
27. Command palette (piexed-cmd)
28. Control Center
29. Notification Center
30. Context menu
31. Window manager (drag/min/max/close)
32. Finder (file manager)
33. Launchpad
34. Dark mode
35. Wallpaper picker
36. Multi-workspace ready
37. Accessibility options
38. Reduced-motion support
39. HiDPI support
40. Keyboard shortcuts

## Apps (41-70)
41. Piexed Store (pkg-based)
42. Terminal (SSH client)
43. Settings (all panels)
44. System Monitor
45. Safari (browser)
46. Notes
47. Music
48. Piexed AI assistant
49. Software Update
50. Trash
51. Calculator
52. Calendar
53. Photos
54. Mail
55. Maps
56. Weather
57. Clock
58. Contacts
59. Reminders
60. Voice Memos
61. Preview (files)
62. TextEdit
63. Console (logs)
64. Disk Utility
65. Activity Monitor
66. System Information
67. Network Utility
68. Archive Utility
69. Font Book
70. Color Picker

## Development (71-95)
71. Rust toolchain
72. C/C++ (clang/gcc)
73. Go
74. Python 3
75. Ruby
76. PHP
77. Node.js
78. Java
79. Lua
80. Julia
81. Scala
82. Kotlin
83. Swift
84. Zig
85. Nim
86. Crystal
87. Dart/Flutter
88. Git
89. Linux containers in a bhyve guest (Docker/Podman are not native)
90. QEMU/KVM
91. VS Code
92. Neovim
93. PostgreSQL
94. MySQL/MariaDB
95. Redis

## Server and industrial (96-120)
96. Apache httpd
97. Nginx
98. Caddy
99. PHP-FPM
100. Node server
101. Mosquitto (MQTT)
102. Node-RED
103. InfluxDB
104. Grafana
105. SSH server
106. SFTP
107. FTP
108. DNS (unbound)
109. DHCP
110. NTP
111. SNMP
112. Syslog
113. SMART monitoring
114. RAID (ZFS)
115. NFS/SMB
116. VPN (WireGuard/OpenVPN)
117. Load balancer
118. Reverse proxy
119. Jails + bhyve (no native Kubernetes)
120. High availability

## Compatibility (121-130)
121. Wine (Windows apps)
122. Waydroid (Android apps)
123. Linuxulator (Linux binaries)
124. Darling (macOS apps, best-effort)
125. Mono/.NET
126. Java runtime
127. WebAssembly runtime
128. Emulation (QEMU)
129. Cross-compilation
130. Foreign ABI support

## Security (131-145)
131. pf firewall
132. fail2ban
133. GELI encryption
134. Secure boot (UEFI)
135. App sandboxing
136. Permission model
137. Code signing
138. Audit logging
139. Intrusion detection
140. Port scan detection
141. DDoS mitigation
142. Rate limiting
143. Geo-blocking (optional)
144. DNS filtering
145. Malware scanning

## Multimedia and gaming (146-160)
146. FFmpeg
147. VLC
148. MPV
149. OBS Studio
150. GIMP
151. Inkscape
152. Blender
153. Audacity
154. Steam
155. Wine gaming
156. Lutris
157. GameMode
158. MangoHud
159. 3D acceleration
160. Audio (PulseAudio/PipeWire)

## Networking (161-175)
161. Wi-Fi management
162. Bluetooth
163. Ethernet
164. VLAN
165. Bonding
166. Bridging
167. QoS
168. Traffic shaping
169. Captive portal
170. Hotspot
171. VPN client
172. Proxy support
173. SOCKS
174. Wake-on-LAN
175. Network diagnostics

## System (176-190)
176. ZFS filesystem
177. UFS support
178. Package manager (pkg)
179. Ports collection
180. Service manager (rc.d)
181. Cron scheduling
182. Log rotation
183. Backup tools
184. Disk quotas
185. User management
186. Group management
187. Permission bits
188. ACLs
189. Resource limits
190. cgroups (Linux compat)

## Backdoor defense (201-205)
201. AEGIS Override Engine (informed, scoped, time-boxed, reversible)
202. AEGIS Assume-Breach Mode (Capsicum compartments, TPM attestation, tripwires, SIEM export)
203. AEGIS Audited Root (dual-approval, WORM log, separation of duties, canary admins)
204. AEGIS Attest (measured boot, PCR compare, firmware sig verify, safe mode)
205. AEGIS Code Integrity (Rust forbid(unsafe), fuzzing gate, static gate, cargo-vet)

## Security tools (206-240)
206. YARA-X malware signatures
207. ClamAV antivirus
208. rkhunter / chkrootkit rootkit detection
209. AIDE file integrity
210. Wazuh HIDS/SIEM/EDR
211. osquery endpoint visibility
212. Lynis hardening audit
213. Volatility 3 (incident response)
214. Suricata IDS/IPS
215. Zeek network monitor
216. CrowdSec collaborative auto-ban
217. fail2ban auto-ban
218. ntopng traffic monitoring
219. tshark packet analysis
220. Unbound DNS-over-HTTPS/TLS
221. Nmap defensive scanning
222. Nuclei vuln scanner
223. OpenVAS (server only)
224. LibreSSL/OpenSSL
225. libsodium
226. Ring / RustCrypto
227. age file encryption
228. GnuPG
229. HashiCorp Vault (server)
230. SOPS
231. Sigstore/cosign
232. PAM
233. FIDO2/libfido2
234. YubiKey tools
235. Authelia/Keycloak/FreeIPA/OpenLDAP (server)
236. rsyslog / Fluent Bit
237. Elastic/Graylog (server only)
238. cargo-audit/cargo-vet/cargo-deny/Trivy/Grype/Syft
239. CodeQL/Semgrep/AFL++/cargo-fuzz/Miri/KLEE
240. CrowdSec/pf/GeoIP/honeypots/tarpitting/PoW/anomaly ML

## AI (191-200)
191. Piexed AI assistant
192. Public API backend (pollinations)
193. Offline fallback
194. Voice input (planned)
195. Text-to-speech (planned)
196. Smart search
197. Command suggestions
198. System diagnostics via AI
199. Privacy-preserving (no data stored)
200. Local model support (planned)

## v5 integration and multi-platform (241-270)
241. Four profiles from one core: AEGIS-Pi, AEGIS-Desktop, AEGIS-Server, AEGIS-Enterprise
242. `make aegis-pi` ARM64 image with U-Boot verified boot
243. Raspberry Pi 4/5 support with Pi OTP attestation
244. `make aegis-desktop` x86_64/ARM64 UEFI image with Shield GUI
245. `make aegis-server` headless image with web stack in jails
246. `make aegis-enterprise` cluster image with Ansible + Terraform
247. Per-profile pf rulesets (deny-all, rate limits, syncookies, tarpit, GeoIP)
248. Per-profile package bundles and resource budgets
249. Linuxulator compatibility (linux_base-rl9 / c7) with honest matrix
250. Linux CLI compatibility test script (30 tools, PASS/FAIL/SKIP)
251. Android/iOS MDM management via MicroMDM/NanoMDM and Android Enterprise
252. Android apps only in a bhyve VM (no native runtime)
253. Cloudflare Tunnel jail (no open inbound ports)
254. Cloudflare Access SSO, WAF, DNS-over-HTTPS, WARP, R2, Workers
255. Cloudflare tokens stored in Vault, rotate on policy
256. Keycloak OIDC/SAML SSO realm with user/operator/security-officer roles
257. Multi-tenant jails + encrypted ZFS datasets + per-tenant audit logs
258. Central Wazuh manager with per-tenant dashboards
259. Hash-chained audit export to WORM storage with client-side encryption
260. Ansible role collection: base, deploy, harden, update, audit
261. Terraform provider skeleton: node, tenant, Cloudflare tunnel
262. GitOps with self-hosted Forgejo/Gitea Actions and signed commits
263. Vault + SOPS secrets with per-tenant namespaces
264. FreeBSD behavioral engine (Rust) consuming dtrace + OpenBSM events
265. dtrace probes + OpenBSM audit + MACF policy path (Falco equivalent)
266. 15-tool integrated stack with install, jail, pf, Wazuh, panel, test
267. Reproducible profile builds with SBOM and sigstore/cosign signing
268. CI gates: cargo tests, config checks, behavioral replay, fuzzing, supply chain
269. Shield panels for tools, profiles, compatibility, Cloudflare, team, MDM, behavioral
270. Honest limits for hardware backdoors, supply chain, cold boot, DMA
271. AWS EC2 on official FreeBSD cloud-init ZFS AMIs (amd64/arm64)
272. cloud-init bootstrap with SHA-256 bundle check before extract
273. Terraform AWS module: no inbound by default, IMDSv2, encrypted EBS
274. Cloud support matrix for AWS, Azure, GCP, OpenStack/Proxmox and managed
     container services
275. Linux bhyve guest path for Docker workloads, documented as a separate VM
276. Honest cloud limits: provider control plane, no TPM on standard EC2,
     no native Docker, no "all clouds" claim
