<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/Resources/readme-icon-dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/Resources/readme-icon-light.png" />
    <img src="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/Resources/readme-icon-light.png" width="110" height="110" alt="Portal High Bitrate Icon" />
  </picture>
  <h1>Portal High Bitrate</h1>
  <p><strong>解锁 PS Portal 局域网串流码率上限（macOS 独立版）</strong></p>

  <p><a href="https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS/releases"><img src="https://img.shields.io/badge/Version-v0.1.10-00B4D8?style=flat-square" alt="Version" /></a> <img src="https://img.shields.io/badge/Platform-macOS%2013%2B%20%7C%20arm64%20%2B%20x86__64-7209B7?style=flat-square" alt="Platform" /> <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-2EC4B6?style=flat-square" alt="License: MIT" /></a> <a href="https://space.bilibili.com/7135720"><img src="https://img.shields.io/badge/Bilibili-汤圆__Lyric-FB7299?style=flat-square" alt="Bilibili" /></a></p>

  <p><strong>简体中文</strong> · <a href="https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS/blob/main/README_EN.md">English</a></p>
</div>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/docs/banner-dark.jpg" />
    <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/docs/banner-light.jpg" />
    <img src="https://raw.githubusercontent.com/Rabbit-Spec/Portal-High-Bitrate-macOS/main/docs/banner-light.jpg" width="860" alt="Portal High Bitrate Banner" />
  </picture>
</p>

---

## 功能说明

- **解锁串流码率上限**：突破 PS Portal 默认约 15 Mbps 的局域网串流码率限制，支持 `65 Mbps`、`100 Mbps`、`200 Mbps` 三档码率切换，改善画面模糊与运动色块，无需破解设备或改动硬件。
- **双运行模式切换**：默认采用 **直连模式**，高码率协商完成后画面直接在 PS5 与 Portal 之间传输，不经 Mac 中转限速；同时提供 **双向验证** 模式，确认 PS5 回报高码率后再交还直连。
- **自动增强与状态栏后台守护**：开启 **「自动增强」** 后在后台通过只读 BPF 待命，PS Portal 连接 PS5 时自动生效，断流或待机后自动回落待命；点击关闭窗口自动转入顶部状态栏常驻显示实时状态，不中断后台守护。
- **防休眠与插电合盖策略**：自动增强期间支持阻止 Mac 闲置休眠（显示器可正常熄灭），提供全天、指定时段（支持跨午夜）与闲置释放三种策略；MacBook 额外支持「仅插电 / 低电量阈值停用」与「插电合盖防休眠」，拔电、脱离家庭网络或退出应用后自动恢复系统设置。
- **局域网扫描与 MAC 家庭网关校验**：自动识别活跃物理网卡（双网卡覆盖同网段时优先有线以太网），支持扫描区分 PS5 与 PS Portal，自动记忆设备 MAC 地址与家庭网关以适配 DHCP 换 IP 并避免携带 Mac 外出误触发。
- **原生通用二进制与在线更新**：主程序与原生 C BPF 引擎（`portal_engine`）均编译为 Apple Silicon (`arm64`) + Intel (`x86_64`) 通用二进制，支持 macOS 13 及以上系统、浅/深色自适应应用图标以及应用内一键检测下载更新；不依赖 Python 或其他外部环境，退出或点击 **「恢复直连」** 立即还原局域网直连。

---

## 下载与安装

1. 前往 [Releases](https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS/releases) 页面下载 `Portal-High-Bitrate-v0.1.10.dmg`。
2. 双击打开 DMG 镜像，将 **`Portal High Bitrate.app`** 拖入 **`Applications`（应用程序）** 文件夹。
3. 本工具使用本地签名打包，首次打开若出现系统拦截提示，可在终端执行以下命令清除隔离属性：

```bash
sudo xattr -rd com.apple.quarantine "/Applications/Portal High Bitrate.app"
```

---

## 使用说明

1. 确保 Mac、PS5（或 PS5 Pro）与 PS Portal 处于同一二层局域网，并在路由器中关闭 **AP 隔离 / 客户端隔离**（建议 PS5 与 Mac 优先使用有线网络连接）。
2. 打开 **Portal High Bitrate**，确认顶部活跃 **网卡接口** 正确，点击 **「扫描局域网设备」** 自动识别并填入 **PS5 IP** 与 **PS Portal IP**（也可手动填写）。
3. 选择目标码率（`65 Mbps` / `100 Mbps (推荐)` / `200 Mbps`）。
4. 点击 **「启动画质增强」** 进入 120 秒手动监听，或开启 **「自动增强」** 实现 Portal 连接时自动改写码率；开启自动增强后可直接点击窗口红灯转入状态栏后台运行，并按需配置底部防休眠与合盖策略。
5. 首次启动按系统弹窗授权，程序会将 `portal_engine` 安装至 `/Library/Application Support/Portal-High-Bitrate/portal_engine` 并通过 `visudo -cf` 校验写入免密规则，后续无需重复输入密码；若 PS Portal 当前已在串流中，断开并重新连接 PS5 后新码率生效。

---

## 从源码编译

```bash
git clone https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS.git
cd Portal-High-Bitrate-macOS

# 编译并打包 Universal (arm64 + x86_64) .app 与 .dmg（输出至 build/ 目录）
./scripts/build_app.sh
```

---

## 作者与开源协议

- **作者**：[Rabbit-Spec](https://github.com/Rabbit-Spec)
- **Bilibili 频道**：[汤圆_Lyric](https://space.bilibili.com/7135720)
- **关联项目**：[SysPulse-macOS](https://github.com/Rabbit-Spec/SysPulse-macOS) · [Portal-High-Bitrate-Docker](https://github.com/Rabbit-Spec/Portal-High-Bitrate-Docker)
- **开源协议**：本项目基于 [MIT License](LICENSE) 开源。
- **协议参考**：[atameric/ps5-portal-high-bitrate](https://github.com/atameric/ps5-portal-high-bitrate)
