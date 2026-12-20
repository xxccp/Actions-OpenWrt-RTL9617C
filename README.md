# Actions-OpenWrt-RTL9617C（定制低内存高集成版）

基于 [`dhxdltx/Actions-OpenWrt-RTL9617C`](https://github.com/dhxdltx/Actions-OpenWrt-RTL9617C) 编译架构深度定制，使用 GitHub Actions 为 **Realtek RTL9617C (Taurus)** 10G-PON 光猫构建原生 Linux 6.18 OpenWrt 固件。

上游源码默认指向 [`lyq1996/rtl9617c-openwrt`](https://github.com/lyq1996/rtl9617c-openwrt)（`refactor` 分支），同时完全兼容切换至 [`crysister/rtl9617c-immortalwrt`](https://github.com/crysister/rtl9617c-immortalwrt)（`master` 分支）。

---

## 核心特性

1. **全套 RTL9617C 原生硬件栈与插件（无遗漏）**
   - **10G-PON 核心与面板**：`rtl9617c-pon-control` + `luci-app-rtl9617c-pon`（光功率 DDMI、LOID/SN、CPU 调频）
   - **双核 800MHz PE 协处理器**：`rtl9617c-pe-offload` + `luci-app-rtl9617c-pe`（含 Wi-Fi 机型按 `PER_DEVICE_ROOTFS=y` 自动并入 `rtw89` + `WFO`）
   - **硬件流控与首包 DPI (v2)**：`luci-app-rtl9617c-qos-v2`（互斥禁用旧版 v1 `luci-app-rtl9617c-qos`）
   - **IPTV v2 融合套件**：`luci-app-rtl9617c-iptv-v2`（PE 0-CPU 多播 + `rtl9617c-iptv-msd` / `omcproxy` / `rtp2httpd` / `msd_lite` / `udpxy`，后端按需启动）
   - **多拨 / 多 WAN 硬件分流**：`luci-app-rtl9617c-multiwan` + `rtl9617c-mwan-tcn`（纯 `nftables` / `fw4`）
   - **FTTR 控制中心**：`openwrt-fttr`（TYFZA1 后端）+ `luci-app-fttr` + `kmod-tyfza1-cane-fpga`
   - **原生 FXS 电话口与语音网关**：`kmod-rtl9617c-fxs` + `rtl9617c-fxs-tools` + `luci-app-rtl9617c-fxs` + `rtl9617c-fxs-h248` + `rtl9617c-fxs-sip`
   - **RTL9617C Toys 全家桶（零补丁）**：`luci-app-rtl9617c-status-temp`（SoC 温度）、`luci-app-rtl9617c-client-stats`（客户端统计）、`luci-app-rtl9617c-pon-bridge`（一键桥接；注：与 `multiwan` 构建零冲突，但运行时请勿同时启用）
2. **定制精简应用组合**
   - **Vantage 现代主题与仪表盘**：`luci-theme-vantage` + `luci-app-vantage` + `luci-app-vantage-tailscale`（首次开机自动设为默认主题）
   - **ttyd 网页终端**：`ttyd` + `luci-app-ttyd`（纯 C 轻量化）
   - **OxiDNS**：`luci-app-oxidns`（来自 [`svenshi/luci-app-oxidns`](https://github.com/svenshi/luci-app-oxidns)，刷机后在 **服务 → OxiDNS → Core** 自动拉取并校验 Rust musl 内核）
   - **Cloudflare 零信任安全服务**：`cloudflared` + `luci-app-cloudflared`
   - **Tailscale**：`tailscale` + `luci-app-tailscale-community`（单二进制含 CLI，联动 Vantage 仪表盘卡片）
   - **DDNS (Cloudflare v4)**：`ddns-scripts` + `ddns-scripts-cloudflare`（提供 `cloudflare.com-v4`）+ `luci-app-ddns`
   - **WireGuard 原生服务**：`kmod-wireguard` + `wireguard-tools` + `luci-proto-wireguard`（内核态零用户空间常驻内存）
3. **五层总体运行内存最大化控制策略**
   - **剔除全部无关重型插件与旧版运行时**：彻底禁装 `homeproxy/sing-box`、`zerotier`、`frpc`、`gecoosac`、`filebrowser`、`docker`、`argon`、`dnsmasq-full`、`iptables-nft`/`ipset` 以及旧版 Lua LuCI（`luci-compat` / `luci-lua-runtime` / `ucode-mod-lua`），全部组件 100% 走现代 `ucode` + `nftables`；并通过 `.github/required-packages.txt` 的 `!` 规则做硬校验防回归。
   - **Go 守护进程堆上限控制**：`diy-part2.sh` 在编译阶段向 `tailscale.init` 注入 `GOGC=20 GOMEMLIMIT=32MiB`，向 `cloudflared.init` 注入 `GOGC=20 GOMEMLIMIT=28MiB`，大幅压低 Go 进程 RSS 驻留与峰值。
   - **ZRAM 压缩内存缓冲**：内置 `zram-swap` + `kmod-zram`，首次开机按总物理内存的 30%（64~192 MiB）自动配置，并优先选用 `zstd` 压缩算法，防止并发高负载下触发 OOM。
   - **内核 VM 与连接跟踪精细调优**：通过 [`files/etc/sysctl.d/99-rtl9617c-memopt.conf`](files/etc/sysctl.d/99-rtl9617c-memopt.conf) 设置 `vm.swappiness=20`、`vm.vfs_cache_pressure=150`、`vm.min_free_kbytes=8192`、`nf_conntrack_max=16384` 及缩短空闲连接回收超时，兼顾硬件流表卸载与内存收敛。
   - **硬件感知与按需启停**：[`files/etc/uci-defaults/95-memory-opt`](files/etc/uci-defaults/95-memory-opt) 限制 `uhttpd` 并发（`max_requests=3`、`max_connections=32`）、收敛 `dnsmasq` 缓存与日志环形缓冲（32 KiB），并在非 TYFZA1 机型自动禁用 `openwrt-fttr` 守护进程、默认关闭未配置的 IPTV 代理（`rtp2httpd`/`msd_lite`/`udpxy`），确保空闲内存最大化。

---

## 快速使用（GitHub Actions）

### 1. 推送至你的 GitHub 仓库

```bash
git init -b main
git add .
git commit -m "feat: init customized RTL9617C OpenWrt build system"
git remote add origin https://github.com/<你的用户名>/Actions-OpenWrt-RTL9617C.git
git push -u origin main
```

### 2. （推荐）先单独构建工具链缓存

1. 打开仓库 **Actions** → **Toolchain Builder** → **Run workflow**
2. 保持 `source=lyq1996/rtl9617c-openwrt`、`branch=auto`、`soc=rtl9617c`
3. 耗时约 20~40 分钟，生成的 `toolchain-v3-<指纹>` 缓存可被后续所有机型构建持续复用

### 3. 编译固件

1. 打开仓库 **Actions** → **RTL9617C OpenWrt Builder** → **Run workflow**
2. 在 **profile** 下拉选择你的机型（或选 `all` 编译全部 10 款支持机型）：
   - `youhua_pt1500_h10_2p5g`（友华 PT1500-H10 2.5G，含 FXS）
   - `youhua_pt1500_h01_2p5g`（友华 PT1500-H01 2.5G）
   - `youhua_pt1570_h10_cu_2p5g`（友华 PT1570-H10-CU 2.5G，Wi-Fi 6 WFO + FXS）
   - `youhua_pt1570_h10_ct_2p5g`（友华 PT1570-H10-CT 2.5G，Wi-Fi 6 WFO + FXS）
   - `tianyi_tyfza1_2p5g`（天邑 TYFZA1 2.5G，Wi-Fi 6 WFO + FXS + FTTR）
   - `tianyi_tyfza1_4ge`（天邑 TYFZA1 4GE FPGA）
   - `tianyi_tyfza1_2p5g_asic`（天邑 TYFZA1 2.5G ASIC）
   - `tianyi_tyfza1_4ge_asic`（天邑 TYFZA1 4GE ASIC）
   - `tianyi_tyfca1_2p5g`（天邑 TYFCA1 2.5G GPON ONT）
   - `youhua_pt1570_r10_4ge`（友华 PT1570-R10 4GE，Wi-Fi 6 WFO）
3. 编译完成后在 **Releases** 或本轮 **Artifacts** 下载对应 `sysupgrade.itb` / `recovery.itb`

---

## 刷机后关键插件配置提示

- **OxiDNS**：进入 LuCI **服务 → OxiDNS → Core**，点击一键下载对应 `aarch64-unknown-linux-musl` 核心并自动校验 SHA256；建议启用 OxiDNS 接管主解析时，将 `dnsmasq` 的 `cachesize` 设为 `0` 以消除双缓存内存开销。
- **Cloudflare 零信任隧道 (`cloudflared`)**：进入 **服务 → Cloudflare 零信任隧道** 填入 Tunnel Token。如需进一步极致省内存，可在高级参数或环境变量中使用 `--protocol http2` 或 `--ha-connections 1`（可将常驻内存压至 15~22 MB 级别）。
- **DDNS (`cloudflare.com-v4`)**：进入 **服务 → 动态 DNS**，服务提供商选择 `cloudflare.com-v4`，域名格式为 `sub@example.com`（根域名为 `@example.com`），用户名为 `Bearer`，密码填写具有 DNS Edit 权限的 Cloudflare API Token。
- **Tailscale & WireGuard**：Tailscale 在 **服务 → Tailscale** 启动认证后，Vantage 首页仪表盘会自动展示节点与链路状态；WireGuard 在 **网络 → 接口 → 添加新接口** 选择 `WireGuard VPN` 即可配置，纯内核运行几乎不占用户态内存。
- **极简内存进阶开关**：若设备物理内存仅为 256 MB 且不需要硬件首包 DPI，可将 `configs/rtl9617c.config` 中的 `CONFIG_PACKAGE_luci-app-rtl9617c-qos-v2_WITH_DPI` 注释掉，以纯硬件队列模式进一步释放内核内存。

---

## 仓库目录结构

| 路径 | 作用 |
|---|---|
| `.github/workflows/openwrt-builder.yml` | 固件主构建工作流（10 机型 + 缓存 + 校验 + Release） |
| `.github/workflows/toolchain-builder.yml` | 独立工具链构建与缓存工作流 |
| `.github/workflows/update-checker.yml` | 每 6 小时上游提交巡检提醒 |
| `.github/actions/build-env/action.yml` | Ubuntu 24.04 + LLVM/Clang + Rust musl 宿主机环境 |
| `.github/scripts/toolchain-fingerprint.sh` | 工具链缓存指纹共用算法 |
| `.github/required-packages.txt` | `defconfig` 后必选包与禁装防膨胀硬校验清单 |
| `configs/rtl9617c.config` / `.config` | 主固件配置（与根目录 `.config` 保持同步） |
| `configs/release.config` | 硬件卸载与 ZRAM 基础叠加配置 |
| `diy-part1.sh` | 注册 `vantage` feed、拉取 `luci-app-oxidns`、修正上游包名 |
| `diy-part2.sh` | 设置时区、注入 `tailscale`/`cloudflared` Go 内存上限 |
| `files/etc/sysctl.d/99-rtl9617c-memopt.conf` | 内核 VM / ZRAM / conntrack / socket 内存调优 |
| `files/etc/uci-defaults/95-memory-opt` | 首启 ZRAM、uHTTPd 并发与按需服务内存收敛 |
| `files/etc/uci-defaults/99-vantage-default-theme` | 锁定 Vantage 为首次开机默认主题 |

## License

[MIT](./LICENSE)
