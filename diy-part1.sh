#!/bin/bash
#
# File name: diy-part1.sh
# Description: RTL9617C OpenWrt DIY script part 1（在 feeds update 之前运行，cwd = openwrt 根目录）
#
# 职责：
#   1. 修正上游 image/Makefile 潜在的 conntrack-tools 包名拼写问题（兼容 ImmortalWrt 树）
#   2. 确保 feeds.conf.default 包含 rtl9617c / rtl9617c_toys 聚合源
#   3. 注册 Vantage 主题官方 feed（anothaDev/luci-theme-vantage）
#   4. 拉取 OxiDNS LuCI 管理界面（svenshi/luci-app-oxidns）至 package/custom
#

set -euo pipefail

echo "=========================================="
echo "加载定制 feeds 与外部插件 (diy-part1.sh)"
echo "=========================================="

# 1. 兼容 crysister/rtl9617c-immortalwrt：修正 conntrack-tools -> conntrack
for IMG_MK in target/linux/taurus/image/Makefile target/linux/rtl9617c/image/Makefile; do
  if [ -f "$IMG_MK" ] && grep -qw 'conntrack-tools' "$IMG_MK"; then
    sed -i 's/\bconntrack-tools\b/conntrack/g' "$IMG_MK"
    echo "✅ 已修正 $IMG_MK 中的 conntrack-tools -> conntrack"
  fi
done

# 2. 兜底确保 RTL9617C 两个官方聚合源均已登记在 feeds.conf.default
if ! grep -qE '^src-git[[:space:]]+rtl9617c[[:space:]]' feeds.conf.default; then
  echo "src-git rtl9617c https://github.com/crysister/rtl9617c-packages.git;main" >> feeds.conf.default
  echo "✅ 已补加 rtl9617c feed"
fi
if ! grep -qE '^src-git[[:space:]]+rtl9617c_toys[[:space:]]' feeds.conf.default; then
  echo "src-git rtl9617c_toys https://github.com/crysister/rtl9617c-toys.git;main" >> feeds.conf.default
  echo "✅ 已补加 rtl9617c_toys feed"
fi

# 3. 接入 Vantage 主题与仪表盘官方 feed（标准多包仓库：luci-theme-vantage / luci-app-vantage*）
if ! grep -qE '^src-git[[:space:]]+vantage[[:space:]]' feeds.conf.default; then
  echo "src-git vantage https://github.com/anothaDev/luci-theme-vantage.git;main" >> feeds.conf.default
  echo "✅ 已追加 Vantage 主题 feed: anothaDev/luci-theme-vantage"
fi

# 4. 拉取 OxiDNS LuCI 插件（svenshi/luci-app-oxidns）
#    该仓库根目录直接包含标准 Makefile（include $(TOPDIR)/feeds/luci/luci.mk），
#    直接放入 package/custom/luci-app-oxidns 即可被 OpenWrt 构建系统无缝索引。
PKG_DIR="package/custom"
mkdir -p "$PKG_DIR"

OXIDNS_DIR="$PKG_DIR/luci-app-oxidns"
rm -rf "$OXIDNS_DIR"
echo "--- git clone https://github.com/svenshi/luci-app-oxidns -> $OXIDNS_DIR ---"
git clone --depth 1 -b main https://github.com/svenshi/luci-app-oxidns.git "$OXIDNS_DIR"
rm -rf "$OXIDNS_DIR/.git"

if [ ! -f "$OXIDNS_DIR/Makefile" ]; then
  echo "::error::$OXIDNS_DIR/Makefile 不存在，luci-app-oxidns 拉取失败或上游目录结构变化"
  exit 1
fi
echo "✅ 已就绪: luci-app-oxidns"

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
