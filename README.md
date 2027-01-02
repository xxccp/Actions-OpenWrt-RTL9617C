# Actions-OpenWrt-RTL9617C

[![RTL9617C OpenWrt Builder](https://github.com/xxccp/Actions-OpenWrt-RTL9617C/actions/workflows/openwrt-builder.yml/badge.svg)](https://github.com/xxccp/Actions-OpenWrt-RTL9617C/actions/workflows/openwrt-builder.yml)
[![Toolchain Builder](https://github.com/xxccp/Actions-OpenWrt-RTL9617C/actions/workflows/toolchain-builder.yml/badge.svg)](https://github.com/xxccp/Actions-OpenWrt-RTL9617C/actions/workflows/toolchain-builder.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)

使用 GitHub Actions 为 **Realtek RTL9617C（Taurus）10G-PON 光猫** 自动化构建原生 Linux 6.18 OpenWrt 固件（全套 RTL9617C 硬件卸载栈 + 精选网络应用 + 极致运行内存优化）。

本仓库学习并基于 [`dhxdltx/Actions-OpenWrt-RTL9617C`](https://github.com/dhxdltx/Actions-OpenWrt-RTL9617C) 的编译框架深度定制，默认拉取 [`lyq1996/rtl9617c-openwrt`](https://github.com/lyq1996/rtl9617c-openwrt)（`refactor` 分支），并兼容切换至 [`crysister/rtl9617c-immortalwrt`](https://github.com/crysister/rtl9617c-immortalwrt)（`master` 分支）或自定义仓库。

---

## 工作流概览

| Workflow | 用途 | 使用场景 |
|---|---|---|
| **[Toolchain Builder](.github/workflows/toolchain-builder.yml)** | 单独编译 `tools/` 与交叉工具链并写入 `toolchain-v3-<指纹>` 缓存 | 首次初始化、上游升级 GCC / `toolchain/` 或缓存失效时 |
| **[RTL9617C OpenWrt Builder](.github/workflows/openwrt-builder.yml)** | 默认 `profile=all` 编译全部 10 款机型并发布 Release（含 `ota-manifest.json`）；**每周六 00:23（北京时间，错峰避开整点拥堵）仅在检测到上游或本仓库有新提交时才自动构建** | 自动周更（无更新零耗时跳过）或手动立即编译 |
| **[Update Checker](.github/workflows/update-checker.yml)** | 每 6 小时巡检 `lyq1996/rtl9617c-openwrt@refactor` 新提交（仅提醒，不自动触发构建） | 跟踪上游内核与驱动更新 |

> 两个构建工作流共用 [`.github/scripts/toolchain-fingerprint.sh`](.github/scripts/toolchain-fingerprint.sh) 计算工具链指纹，命中缓存后可直接跳过 20~40 分钟的 tools 与工具链编译阶段。所有 GitHub Actions 均已升级至原生 **Node.js 24** 版本。

---

## 支持机型表（共 10 款）

构建统一启用 `TARGET_MULTI_PROFILE=y` + `TARGET_PER_DEVICE_ROOTFS=y`，由上游 `target/linux/rtl9617c/image/Makefile` 按单机型自动合入专属硬件包（如 Wi-Fi 6 `rtw89` + `WFO` 仅进入带无线机型，不污染纯有线机型的内存与闪存）：

| `profile` | 设备型号 | 硬件与专属能力 |
|---|---|---|
| `youhua_pt1500_h10_2p5g` | 友华 Youhua PT1500-H10 (2.5G) | 10G PON + 2.5G 网口 + 原生 ARM64 FXS 电话口 |
| `youhua_pt1500_h01_2p5g` | 友华 Youhua PT1500-H01 (2.5G) | 10G PON + 2.5G 网口（无电话口精简版） |
| `youhua_pt1570_h10_cu_2p5g` | 友华 Youhua PT1570-H10-CU (2.5G) | 10G PON + 2.5G + Wi-Fi 6 WFO 硬件加速 + FXS |
| `youhua_pt1570_h10_ct_2p5g` | 友华 Youhua PT1570-H10-CT (2.5G) | 10G PON + 2.5G + Wi-Fi 6 WFO 硬件加速 + FXS |
| `youhua_pt1570_r10_4ge` | 友华 Youhua PT1570-R10 (4GE) | 10G PON + 4GE + Wi-Fi 6 WFO 硬件加速 |
| `tianyi_tyfza1_2p5g` | 天邑 Tianyi TYFZA1 (2.5G FPGA) | 10G PON + 2.5G + Wi-Fi 6 WFO + FXS + FTTR |
| `tianyi_tyfza1_4ge` | 天邑 Tianyi TYFZA1 (4GE FPGA) | 10G PON + 4GE + Wi-Fi 6 WFO + FXS + FTTR |
| `tianyi_tyfza1_2p5g_asic` | 天邑 Tianyi TYFZA1 (2.5G ASIC) | 10G PON + 2.5G ASIC / UMM1001M + Wi-Fi 6 WFO + FXS |
| `tianyi_tyfza1_4ge_asic` | 天邑 Tianyi TYFZA1 (4GE ASIC) | 10G PON + 4GE ASIC / UMM1001M + Wi-Fi 6 WFO + FXS |
| `tianyi_tyfca1_2p5g` | 天邑 Tianyi TYFCA1 (2.5G) | RTL9607DM GPON ONT + 2.5G + Wi-Fi 6 |
| `all` | 全部 10 款机型 | 一次编译全部支持机型 |

---

## 内置插件与功能清单

### 1. RTL9617C 全套原生插件与硬件加速栈

| 模块 | 核心包与 LuCI 界面 | 说明 |
|---|---|---|
| **10G-PON 核心** | `rtl9617c-pon-control`、`luci-app-rtl9617c-pon` | C11 + Rust OMCI/OAM 协议栈、BOSA DDMI 光功率遥测、LOID/SN/MAC 认证、CPU OPP 调频 |
| **双核 PE 协处理器** | `rtl9617c-pe-offload`、`luci-app-rtl9617c-pe` | 双核 800MHz Taroko PE0/PE1 硬件卸载、Wi-Fi WFO 与闲时自动关钟省电 |
| **硬件流控与 DPI v2** | `luci-app-rtl9617c-qos-v2`（含 `WITH_DPI`） | TLS/QUIC SNI 首包识别、8-VoQ 硬件队列、POL2 限速（与旧版 `qos` v1 互斥已禁用 v1） |
| **IPTV v2 融合套件** | `luci-app-rtl9617c-iptv-v2`、`rtl9617c-iptv-m2u-joiner`、`rtl9617c-iptv-msd` | PE 0-CPU 多播直发 + FCC/RTSP 转单播；已内置 `omcproxy` / `rtp2httpd` / `msd_lite` / `udpxy` 后端并默认关闭自启按需接管 |
| **多拨 / 多 WAN** | `rtl9617c-mwan-tcn`、`luci-app-rtl9617c-multiwan` | 同 VLAN macvlan 多拨、策略分流与纯 `fw4/nftables` 负载均衡 |
| **FTTR 控制中心** | `openwrt-fttr`、`luci-app-fttr`、`kmod-tyfza1-cane-fpga` | Pure-Rust FTTR 后端（TYFZA1）+ 实时光拓扑面板；自动适配 OpenWrt 核心 `include/rust-package.mk` |
| **FXS 原生语音** | `kmod-rtl9617c-fxs`、`rtl9617c-fxs-tools`、`luci-app-rtl9617c-fxs`、`rtl9617c-fxs-h248`、`rtl9617c-fxs-sip` | 支持 H.248/MEGACO 与轻量 SIP 语音网关（UCI 默认关闭，未配置零常驻内存） |
| **RTL9617C Toys** | `luci-app-rtl9617c-status-temp`、`luci-app-rtl9617c-client-stats`、`luci-app-rtl9617c-pon-bridge` | 零补丁总览温度、客户端统计与一键光猫桥接（注：`pon-bridge` 与 `multiwan` 构建零冲突，但**运行时请勿同时启用**） |

### 2. 精选定制应用与主题

| 应用 | 包含软件包（均含简体中文包） | 特点 |
|---|---|---|
| **Vantage 主题与仪表盘** | `luci-theme-vantage`、`luci-app-vantage`、`luci-app-vantage-tailscale` | 全新自研现代化界面与实时网络看板，首启自动锁定为默认主题 |
| **ttyd 网页终端** | `ttyd`、`luci-app-ttyd` | 纯 C 编写，空闲内存仅约 1.5~2.5 MB |
| **OxiDNS** | `luci-app-oxidns` | 高性能 Rust DNS 策略编排管理界面；内核按需在 LuCI 拉取校验，节省闪存 |
| **Cloudflare 零信任** | `cloudflared`、`luci-app-cloudflared` | Cloudflare Zero Trust Tunnel 隧道，已注入 Go 运行内存上限 |
| **Tailscale** | `tailscale`、`luci-app-tailscale-community` | 单二进制含 CLI，联动 Vantage 首页卡片，已注入 Go 运行内存上限 |
| **DDNS (Cloudflare v4)** | `ddns-scripts`、`ddns-scripts-cloudflare`、`luci-app-ddns`、`curl` | 原生提供 `cloudflare.com-v4` 动态域名解析 |
| **WireGuard 服务** | `kmod-wireguard`、`wireguard-tools`、`luci-proto-wireguard` | Linux 内核态原生 VPN，用户空间零常驻内存 |
| **原生 OTA 在线升级** | `/usr/sbin/rtl9617c-ota` + LuCI（系统 → OTA 在线升级） | 纯 `ucode`/JS + `cron`，**零常驻内存**；内置 GitHub 防墙加速镜像（多镜像自动容灾）+ 可选 HTTP/SOCKS5 代理，经 `ota-manifest.json` 绕过 API 限制，强制 SHA256 + `sysupgrade -T` 双重校验 |

---

## 五层总体运行内存最大化控制策略

针对光猫有限的物理内存（256 MB / 512 MB），本编译系统从编译期到运行期做了五层内存收敛，且在 [`.github/required-packages.txt`](.github/required-packages.txt) 中对 76 项必选包与 25 项禁装包做硬校验防回归：

| 层级 | 具体措施 | 实现位置 |
|---|---|---|
| **1. 纯现代零膨胀栈** | 彻底移除 `sing-box`/`homeproxy`、`zerotier`、`frpc`、`gecoosac`、`filebrowser`、`docker`、`argon`、`dnsmasq-full`、`iptables-nft`/`ipset` 以及旧版 Lua LuCI（`luci-compat` / `luci-lua-runtime` / `ucode-mod-lua`），全部组件 100% 运行在现代 `ucode` + `nftables` | [`configs/rtl9617c.config`](configs/rtl9617c.config)、[`.github/required-packages.txt`](.github/required-packages.txt) |
| **2. Go 运行时堆与线程硬控** | 构建阶段向 `tailscale.init`（`procd_close_instance` 前）注入 `GOMAXPROCS=2 GOGC=15 GOMEMLIMIT=28MiB`，向 `cloudflared.init` 注入 `GOMAXPROCS=2 GOGC=15 GOMEMLIMIT=24MiB` 并默认启用 `http2` 协议，显著压低 Go 进程 RSS 常驻与 mcache 开销 | [`diy-part2.sh`](diy-part2.sh)、[`files/etc/uci-defaults/95-memory-opt`](files/etc/uci-defaults/95-memory-opt) |
| **3. 动态 ZRAM 压缩缓冲** | 内置 `zram-swap` + `kmod-zram`，首次开机自动按物理内存 50%（128~256 MiB，按需分配空闲占 0 KB）配置并优先启用 `zstd` 压缩，配套 `vm.page-cluster=0` 消除预读浪费 | [`files/etc/uci-defaults/95-memory-opt`](files/etc/uci-defaults/95-memory-opt)、[`files/etc/sysctl.d/99-rtl9617c-memopt.conf`](files/etc/sysctl.d/99-rtl9617c-memopt.conf) |
| **4. 内核 VM 与 TCP 内存封顶** | 设置 `vm.swappiness=40`、`vm.vfs_cache_pressure=150`、`vm.min_free_kbytes=8192`、`nf_conntrack_max=16384` 及 `tcp_rmem`/`tcp_wmem`/`tcp_mem` 上限（全局 TCP 内存封顶 64 MiB），防止高并发下载拖垮路由器内存 | [`files/etc/sysctl.d/99-rtl9617c-memopt.conf`](files/etc/sysctl.d/99-rtl9617c-memopt.conf) |
| **5. 硬件感知与按需启停** | 限制 `uhttpd` 并发（`max_requests=3`、`max_connections=24`、`http_keepalive=5`）、收敛 `dnsmasq` 缓存（150）与 32 KiB 环形日志；非 TYFZA1 机型自动禁用 `openwrt-fttr`，未配置 IPTV 代理默认关闭自启；OTA 采用按需/cron 触发，零常驻内存 | [`files/etc/uci-defaults/95-memory-opt`](files/etc/uci-defaults/95-memory-opt) |

> **256 MB 内存机型进阶省内存建议**：若无需硬件首包 DPI，可在 `configs/rtl9617c.config` 中注释 `CONFIG_PACKAGE_luci-app-rtl9617c-qos-v2_WITH_DPI` 切换为纯硬件队列模式；`cloudflared` 可追加 `--protocol http2` 或 `--ha-connections 1` 将常驻内存进一步压至 15~22 MB 级别。

---

## 快速开始与刷机后配置提示

### 触发构建
1. 进入仓库 **Actions** → **Toolchain Builder** → **Run workflow**，预先生成工具链缓存（约 20~40 分钟，后续持续复用）。
2. 进入 **Actions** → **RTL9617C OpenWrt Builder** → **Run workflow**，在 `profile` 下拉选择对应设备型号（或 `all`），完成后前往 **Releases** 下载 `sysupgrade.itb` / `recovery.itb`。

### 刷机后常用配置
- **OTA 在线升级（内置 GitHub 防墙代理）**：前往 **系统 → OTA 在线升级** 即可一键检查并保留配置升级；默认已启用 GitHub 加速镜像（`https://gh-proxy.com/`）及多镜像自动容灾（`gh-proxy.com` / `ghfast.top` / `ghproxy.net` / `v6.gh-proxy.org` → 直连），也可填写自建 Cloudflare Worker 镜像或局域网 HTTP/SOCKS5 代理（如 `http://192.168.1.2:7890` / `socks5h://127.0.0.1:10808`）。检查与下载均直接走 Release 中的 `ota-manifest.json`，即使 `api.github.com` 被墙也能稳定升级。默认每周六上午 09:30 自动检查，如需无人值守自动刷机可勾选「启用全自动无人值守 OTA 升级」。也支持 SSH 执行 `rtl9617c-ota check` / `rtl9617c-ota upgrade`。
- **OxiDNS**：前往 **服务 → OxiDNS → Core** 一键下载并自动校验 `aarch64-unknown-linux-musl` 核心二进制；若由 OxiDNS 接管主 DNS 解析，建议将 `dnsmasq` 的 `cachesize` 设为 `0` 避免双份缓存。
- **Cloudflare 零信任 (`cloudflared`)**：前往 **服务 → Cloudflare 零信任隧道** 填入 Tunnel Token 并启用即可。
- **DDNS (`cloudflare.com-v4`)**：前往 **服务 → 动态 DNS**，服务商选 `cloudflare.com-v4`，域名填 `sub@example.com`（根域名填 `@example.com`），用户名填 `Bearer`，密码填具备 DNS Edit 权限的 Cloudflare API Token。
- **Tailscale / WireGuard**：Tailscale 在 **服务 → Tailscale** 完成认证后，Vantage 首页仪表盘自动显示节点状态；WireGuard 在 **网络 → 接口 → 添加新接口** 选择 `WireGuard VPN` 配置。

---

## 仓库目录结构

| 路径 | 说明 |
|---|---|
| `.github/workflows/openwrt-builder.yml` | 固件主构建工作流（10 机型 + 工具链/`dl` 缓存 + 关键包校验 + Release） |
| `.github/workflows/toolchain-builder.yml` | 独立工具链预编译与缓存工作流 |
| `.github/workflows/update-checker.yml` | 每 6 小时上游提交巡检提醒 |
| `.github/actions/build-env/action.yml` | Ubuntu 24.04 + LLVM/Clang + Rust musl 编译环境准备 |
| `.github/scripts/toolchain-fingerprint.sh` | 共用工具链缓存指纹算法 |
| `.github/required-packages.txt` | `defconfig` 后必选包（76 项）与防膨胀禁装包（25 项）硬校验清单 |
| `configs/rtl9617c.config` / `.config` | 主固件配置（与根目录 `.config` 同步） |
| `configs/release.config` | 硬件卸载、BBR/CAKE 与 ZRAM 基础叠加配置 |
| `diy-part1.sh` | 注册 `vantage` feed、拉取 `luci-app-oxidns`、修正上游包名 |
| `diy-part2.sh` | 设置时区、注入 `tailscale`/`cloudflared` Go 内存上限、合入 `ttyd` #31418 补丁与写入 OTA 版本戳 |
| `patches/ttyd/110-run-libuv-loop-directly.patch` | OpenWrt 官方补丁（修复 `ttyd 1.7.7` 在 `libwebsockets 5.1.0` 下启动即退出的问题） |
| `files/usr/sbin/rtl9617c-ota` + `files/usr/share/rpcd/ucode/luci.rtl9617c-ota` | 原生零常驻内存 OTA 升级引擎与 LuCI `ucode`/JS 页面 |
| `files/etc/sysctl.d/99-rtl9617c-memopt.conf` | 内核 VM / ZRAM / conntrack / TCP 内存封顶调优 |
| `files/etc/uci-defaults/95-memory-opt` | 首启 50% ZRAM、uHTTPd/dnsmasq/cloudflared 调优、按需启停与 OTA cron 初始化 |
| `files/etc/uci-defaults/99-vantage-default-theme` | 锁定 Vantage 为首次开机默认主题 |

---

## 引用源与致谢（Upstream & Credits）

本项目的顺利构建离不开以下上游开源项目与社区开发者的贡献，谨致以诚挚感谢：

| 项目 / 仓库 | 作用与来源说明 |
|---|---|
| [dhxdltx/Actions-OpenWrt-RTL9617C](https://github.com/dhxdltx/Actions-OpenWrt-RTL9617C) | 本仓库 CI 工作流架构、工具链指纹缓存、`PER_DEVICE_ROOTFS` 机型隔离与关键包校验方案的直接参考来源 |
| [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) | GitHub Actions 自动化编译 OpenWrt 工作流模板源头 |
| [lyq1996/rtl9617c-openwrt](https://github.com/lyq1996/rtl9617c-openwrt) | Realtek RTL9617C 原生 Linux 6.18 OpenWrt 主源码树（默认 `refactor` 分支） |
| [crysister/rtl9617c-immortalwrt](https://github.com/crysister/rtl9617c-immortalwrt) | Realtek RTL9617C ImmortalWrt 兼容源码树（`master` 分支） |
| [crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages) | RTL9617C 全栈硬件卸载与核心软件包聚合源（PON / PE / WFO / QoS-v2 / IPTV-v2 / Multi-WAN / FXS / FTTR） |
| [crysister/rtl9617c-toys](https://github.com/crysister/rtl9617c-toys) | RTL9617C 零补丁 LuCI 组件源（`status-temp` / `client-stats` / `pon-bridge`） |
| [LazuliKao/openwrt-fttr](https://github.com/LazuliKao/openwrt-fttr) | Pure-Rust FTTR 控制器与天邑 TYFZA1 Cane 2.5G FPGA 驱动 |
| [crysister/luci-app-rtl9617c-fttr](https://github.com/crysister/luci-app-rtl9617c-fttr) | FTTR 视觉控制中心 LuCI 界面 |
| [anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage) | Vantage 现代化 LuCI 主题、实时仪表盘与 Tailscale 看板组件 |
| [svenshi/luci-app-oxidns](https://github.com/svenshi/luci-app-oxidns) & [svenshi/oxidns](https://github.com/svenshi/oxidns) | 高性能 Rust 可编程 DNS 编排引擎与 LuCI 管理插件 |
| [openwrt/openwrt](https://github.com/openwrt/openwrt) / [openwrt/packages](https://github.com/openwrt/packages) / [openwrt/luci](https://github.com/openwrt/luci) | OpenWrt 官方核心系统及 `ttyd`、`cloudflared`、`tailscale`、`ddns-scripts-cloudflare`、`wireguard` 等官方软件源 |

---

## 声明与免责条款（Disclaimer）

1. **开源与学习用途**：本仓库仅维护自动化编译工作流、配置文件与系统调优脚本，用于技术交流与个人设备折腾学习；所构建的固件均由 GitHub Actions 直接基于公开上游源码实时编译产出，不保证适用于任何生产或商业环境。
2. **刷机风险提示**：刷写第三方固件存在一定风险（包括但不限于无法启动、光口无信号、无线/语音失效或变砖）。刷机前**请务必完整备份原厂分区**（特别是 Bootloader、`env`、`factory`/校准数据及运营商 LOID/SN/MAC/TR-069 配置），并仔细核对目标机型 `profile`。因操作不当、选错固件或意外断电造成的设备损坏及数据丢失，需由使用者自行承担责任。
3. **网络合规与安全提示**：使用本固件及相关网络服务时，请严格遵守所在国家/地区的法律法规以及宽带运营商的入网协议。若通过 Cloudflare Zero Trust、Tailscale、WireGuard 或 DDNS 暴露内网服务，请务必配置强密码、密钥认证与最小权限访问策略，**切勿将 `ttyd` 终端或管理后台无鉴权暴露至公网**。
4. **版权与开源许可**：本仓库原创脚本与配置文件基于 [MIT License](./LICENSE) 开源；所引用的 OpenWrt 主树、Linux 内核、硬件驱动及所有第三方插件的知识产权均归各自原作者与开源社区所有，并受其各自开源协议（GPL-2.0 / GPL-3.0 / Apache-2.0 / MIT / BSD 等）约束。
