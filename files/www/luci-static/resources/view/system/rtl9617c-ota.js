'use strict';
'require view';
'require form';
'require rpc';
'require uci';
'require ui';
'require poll';

var callInfo = rpc.declare({
	object: 'luci.rtl9617c-ota',
	method: 'info'
});

var callCheck = rpc.declare({
	object: 'luci.rtl9617c-ota',
	method: 'check'
});

var callStartUpgrade = rpc.declare({
	object: 'luci.rtl9617c-ota',
	method: 'start_upgrade',
	params: [ 'force' ]
});

var callSyncCron = rpc.declare({
	object: 'luci.rtl9617c-ota',
	method: 'sync_cron'
});

function formatBytes(bytes) {
	if (!bytes || bytes <= 0) return '-';
	return (bytes / 1048576).toFixed(2) + ' MiB';
}

return view.extend({
	load: function() {
		return callInfo();
	},

	renderStatusTable: function(info) {
		var cached = info.cached || {};
		var progress = info.progress || {};
		var statusBadge;

		if (progress.state === 'flashing') {
			statusBadge = E('span', { style: 'color:#e67e22;font-weight:600;' }, '正在刷入并重启…');
		} else if (info.running) {
			statusBadge = E('span', { style: 'color:#3498db;font-weight:600;' }, progress.message || '升级任务运行中…');
		} else if (cached.has_update) {
			statusBadge = E('span', { style: 'color:#27ae60;font-weight:600;' }, '发现新版本：' + cached.latest_version);
		} else if (cached.latest_version) {
			statusBadge = E('span', { style: 'color:#7f8c8d;font-weight:600;' }, '已是最新版本');
		} else {
			statusBadge = E('span', { style: 'color:#7f8c8d;' }, '尚未检查更新');
		}

		var rows = [
			[ '当前设备 / Profile', (info.board || '-') + ' (' + (info.profile || '-') + ')' ],
			[ '当前固件版本', info.current_version || 'unknown' ],
			[ '最新 Release 版本', cached.latest_version ? (cached.latest_version + (cached.published_at ? ' (' + cached.published_at + ')' : '')) : '点击「立即检查更新」获取' ],
			[ '匹配固件文件', cached.asset_name ? (cached.asset_name + ' · ' + formatBytes(cached.asset_size)) : '-' ],
			[ '最近拉取通道', cached.via || '-' ],
			[ '当前状态', statusBadge ]
		];

		if (progress.message) {
			rows.push([ '任务进度', progress.message + (progress.updated_at ? ' [' + progress.updated_at + ']' : '') ]);
		}

		var table = E('table', { 'class': 'table' });
		rows.forEach(function(r) {
			table.appendChild(E('tr', { 'class': 'tr' }, [
				E('td', { 'class': 'td left', style: 'width:28%;font-weight:600;' }, r[0]),
				E('td', { 'class': 'td left' }, r[1])
			]));
		});
		return table;
	},

	render: function(info) {
		var self = this;
		var statusBox = E('div', { id: 'ota-status-box' }, [ this.renderStatusTable(info) ]);
		var btnCheck, btnUpgrade, btnForce;

		var refreshStatus = function() {
			return callInfo().then(function(latest) {
				info = latest;
				statusBox.innerHTML = '';
				statusBox.appendChild(self.renderStatusTable(latest));
				if (btnUpgrade) {
					var canUpgrade = !latest.running && latest.cached && latest.cached.asset_name;
					btnUpgrade.disabled = !canUpgrade || !latest.cached.has_update;
					btnForce.disabled = !canUpgrade;
				}
			});
		};

		btnCheck = E('button', {
			'class': 'btn cbi-button cbi-button-action',
			'click': ui.createHandlerFn(this, function() {
				btnCheck.disabled = true;
				return callCheck().then(function(res) {
					btnCheck.disabled = false;
					if (!res || !res.ok) {
						ui.addNotification(null, E('p', {}, (res && res.error) ? res.error : '检查更新失败'), 'error');
					} else if (res.has_update) {
						ui.addNotification(null, E('p', {}, '发现新版本：' + res.latest_version + '（' + res.asset_name + '）'), 'info');
					} else {
						ui.addNotification(null, E('p', {}, '当前固件已是最新版本（' + res.current_version + '）'), 'info');
					}
					return refreshStatus();
				}).catch(function(err) {
					btnCheck.disabled = false;
					ui.addNotification(null, E('p', {}, '检查更新异常：' + err.message), 'error');
				});
			})
		}, '立即检查更新');

		var triggerUpgrade = function(force) {
			var cached = info.cached || {};
			if (!cached.asset_name) {
				ui.addNotification(null, E('p', {}, '请先点击「立即检查更新」确认匹配固件'), 'warning');
				return;
			}
			ui.showModal('确认 OTA 固件升级', [
				E('p', {}, '即将下载并刷入：' + cached.asset_name + '（版本 ' + cached.latest_version + '）。'),
				E('p', {}, '升级前将自动执行 SHA256 完整性校验与 sysupgrade -T 机型预检，校验通过后自动重启。刷机过程约 2~3 分钟，请勿断电！'),
				E('div', { 'class': 'right' }, [
					E('button', { 'class': 'btn', 'click': ui.hideModal }, '取消'),
					' ',
					E('button', {
						'class': 'btn cbi-button-negative',
						'click': function() {
							ui.hideModal();
							callStartUpgrade(!!force).then(function(r) {
								if (!r || !r.ok) {
									ui.addNotification(null, E('p', {}, (r && r.error) || '启动升级失败'), 'error');
								} else {
									ui.addNotification(null, E('p', {}, '已启动后台下载与校验，请观察上方任务进度…'), 'info');
								}
								refreshStatus();
							});
						}
					}, '确认升级')
				])
			]);
		};

		btnUpgrade = E('button', {
			'class': 'btn cbi-button cbi-button-positive',
			'disabled': !(info.cached && info.cached.has_update && info.cached.asset_name) || info.running,
			'click': function() { triggerUpgrade(false); }
		}, '下载并升级至最新版');

		btnForce = E('button', {
			'class': 'btn cbi-button cbi-button-neutral',
			'disabled': !(info.cached && info.cached.asset_name) || info.running,
			'click': function() { triggerUpgrade(true); }
		}, '强制重刷最新 Release');

		poll.add(function() {
			if (info && (info.running || (info.progress && info.progress.state === 'downloading' || info.progress && info.progress.state === 'verifying'))) {
				return refreshStatus();
			}
			return Promise.resolve();
		}, 3);

		var m = new form.Map('rtl9617c_ota', 'OTA 固件在线升级',
			'基于 GitHub Releases 的零常驻内存 OTA 升级模块（仅在点击检查或 cron 定时触发时运行，空闲占 0 MB 内存；升级前强制校验 SHA256 与机型兼容性）。');

		var s = m.section(form.NamedSection, 'main', 'ota', '升级策略与源配置');
		s.anonymous = false;
		s.addremove = false;

		var o;
		o = s.option(form.Value, 'repo', 'GitHub 仓库（owner/repo）');
		o.default = 'xxccp/Actions-OpenWrt-RTL9617C';
		o.rmempty = false;

		o = s.option(form.Value, 'mirror', 'GitHub 加速代理镜像（防墙推荐）',
			'防止 GitHub / API 被墙导致无法检查与下载。支持下拉选择常用公共镜像，或手填自建 Cloudflare Worker 加速域名（留空则不走镜像）。');
		o.value('https://gh-proxy.com/', 'https://gh-proxy.com/（推荐）');
		o.value('https://ghfast.top/', 'https://ghfast.top/');
		o.value('https://ghproxy.net/', 'https://ghproxy.net/');
		o.value('https://v6.gh-proxy.org/', 'https://v6.gh-proxy.org/');
		o.value('', '留空（不使用加速镜像）');
		o.default = 'https://gh-proxy.com/';
		o.rmempty = true;

		o = s.option(form.Flag, 'mirror_fallbacks', '启用多镜像自动容灾切换',
			'开启后，当首选镜像超时或不可用时，按序自动尝试其余内置 GitHub 代理镜像并最终回退直连。');
		o.default = '1';

		o = s.option(form.Value, 'proxy', 'HTTP / SOCKS5 代理地址（可选）',
			'若局域网内已有代理服务，可填如 http://192.168.1.2:7890 或 socks5h://127.0.0.1:10808，填写后将优先通过该代理访问 GitHub。');
		o.placeholder = 'http://192.168.1.2:7890';
		o.rmempty = true;

		o = s.option(form.Flag, 'keep_config', '升级时保留配置',
			'推荐开启，保留宽带拨号、Wi-Fi、Tailscale、Cloudflared、OxiDNS 等全部配置。');
		o.default = '1';

		o = s.option(form.Flag, 'auto_check', '启用定时检查更新',
			'按下方 Cron 计划自动检查新版本（通过系统 cron 触发，零常驻内存）。');
		o.default = '1';

		o = s.option(form.Flag, 'auto_upgrade', '启用全自动无人值守 OTA 升级',
			'开启后，定时检查发现新版本且通过 SHA256 + 机型双重校验时将自动下载并刷机重启。');
		o.default = '0';

		o = s.option(form.Value, 'check_cron', '定时检查计划（Cron 表达式）',
			'默认 30 4 * * 6 表示每周六凌晨 04:30（对应 Actions 每周六 01:00 自动出包完成之后）。');
		o.default = '30 4 * * 6';
		o.rmempty = false;

		this.handleSaveApply = function(ev, mode) {
			return m.save().then(function() {
				return uci.apply(10);
			}).then(function() {
				return callSyncCron();
			}).then(function() {
				ui.addNotification(null, E('p', {}, 'OTA 配置已保存并同步定时任务'), 'info');
				return refreshStatus();
			});
		};

		return m.render().then(function(mapEl) {
			var headerCard = E('div', { 'class': 'cbi-section' }, [
				E('h3', {}, '版本状态与一键升级'),
				statusBox,
				E('div', { style: 'margin-top:12px;display:flex;gap:8px;flex-wrap:wrap;' }, [
					btnCheck, btnUpgrade, btnForce
				])
			]);
			mapEl.insertBefore(headerCard, mapEl.firstChild.nextSibling);
			return mapEl;
		});
	}
});
