<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/Resources/readme-icon-dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/Resources/readme-icon-light.png" />
    <img src="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/Resources/readme-icon-light.png" width="110" height="110" alt="Portal High Bitrate Icon" />
  </picture>
  <h1>Portal High Bitrate</h1>
  <p><strong>Unlock PS Portal LAN streaming bitrate limit (macOS Edition)</strong></p>

  <p><a href="https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS/releases"><img src="https://img.shields.io/badge/Version-v0.1.13-00B4D8?style=flat-square" alt="Version" /></a> <img src="https://img.shields.io/badge/Platform-macOS%2013%2B%20%7C%20arm64%20%2B%20x86__64-7209B7?style=flat-square" alt="Platform" /> <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-2EC4B6?style=flat-square" alt="License: GPL-3.0" /></a> <a href="https://space.bilibili.com/7135720"><img src="https://img.shields.io/badge/Bilibili-汤圆__Lyric-FB7299?style=flat-square" alt="Bilibili" /></a></p>

  <p><a href="https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS/blob/main/README.md">简体中文</a> · <strong>English</strong></p>
</div>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/docs/banner-dark.jpg" />
    <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/docs/banner-light.jpg" />
    <img src="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/docs/banner-light.jpg" width="860" alt="Portal High Bitrate Banner" />
  </picture>
</p>

---

## Features

- **Unlock Streaming Bitrate**: Removes PS Portal's default ~15 Mbps LAN streaming cap and supports switching between `65 Mbps`, `100 Mbps`, and `200 Mbps` to reduce motion blur and compression artifacts. No console jailbreak or hardware modification required.
- **Direct & Two-Way Verification Modes**: Uses **Direct Mode** by default so video streams directly between PS5 and Portal after negotiation; if router ARP learning or proxy misroutes `PS5 -> Portal` packets to the Mac, the engine automatically forwards them as a fallback and sends throttled (1.5s) unicast ARP healing to the PS5. Also provides **Two-Way Verification** to confirm PS5 bitrate telemetry before handing back to direct routing via a non-blocking drain window to avoid frame freezes. During active interception, macOS `net.inet.ip.forwarding` and `net.inet.ip.redirect` are temporarily set to `0` and restored on exit or when clicking **Restore Direct**.
- **Auto-Watch & Menu Bar Background Mode**: When **Auto-Watch** is enabled, the engine monitors LAN handshake signals via read-only BPF, applies your target bitrate automatically on each connection, returns to standby once streaming ends, and losslessly rescues stale `Portal -> PS5` / `PS5 -> Portal` frames during standby and preflight. Closing the main window transitions cleanly to a live macOS menu bar status item without interrupting background monitoring.
- **Sleep Prevention & Clamshell Keep-Awake**: Prevents idle system sleep (while allowing display sleep) during Auto-Watch with Always, Scheduled (cross-midnight supported), and Idle Timeout policies. On MacBooks, adds AC-only / low-battery thresholds and optional plugged-in clamshell keep-awake that automatically restores defaults on unplug, network change, or quit.
- **Network Interface & Home Gateway Guard**: Features a single-screen Bento two-column workstation that auto-detects active physical interfaces (preferring wired Ethernet on matching subnets, with a **Refresh** action), manual **PS5 IP** / **PS Portal IP** input with explicit **Save Config** state, and background memory of device MACs and home gateway MAC to handle DHCP IP changes and prevent accidental triggers away from home.
- **Native Universal Binary & Built-In OTA Updates**: Both the SwiftUI/AppKit client and native C BPF engine (`portal_engine`) compile as Universal (`arm64` + `x86_64`) binaries for macOS 13+, featuring adaptive Light/Dark app icons, in-app GitHub Release updates with signature verification, and zero Python or external runtime dependencies.

---

## Installation

1. Download `Portal-High-Bitrate-v0.1.13.dmg` from the [Releases](https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS/releases) page.
2. Open the DMG image and drag **`Portal High Bitrate.app`** into **`Applications`**.
3. Because the app is ad-hoc signed locally, run the following command in Terminal if macOS Gatekeeper blocks the first launch:

```bash
sudo xattr -rd com.apple.quarantine "/Applications/Portal High Bitrate.app"
```

---

## Usage

1. Ensure your Mac, PS5 (or PS5 Pro), and PS Portal are on the same Layer-2 LAN and disable **AP Isolation / Client Isolation** on your router. Wired Ethernet is recommended for PS5 and Mac.
2. Launch **Portal High Bitrate**, verify the active **Network Interface** (click **Refresh** to re-detect if needed), enter your **PS5 IP** and **PS Portal IP**, and click **Save Config**.
3. Choose a target bitrate (`65 Mbps` / `100 Mbps (Recommended)` / `200 Mbps`).
4. Click **Start Enhancement** for a 120-second manual listening window, or enable **Auto-Watch** for automatic background handling. With Auto-Watch enabled, closing the window minimizes the app into the macOS menu bar while continuing standby monitoring and sleep prevention.
5. Approve the one-time administrator prompt on first launch to install `portal_engine` into `/Library/Application Support/Portal-High-Bitrate/portal_engine` with a `visudo`-verified passwordless rule. If PS Portal is already streaming, disconnect and reconnect once for the new bitrate to take effect.

---

## Build from Source

```bash
git clone https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS.git
cd Portal-High-Bitrate-macOS

# Build Universal (arm64 + x86_64) .app and .dmg into build/
# Optional channel: release (default) | beta | debug
./scripts/build_app.sh release
```

---

## Author & License

- **Author**: [Rabbit-Spec](https://github.com/Rabbit-Spec)
- **Bilibili**: [汤圆_Lyric](https://space.bilibili.com/7135720)
- **Other Platform Editions**: [ASUSWRT Router](https://github.com/Rabbit-Spec/Portal-High-Bitrate-ASUSGO) · [iStoreOS / OpenWrt](https://github.com/Rabbit-Spec/Portal-High-Bitrate-iStoreOS) · [Docker / NAS](https://github.com/Rabbit-Spec/Portal-High-Bitrate-Docker)
- **License**: Released under the [GPL-3.0](LICENSE) License.
- **Protocol Acknowledgment**: The PS Portal handshake bitrate field concept was inspired by [atameric/ps5-portal-high-bitrate](https://github.com/atameric/ps5-portal-high-bitrate). The C forwarding engine and macOS native client in this project are independent implementations with no code reused from upstream.
