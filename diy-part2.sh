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
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"
if [ -f "$CFG" ]; then
  sed -i "s/option timezone.*/option timezone 'CST-8'/" "$CFG"
  sed -i "s/option zonename.*/option zonename 'Asia\/Shanghai'/" "$CFG"
  echo "✅ 默认时区已设为 CST-8 / Asia/Shanghai"
else
  echo "::warning::未找到 $CFG，跳过时区修改"
fi

# ---------------------------------------------------------
# 2. 为 Go 守护进程注入运行时内存上限（极大降低 RSS 峰值）
#    使用 procd_append_param env，避免覆盖上游已有的 procd_set_param env 变量
# ---------------------------------------------------------
inject_go_memlimit() {
  local init_file="$1"
  local gogc="$2"
  local memlimit="$3"
  local label="$4"

  if [ ! -f "$init_file" ]; then
    echo "::warning::未找到 ${label} init 脚本: ${init_file}，跳过内存参数注入"
    return 0
  fi

  if grep -q 'GOMEMLIMIT=' "$init_file"; then
    echo "ℹ️ ${label} init 脚本已含 GOMEMLIMIT，跳过重复注入"
    return 0
  fi

  if grep -q 'procd_set_param command' "$init_file"; then
    sed -i "/procd_set_param command/a\\	procd_append_param env GOGC=${gogc} GOMEMLIMIT=${memlimit}" "$init_file"
    if grep -q "GOMEMLIMIT=${memlimit}" "$init_file"; then
      echo "✅ 已向 ${label} 注入内存控制: GOGC=${gogc} GOMEMLIMIT=${memlimit}"
    else
      echo "::error::向 ${init_file} 注入 GOMEMLIMIT 失败"
      exit 1
    fi
  else
    echo "::warning::${init_file} 中未匹配到 procd_set_param command，请人工核对上游脚本格式"
  fi
}

# Tailscale：将 Go 堆驻留压至 32MiB 以内（嵌入式路由推荐值，兼顾组网/子网路由稳定性）
inject_go_memlimit "feeds/packages/net/tailscale/files/tailscale.init" "20" "32MiB" "tailscale"

# Cloudflared（Cloudflare 零信任隧道）：将 Go 堆驻留压至 28MiB 以内
inject_go_memlimit "feeds/packages/net/cloudflared/files/cloudflared.init" "20" "28MiB" "cloudflared"

# ---------------------------------------------------------
# 3. 校验 files/ 定制覆盖层权限与完整性
# ---------------------------------------------------------
if [ -d "files/etc/uci-defaults" ]; then
  chmod +x files/etc/uci-defaults/*
  echo "✅ 已赋予 uci-defaults 可执行权限:"
  ls -l files/etc/uci-defaults/
fi

if [ -f "files/etc/sysctl.d/99-rtl9617c-memopt.conf" ]; then
  echo "✅ 内核内存调优配置已就绪: files/etc/sysctl.d/99-rtl9617c-memopt.conf"
else
  echo "::warning::未找到 files/etc/sysctl.d/99-rtl9617c-memopt.conf"
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
