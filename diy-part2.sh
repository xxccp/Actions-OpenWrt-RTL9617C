#!/bin/bash
#
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 feeds install 与 .config 加载之后运行，cwd = openwrt 根目录）
#
# 职责：
#   1. 设置默认时区为 Asia/Shanghai (CST-8)
#   2. 为 Go 编写的重型守护进程（tailscale / cloudflared）注入 GOGC 与 GOMEMLIMIT 软硬内存控制
#   3. 校验并赋权 files/ 下的内核内存调优与默认主题脚本
#

set -euo pipefail

echo "=========================================="
echo "系统定制与运行内存上限注入 (diy-part2.sh)"
echo "=========================================="

# ---------------------------------------------------------
# 1. 默认时区修改为 Asia/Shanghai (CST-8)
#    注意：config_generate 使用 uci batch 语法 `set system.@system[-1].timezone='GMT0'`，
#    而非 `option timezone`；替换后做硬校验确保真正生效。
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"
if [ -f "$CFG" ]; then
  sed -i "s|set system\.@system\[-1\]\.timezone='[^']*'|set system.@system[-1].timezone='CST-8'|" "$CFG"
  sed -i "s|set system\.@system\[-1\]\.zonename='[^']*'|set system.@system[-1].zonename='Asia/Shanghai'|" "$CFG"
  if grep -q "timezone='CST-8'" "$CFG" && grep -q "zonename='Asia/Shanghai'" "$CFG"; then
    echo "✅ 默认时区已修正为 CST-8 / Asia/Shanghai"
  else
    echo "::warning::$CFG 时区行格式可能变更，已由 95-memory-opt 兜底设置"
  fi
else
  echo "::warning::未找到 $CFG，跳过 config_generate 时区修改"
fi

# ---------------------------------------------------------
# 2. 为 Go 守护进程注入运行时内存与并发上限（极大降低 RSS 峰值）
#    ★ 必须插在 procd_close_instance 之前，避免被上游的 procd_set_param env 覆盖
#      （例如 tailscale.init 中 procd_set_param env TS_DEBUG_FIREWALL_MODE 位于 command 之后）。
#    GOMAXPROCS=2 可将 Go 每 P 内存分配缓存（mcache）减半，同时在四核 ARM64 上仍轻松跑满千兆隧道。
# ---------------------------------------------------------
inject_go_memlimit() {
  local init_file="$1"
  local gogc="$2"
  local memlimit="$3"
  local maxprocs="$4"
  local label="$5"

  if [ ! -f "$init_file" ]; then
    echo "::warning::未找到 ${label} init 脚本: ${init_file}，跳过内存参数注入"
    return 0
  fi

  if grep -q 'GOMEMLIMIT=' "$init_file"; then
    echo "ℹ️ ${label} init 脚本已含 GOMEMLIMIT，跳过重复注入"
    return 0
  fi

  if grep -q 'procd_close_instance' "$init_file"; then
    sed -i "s|^\([[:space:]]*\)procd_close_instance|\1procd_append_param env GOMAXPROCS=${maxprocs} GOGC=${gogc} GOMEMLIMIT=${memlimit}\n\1procd_close_instance|" "$init_file"
    if grep -q "GOMEMLIMIT=${memlimit}" "$init_file"; then
      echo "✅ 已向 ${label} 注入内存控制: GOMAXPROCS=${maxprocs} GOGC=${gogc} GOMEMLIMIT=${memlimit}"
    else
      echo "::error::向 ${init_file} 注入 GOMEMLIMIT 失败"
      exit 1
    fi
  else
    echo "::warning::${init_file} 中未匹配到 procd_close_instance，请人工核对上游脚本格式"
  fi
}

# Tailscale：将 Go 堆驻留压至 28MiB 以内，并发线程限制为 2（上游已含 TS_NO_LOGS_NO_SUPPORT=true）
inject_go_memlimit "feeds/packages/net/tailscale/files/tailscale.init" "15" "28MiB" "2" "tailscale"

# Cloudflared（Cloudflare 零信任隧道）：将 Go 堆驻留压至 24MiB 以内，配合默认 http2 协议大幅降低内存
inject_go_memlimit "feeds/packages/net/cloudflared/files/cloudflared.init" "15" "24MiB" "2" "cloudflared"

# ---------------------------------------------------------
# 2.5 修复 ttyd 1.7.7 在 libwebsockets 5.1.0 下启动 50ms 后立即退出的上游 Bug
#     (OpenWrt packages issue #31418 / commit 44a872e35d51fd81ec82a93bff21411f7c95608c)
#     lyq1996 锁定的 packages commit 含 libwebsockets 5.1.0，但早于 ttyd 修复合入时间。
# ---------------------------------------------------------
TTYD_PKG_DIR="feeds/packages/utils/ttyd"
TTYD_PATCH_SRC="${GITHUB_WORKSPACE}/patches/ttyd/110-run-libuv-loop-directly.patch"
if [ -d "$TTYD_PKG_DIR" ] && [ -f "$TTYD_PATCH_SRC" ]; then
  if grep -rq 'uv_run(server->loop' "$TTYD_PKG_DIR/patches" 2>/dev/null; then
    echo "ℹ️ ttyd 上游已包含 libwebsockets 5.1 修复补丁，跳过"
  else
    mkdir -p "$TTYD_PKG_DIR/patches"
    cp -f "$TTYD_PATCH_SRC" "$TTYD_PKG_DIR/patches/110-run-libuv-loop-directly.patch"
    echo "✅ 已合入 ttyd libwebsockets 5.1 修复补丁 (OpenWrt #31418)"
  fi
fi

# ---------------------------------------------------------
# 3. 校验 files/ 定制覆盖层权限与 OTA 版本/仓库信息写入
# ---------------------------------------------------------
if [ -d "files/etc/uci-defaults" ]; then
  chmod +x files/etc/uci-defaults/*
  echo "✅ 已赋予 uci-defaults 可执行权限:"
  ls -l files/etc/uci-defaults/
fi

for f in files/usr/sbin/rtl9617c-ota files/usr/share/rpcd/ucode/luci.rtl9617c-ota; do
  if [ -f "$f" ]; then
    chmod +x "$f"
    echo "✅ 已赋予可执行权限: $f"
  fi
done

if [ -n "${RELEASE_TAG:-}" ]; then
  mkdir -p files/etc
  printf '%s\n' "$RELEASE_TAG" > files/etc/rtl9617c-ota-version
  echo "✅ 已写入固件 OTA 版本号: ${RELEASE_TAG}"
fi

if [ -n "${GITHUB_REPOSITORY:-}" ] && [ -f "files/etc/config/rtl9617c_ota" ]; then
  sed -i "s|option repo .*|option repo '${GITHUB_REPOSITORY}'|" files/etc/config/rtl9617c_ota
  echo "✅ 已绑定 OTA 默认仓库: ${GITHUB_REPOSITORY}"
fi

if [ -f "files/etc/sysctl.d/99-rtl9617c-memopt.conf" ]; then
  echo "✅ 内核内存调优配置已就绪: files/etc/sysctl.d/99-rtl9617c-memopt.conf"
else
  echo "::warning::未找到 files/etc/sysctl.d/99-rtl9617c-memopt.conf"
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
