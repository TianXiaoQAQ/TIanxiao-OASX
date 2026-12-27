import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/intl.dart';
import 'package:oasx/api/api_client.dart';
import 'package:url_launcher/url_launcher.dart';

class _ResourceMeta {
  const _ResourceMeta(this.key, this.label, this.fallbackIcon, this.tint);

  final String key;
  final String label;
  final IconData fallbackIcon;
  final Color tint;
}

class _ResourceGroup {
  const _ResourceGroup(
    this.id,
    this.title,
    this.items, {
    this.collapsible = false,
  });

  final String id;
  final String title;
  final List<_ResourceMeta> items;
  final bool collapsible;
}

const List<_ResourceGroup> _kPrimaryGroups = [
  _ResourceGroup('basic', '基础资源', [
    _ResourceMeta('jade', '勾玉', Icons.auto_awesome_rounded, Color(0xFF7B61FF)),
    _ResourceMeta('coin', '金币', Icons.monetization_on_rounded, Color(0xFFD99000)),
    _ResourceMeta('ap', '体力', Icons.bolt_rounded, Color(0xFF1F9D73)),
    _ResourceMeta(
      'mystery_amulet',
      '神秘的符咒',
      Icons.confirmation_number_rounded,
      Color(0xFF2B6CB0),
    ),
    _ResourceMeta('honor', '荣誉', Icons.military_tech_rounded, Color(0xFF805AD5)),
    _ResourceMeta(
      'foolery_pass',
      '百鬼夜行门票',
      Icons.local_activity_rounded,
      Color(0xFFC05621),
    ),
  ]),
  _ResourceGroup(
    'cards',
    '结界卡',
    [
      _ResourceMeta('card_douyu_5', '5星斗鱼', Icons.water_drop_rounded, Color(0xFF0EA5E9)),
      _ResourceMeta('card_douyu_6', '6星斗鱼', Icons.water_drop_rounded, Color(0xFF0284C7)),
      _ResourceMeta('card_taigu_5', '5星太鼓', Icons.album_rounded, Color(0xFFF59E0B)),
      _ResourceMeta('card_taigu_6', '6星太鼓', Icons.album_rounded, Color(0xFFD97706)),
    ],
    collapsible: true,
  ),
  _ResourceGroup(
    'daruma',
    '黑蛋',
    [
      _ResourceMeta('black_daruma', '黑蛋', Icons.egg_rounded, Color(0xFF374151)),
      _ResourceMeta(
        'black_daruma_shard',
        '黑蛋碎片',
        Icons.grain_rounded,
        Color(0xFF6B7280),
      ),
    ],
    collapsible: true,
  ),
  _ResourceGroup(
    'scrolls',
    '绘卷',
    [
      _ResourceMeta('scroll_large', '大绘卷', Icons.menu_book_rounded, Color(0xFF9333EA)),
      _ResourceMeta('scroll_medium', '中绘卷', Icons.auto_stories_rounded, Color(0xFF7C3AED)),
      _ResourceMeta('scroll_small', '小绘卷', Icons.description_rounded, Color(0xFF6366F1)),
    ],
    collapsible: true,
  ),
];

const List<_ResourceMeta> _kExtraResources = [
  _ResourceMeta('skin_token', '皮肤券', Icons.style_rounded, Color(0xFFDB2777)),
  _ResourceMeta('sp_skin_token', 'SP皮肤券', Icons.style_rounded, Color(0xFF9333EA)),
  _ResourceMeta('medal', '个人勋章', Icons.shield_rounded, Color(0xFFD97706)),
  _ResourceMeta('realm_raid_pass', '突破券', Icons.flag_rounded, Color(0xFFDC2626)),
  _ResourceMeta('contrib', '功勋', Icons.stars_rounded, Color(0xFFCA8A04)),
  _ResourceMeta('auto_point', '樱饼', Icons.cookie_rounded, Color(0xFFEC4899)),
  _ResourceMeta('scale', '御魂蛇皮', Icons.hexagon_rounded, Color(0xFF64748B)),
  _ResourceMeta('reverse_scale', '金蛇皮', Icons.hexagon_rounded, Color(0xFFEAB308)),
  _ResourceMeta('demon_soul', '逢魔之魂', Icons.local_fire_department_rounded, Color(0xFF9A3412)),
  _ResourceMeta('broken_amulet', '破碎的符咒', Icons.receipt_long_rounded, Color(0xFF78716C)),
  _ResourceMeta('ar_amulet', '现世符咒', Icons.confirmation_number_rounded, Color(0xFF7C3AED)),
  _ResourceMeta('challenge_pass', '挑战券', Icons.confirmation_num_rounded, Color(0xFF0D9488)),
  _ResourceMeta('totem_pass', '御灵境之钥', Icons.vpn_key_rounded, Color(0xFF0284C7)),
  _ResourceMeta('friendship', '友情点', Icons.favorite_rounded, Color(0xFFE11D48)),
  _ResourceMeta('s_jade', '魂玉', Icons.diamond_rounded, Color(0xFF0284C7)),
  _ResourceMeta('ofuda', '御札', Icons.description_rounded, Color(0xFF3B82F6)),
  _ResourceMeta('gold_ofuda', '金御札', Icons.card_giftcard_rounded, Color(0xFFB45309)),
];

const List<int> _kAutoRefreshOptions = [0, 1440];
const int _kDefaultAutoRefreshMinutes = 1440;
const String _kPrefAutoRefreshMinutes = 'resources_panel_auto_refresh_min_v2';
const String _kPrefExtrasExpanded = 'resources_panel_extras_expanded';
const String _kPrefGroupExpandedPrefix = 'resources_panel_group_expanded_';

const Color _kDeltaUpColor = Color(0xFF16A34A);
const Color _kDeltaDownColor = Color(0xFFDC2626);
const Color _kStatusReadyColor = Color(0xFF16A34A);
const Color _kStatusOfflineColor = Color(0xFF9CA3AF);
const Color _kStatusErrorColor = Color(0xFFDC2626);

final NumberFormat _kIntFormat = NumberFormat('#,##0');

/// Displays grouped account resources, live probe indicator, auto-refresh,
/// yesterday delta arrows, collapsible extra currencies, and live realm cards.
class ResourcesPanel extends StatefulWidget {
  const ResourcesPanel({super.key, required this.scriptName});

  final String scriptName;

  @override
  State<ResourcesPanel> createState() => _ResourcesPanelState();
}

class _ResourcesPanelState extends State<ResourcesPanel> {
  final ApiClient _api = ApiClient();
  final GetStorage _storage = GetStorage();

  bool _loading = false;
  bool _reading = false;
  String? _statusMessage;
  bool _statusIsError = false;
  Timer? _statusDismissTimer;

  bool _probeLoading = false;
  bool? _probeReady;
  String _probeTooltip = '正在探测游戏直连状态…';

  Timer? _autoRefreshTimer;
  Timer? _countdownTimer;
  int _autoRefreshMinutes = _kDefaultAutoRefreshMinutes;
  bool _extrasExpanded = false;
  final Map<String, bool> _groupExpanded = <String, bool>{};

  String _serial = '';
  String _profile = '';
  String _capturedAt = '';
  String _sourceLabel = '';
  String _deltaBaselineLabel = '';

  List<_ResourceGroupEntries> _groups = const [];
  List<_ResourceEntry> _extraEntries = const [];
  Map<String, dynamic> _realmCards = const {};

  @override
  void initState() {
    super.initState();
    _autoRefreshMinutes = _readSavedAutoRefresh();
    _extrasExpanded = _storage.read(_kPrefExtrasExpanded) == true;
    for (final group in _kPrimaryGroups) {
      if (group.collapsible) {
        final saved = _storage.read('$_kPrefGroupExpandedPrefix${group.id}');
        _groupExpanded[group.id] = saved == true;
      }
    }
    _restartAutoRefreshTimer();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant ResourcesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scriptName.trim() != widget.scriptName.trim()) {
      _clearStatusBanner();
      setState(() {
        _serial = '';
        _profile = '';
        _capturedAt = '';
        _sourceLabel = '';
        _deltaBaselineLabel = '';
        _groups = const [];
        _extraEntries = const [];
        _realmCards = const {};
        _probeReady = null;
        _probeTooltip = '正在探测游戏直连状态…';
      });
      _stopCountdownTimer();
      _loadData();
    }
  }

  @override
  void dispose() {
    _statusDismissTimer?.cancel();
    _autoRefreshTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  int _readSavedAutoRefresh() {
    final raw = _storage.read(_kPrefAutoRefreshMinutes);
    if (raw is int && _kAutoRefreshOptions.contains(raw)) {
      return raw;
    }
    return _kDefaultAutoRefreshMinutes;
  }

  String _formatAutoRefreshText(int minutes, {bool shortLabel = false}) {
    if (minutes <= 0) {
      return shortLabel ? '手动' : '关闭自动读取';
    }
    if (minutes == 1440) {
      return shortLabel ? '自动 24h' : '每 24 小时';
    }
    if (minutes % 60 == 0) {
      final hours = minutes ~/ 60;
      return shortLabel ? '自动 ${hours}h' : '每 $hours 小时';
    }
    return shortLabel ? '自动 ${minutes}m' : '每 $minutes 分钟';
  }

  void _setAutoRefreshMinutes(int minutes) {
    if (_autoRefreshMinutes == minutes) {
      return;
    }
    setState(() => _autoRefreshMinutes = minutes);
    _storage.write(_kPrefAutoRefreshMinutes, minutes);
    _restartAutoRefreshTimer();
    if (minutes > 0) {
      _showStatus('已开启${_formatAutoRefreshText(minutes)}自动读取');
    } else {
      _showStatus('已关闭自动读取');
    }
  }

  void _restartAutoRefreshTimer() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
    if (_autoRefreshMinutes <= 0) {
      return;
    }
    _autoRefreshTimer = Timer.periodic(
      Duration(minutes: _autoRefreshMinutes),
      (_) {
        if (!mounted || _reading || _loading) {
          return;
        }
        _runLiveRead(fromAutoTimer: true);
      },
    );
  }

  void _syncCountdownTimer() {
    final hasActiveRealm = ['own', 'foster'].any((key) {
      final row = _asMap(_realmCards[key]);
      final endsAt = row['ends_at'];
      return row['active'] == true && endsAt is num && endsAt > 0;
    });
    if (hasActiveRealm) {
      _countdownTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else {
      _stopCountdownTimer();
    }
  }

  void _stopCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  void _showStatus(String message, {bool isError = false}) {
    _statusDismissTimer?.cancel();
    _statusDismissTimer = null;
    if (!mounted) {
      return;
    }
    setState(() {
      _statusMessage = message;
      _statusIsError = isError;
    });
    if (!isError) {
      _statusDismissTimer = Timer(const Duration(seconds: 4), () {
        if (mounted && !_statusIsError && _statusMessage == message) {
          setState(() => _statusMessage = null);
        }
      });
    }
  }

  void _clearStatusBanner() {
    _statusDismissTimer?.cancel();
    _statusDismissTimer = null;
    if (mounted) {
      setState(() {
        _statusMessage = null;
        _statusIsError = false;
      });
    }
  }

  Future<void> _loadData({bool silent = false}) async {
    final config = widget.scriptName.trim();
    if (!silent && mounted) {
      setState(() => _loading = true);
    }
    try {
      final liveResp = await _api.getWorkbenchAssetsLive(config);
      if (!mounted || widget.scriptName.trim() != config) {
        return;
      }
      _applyData(liveResp);
      _probeLiveStatus(serial: _serial);
    } catch (e) {
      if (!mounted || widget.scriptName.trim() != config) {
        return;
      }
      _showStatus('读取资源失败：$e', isError: true);
    } finally {
      if (mounted && !silent) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _probeLiveStatus({String serial = ''}) async {
    if (_probeLoading) {
      return;
    }
    final config = widget.scriptName.trim();
    setState(() => _probeLoading = true);
    try {
      final status = await _api.getWorkbenchPazLiveStatus(serial: serial);
      if (!mounted || widget.scriptName.trim() != config) {
        return;
      }
      if (status == null) {
        setState(() {
          _probeReady = false;
          _probeTooltip = '后端状态探测接口不可用，请确认 OAS 后端已重启到最新版本';
        });
        return;
      }
      final mumu = _asMap(status['mumu']);
      final desktop = _asMap(status['desktop']);
      final hasFrida = status['frida_installed'] == true;
      final recommended = _nonEmpty(status['recommended_target']) ?? '';
      final mumuAvailable = mumu['available'] == true;
      final mumuGame = mumu['game_running'] == true;
      final mumuFrida =
          mumu['frida_running'] == true || mumu['frida_binary'] == true;
      final mumuReady = mumuAvailable && mumuGame && mumuFrida;
      final desktopProcs = desktop['processes'] is List
          ? (desktop['processes'] as List).length
          : 0;
      final desktopReady = desktop['available'] == true || desktopProcs > 0;
      final ready = hasFrida && (recommended.isNotEmpty || mumuReady || desktopReady);

      final details = <String>[
        if (!hasFrida) '缺少 Frida 运行环境（无法直连）',
      ];
      if (mumu.isNotEmpty) {
        final s = _nonEmpty(mumu['serial']) ?? 'MuMu';
        final String mumuText;
        if (!mumuAvailable) {
          mumuText = _nonEmpty(mumu['error']) ?? '未连接';
        } else if (!mumuGame) {
          mumuText = '已连接，但游戏未运行';
        } else if (!mumuFrida) {
          mumuText = '游戏运行中，但未检测到 frida-server';
        } else {
          mumuText = '可直连';
        }
        details.add('模拟器($s)：$mumuText');
      }
      if (desktop.isNotEmpty) {
        details.add(
          '桌面端：${desktopReady ? "可直连（$desktopProcs 个进程）" : "未检测到游戏进程"}',
        );
      }
      setState(() {
        _probeReady = ready;
        _probeTooltip = details.isEmpty
            ? (ready ? '直连通道已就绪' : '未检测到可直连的游戏进程')
            : details.join('\n');
      });
    } catch (e) {
      if (!mounted || widget.scriptName.trim() != config) {
        return;
      }
      setState(() {
        _probeReady = false;
        _probeTooltip = '直连状态探测失败：$e';
      });
    } finally {
      if (mounted) {
        setState(() => _probeLoading = false);
      }
    }
  }

  void _applyData(Map<String, dynamic>? liveResp) {
    final state = _asMap(liveResp?['state']);
    final live = _asMap(liveResp?['live']);
    final stateItems = _asMap(state['items']);
    final liveAssets = _asMap(live['assets']);
    final liveCurrencies = _asMap(live['currencies']);
    final extraCurrencies = _asMap(liveResp?['extra_currencies']);
    final metaExtras = _asMap(_asMap(state['meta'])['extras']);

    final yesterdayDelta = _pickNonEmptyMap([
      _asMap(liveResp?['yesterday_delta']),
      _asMap(state['yesterday_delta']),
      _asMap(live['yesterday_delta']),
    ]);
    final deltaMap = _asMap(yesterdayDelta['deltas']);
    final baselineDate = _nonEmpty(yesterdayDelta['baseline_date']) ?? '';
    final isYesterday = yesterdayDelta['is_yesterday'] == true;
    final String deltaBaselineLabel;
    if (baselineDate.isNotEmpty) {
      final shortDate =
          baselineDate.length >= 10 ? baselineDate.substring(5, 10) : baselineDate;
      deltaBaselineLabel = isYesterday ? '较昨日' : '较 $shortDate';
    } else {
      deltaBaselineLabel = '';
    }

    final serial =
        _nonEmpty(liveResp?['serial_for_config']) ??
        _nonEmpty(state['serial']) ??
        _nonEmpty(live['serial']) ??
        '';
    final profile =
        _nonEmpty(state['profile']) ?? _nonEmpty(live['profile']) ?? '';
    final capturedAt =
        _nonEmpty(state['captured_at']) ?? _nonEmpty(live['captured_at']) ?? '';

    int? resolveDelta(String key, Map<String, dynamic> item) {
      final direct = _toInt(item['delta_yesterday']);
      if (direct != null) {
        return direct;
      }
      final fromMap = _toInt(deltaMap[key]);
      if (fromMap != null) {
        return fromMap;
      }
      if (key == 'ap') {
        return _toInt(deltaMap['action_point']);
      }
      return null;
    }

    _ResourceEntry? buildPrimaryEntry(_ResourceMeta meta) {
      final item = _asMap(stateItems[meta.key]);
      final deltaVal = resolveDelta(meta.key, item);
      dynamic rawVal;
      if (item.isNotEmpty && item['value'] != null) {
        rawVal = item['value'];
      } else if (liveCurrencies[meta.key] != null) {
        rawVal = liveCurrencies[meta.key];
      } else if (meta.key == 'mystery_amulet' && liveAssets['ofuda'] != null) {
        rawVal = liveAssets['ofuda'];
      } else {
        rawVal = liveAssets[meta.key];
      }
      if (rawVal == null) {
        return null;
      }
      final numeric = _toInt(rawVal);
      return _ResourceEntry(
        meta: meta,
        numericValue: numeric,
        displayValue:
            numeric != null ? _formatCompact(numeric) : rawVal.toString(),
        exactValue:
            numeric != null ? _kIntFormat.format(numeric) : rawVal.toString(),
        deltaYesterday: deltaVal,
      );
    }

    final groups = <_ResourceGroupEntries>[];
    var totalPrimary = 0;
    for (final group in _kPrimaryGroups) {
      final entries = <_ResourceEntry>[];
      for (final meta in group.items) {
        final entry = buildPrimaryEntry(meta);
        if (entry != null) {
          entries.add(entry);
        }
      }
      if (entries.isNotEmpty) {
        totalPrimary += entries.length;
        groups.add(
          _ResourceGroupEntries(
            group.id,
            group.title,
            entries,
            collapsible: group.collapsible,
          ),
        );
      }
    }

    final extraEntries = <_ResourceEntry>[];
    final seenExtra = <String>{};
    for (final meta in _kExtraResources) {
      final val = extraCurrencies[meta.key] ??
          metaExtras[meta.key] ??
          liveCurrencies[meta.key];
      if (val == null) {
        continue;
      }
      final numeric = _toInt(val);
      if (numeric == null) {
        continue;
      }
      seenExtra.add(meta.key);
      extraEntries.add(
        _ResourceEntry(
          meta: meta,
          numericValue: numeric,
          displayValue: _formatCompact(numeric),
          exactValue: _kIntFormat.format(numeric),
          deltaYesterday: _toInt(deltaMap[meta.key]),
        ),
      );
    }
    for (final entry in extraCurrencies.entries) {
      if (seenExtra.contains(entry.key)) {
        continue;
      }
      final numeric = _toInt(entry.value);
      if (numeric == null) {
        continue;
      }
      extraEntries.add(
        _ResourceEntry(
          meta: _ResourceMeta(
            entry.key,
            entry.key,
            Icons.inventory_2_rounded,
            const Color(0xFF64748B),
          ),
          numericValue: numeric,
          displayValue: _formatCompact(numeric),
          exactValue: _kIntFormat.format(numeric),
          deltaYesterday: _toInt(deltaMap[entry.key]),
        ),
      );
    }

    final rawSrc =
        _nonEmpty(state['last_source']) ?? _nonEmpty(live['source']) ?? '';
    final String sourceLabel;
    if (totalPrimary == 0 && extraEntries.isEmpty) {
      sourceLabel = '暂无数据';
    } else if (rawSrc == 'paz-live') {
      sourceLabel = '直连实时';
    } else if (rawSrc.contains('snapshot') || rawSrc.contains('paz')) {
      sourceLabel = '快照数据';
    } else {
      sourceLabel = '已读取';
    }

    final realmCards = _asMap(liveResp?['realm_cards']);
    setState(() {
      _serial = serial;
      _profile = profile;
      _capturedAt = capturedAt;
      _sourceLabel = sourceLabel;
      _deltaBaselineLabel = deltaBaselineLabel;
      _groups = groups;
      _extraEntries = extraEntries;
      _realmCards = realmCards;
    });
    _syncCountdownTimer();
  }

  Future<void> _runLiveRead({bool fromAutoTimer = false}) async {
    if (_reading) {
      return;
    }
    final config = widget.scriptName.trim();
    _statusDismissTimer?.cancel();
    setState(() {
      _reading = true;
      _statusMessage =
          fromAutoTimer ? '自动定时直连读取中…' : '正在直连游戏进程读取资源，请稍候…';
      _statusIsError = false;
    });
    try {
      final res = await _api.triggerWorkbenchLiveRead(
        config: config,
        serial: _serial,
      );
      if (!mounted || widget.scriptName.trim() != config) {
        return;
      }
      final ok = res['ok'] == true;
      final err = _nonEmpty(res['error']);
      if (ok) {
        _showStatus(
          '${fromAutoTimer ? "自动读取完成" : "直连读取完成"}（${_formatShortTime(_nonEmpty(res['captured_at']) ?? '')}）',
        );
      } else {
        _showStatus(err ?? '直连读取未完成', isError: true);
      }
      await _loadData(silent: true);
    } catch (e) {
      if (!mounted || widget.scriptName.trim() != config) {
        return;
      }
      _showStatus('直连读取请求失败：$e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _reading = false);
      }
    }
  }

  Future<void> _copySummary() async {
    final buf = StringBuffer();
    final titleParts = <String>[
      if (_profile.isNotEmpty) _profile,
      if (widget.scriptName.trim().isNotEmpty) widget.scriptName.trim(),
      if (_capturedAt.isNotEmpty) _formatShortTime(_capturedAt),
    ];
    buf.writeln('【阴阳师资源摘要】${titleParts.join(' · ')}');
    for (final group in _groups) {
      buf.writeln('\n${group.title}：');
      for (final item in group.entries) {
        final d = item.deltaYesterday;
        final deltaText = d == null || d == 0
            ? ''
            : '（${_deltaBaselineLabel.isNotEmpty ? _deltaBaselineLabel : '较昨日'} ${d > 0 ? '↑' : '↓'}${_kIntFormat.format(d.abs())}）';
        buf.writeln('- ${item.meta.label}：${item.exactValue}$deltaText');
      }
    }
    await Clipboard.setData(ClipboardData(text: buf.toString().trim()));
    _showStatus('已复制资源摘要到剪贴板');
  }

  Future<void> _openWebWorkbench() async {
    final uri = _api.buildWorkbenchUiUri(fragment: 'asset-sec');
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      _showStatus('无法打开浏览器，请手动访问 $uri', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasAnyData = _groups.isNotEmpty ||
        _extraEntries.isNotEmpty ||
        _realmCards['own'] is Map ||
        _realmCards['foster'] is Map;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildToolbar(colorScheme, textTheme),
        if (_statusMessage != null && _statusMessage!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.only(left: 10, right: 4, top: 4, bottom: 4),
            decoration: BoxDecoration(
              color: _statusIsError
                  ? colorScheme.errorContainer.withValues(alpha: 0.65)
                  : colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      _statusMessage!,
                      style: textTheme.bodySmall?.copyWith(
                        color: _statusIsError
                            ? colorScheme.onErrorContainer
                            : colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭提示',
                  onPressed: _clearStatusBanner,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: _statusIsError
                        ? colorScheme.onErrorContainer
                        : colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: _loading && !hasAnyData
              ? const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : !hasAnyData
              ? _buildEmptyState(colorScheme, textTheme)
              : _buildContent(colorScheme, textTheme),
        ),
      ],
    );
  }

  Widget _buildStatusDot(ColorScheme colorScheme) {
    final color = switch (_probeReady) {
      true => _kStatusReadyColor,
      false => _kStatusOfflineColor,
      null => _probeLoading ? colorScheme.primary : _kStatusOfflineColor,
    };
    final effectiveColor =
        _probeTooltip.contains('失败') ? _kStatusErrorColor : color;
    return Tooltip(
      message: _probeTooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: _probeLoading ? null : () => _probeLiveStatus(serial: _serial),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: _probeLoading
              ? SizedBox(
                  width: 9,
                  height: 9,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: colorScheme.primary,
                  ),
                )
              : Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: effectiveColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      if (_probeReady == true)
                        BoxShadow(
                          color: _kStatusReadyColor.withValues(alpha: 0.45),
                          blurRadius: 4,
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildToolbar(ColorScheme colorScheme, TextTheme textTheme) {
    final hasAnyData = _groups.isNotEmpty || _extraEntries.isNotEmpty;
    final subtitleParts = <String>[
      if (widget.scriptName.trim().isNotEmpty) widget.scriptName.trim(),
      if (_profile.isNotEmpty) _profile,
      if (_serial.isNotEmpty) _serial,
    ];
    final timeLineParts = <String>[
      if (_capturedAt.isNotEmpty) '更新于 ${_formatShortTime(_capturedAt)}',
      if (_deltaBaselineLabel.isNotEmpty)
        '$_deltaBaselineLabel增减'
      else if (hasAnyData)
        '今日首记',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildStatusDot(colorScheme),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                subtitleParts.isEmpty ? '资源面板' : subtitleParts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: !hasAnyData
                    ? colorScheme.surfaceContainerHighest
                    : colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _sourceLabel.isEmpty ? '待读取' : _sourceLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: !hasAnyData
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            FilledButton.tonalIcon(
              onPressed: _reading ? null : () => _runLiveRead(),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              icon: _reading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.bolt_rounded, size: 16),
              label: const Text('直连读取'),
            ),
            const SizedBox(width: 6),
            const Spacer(),
            IconButton(
              tooltip: '刷新快照与状态',
              onPressed: _loading ? null : () => _loadData(),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.refresh_rounded, size: 18),
            ),
            IconButton(
              tooltip: '复制资源摘要',
              onPressed: _groups.isEmpty ? null : _copySummary,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 17),
            ),
            IconButton(
              tooltip: '打开网页工作台/导入快照',
              onPressed: _openWebWorkbench,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.open_in_new_rounded, size: 17),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Expanded(
              child: Text(
                timeLineParts.isEmpty ? '待采集资源快照' : timeLineParts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 6),
            PopupMenuButton<int>(
              tooltip: '定时自动直连读取',
              initialValue: _autoRefreshMinutes,
              onSelected: _setAutoRefreshMinutes,
              itemBuilder: (context) => _kAutoRefreshOptions
                  .map(
                    (min) => PopupMenuItem<int>(
                      value: min,
                      child: Row(
                        children: [
                          Icon(
                            min == _autoRefreshMinutes
                                ? Icons.check_rounded
                                : Icons.schedule_rounded,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(_formatAutoRefreshText(min)),
                        ],
                      ),
                    ),
                  )
                  .toList(growable: false),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _autoRefreshMinutes > 0
                      ? colorScheme.primaryContainer.withValues(alpha: 0.6)
                      : colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 12,
                      color: _autoRefreshMinutes > 0
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      _formatAutoRefreshText(
                        _autoRefreshMinutes,
                        shortLabel: true,
                      ),
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: _autoRefreshMinutes > 0
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyState(ColorScheme colorScheme, TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 40,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 12),
            Text(
              '还没有资源数据',
              style: textTheme.titleSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '打开游戏（MuMu 模拟器或 PC 桌面端）进入庭院后点击上方「直连读取」，\n或点右上角打开工作台导入离线快照。',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  String _groupSummary(_ResourceGroupEntries group) {
    final values = <String, int>{
      for (final e in group.entries) e.meta.key: e.numericValue ?? 0,
    };
    return switch (group.id) {
      'cards' => '共 ${group.entries.fold<int>(0, (s, e) => s + (e.numericValue ?? 0))} 张',
      'daruma' =>
        '整 ${values['black_daruma'] ?? 0} · 碎 ${values['black_daruma_shard'] ?? 0}',
      'scrolls' =>
        '${values['scroll_large'] ?? 0} / ${values['scroll_medium'] ?? 0} / ${values['scroll_small'] ?? 0}',
      _ => '${group.entries.length} 项',
    };
  }

  Widget _buildContent(ColorScheme colorScheme, TextTheme textTheme) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _groups.length; i++) ...[
            if (i > 0) SizedBox(height: _groups[i].collapsible ? 10 : 12),
            if (_groups[i].collapsible) ...[
              _buildCollapsibleGroupHeader(
                _groups[i],
                colorScheme,
                textTheme,
              ),
              if (_groupExpanded[_groups[i].id] == true) ...[
                const SizedBox(height: 6),
                _buildCardGrid(_groups[i].entries, colorScheme, textTheme),
              ],
            ] else ...[
              _buildSectionTitle(
                _groups[i].title,
                textTheme,
                colorScheme,
                trailing: i == 0 && _deltaBaselineLabel.isNotEmpty
                    ? _deltaBaselineLabel
                    : null,
              ),
              const SizedBox(height: 6),
              _buildCardGrid(_groups[i].entries, colorScheme, textTheme),
            ],
          ],
          if (_realmCards['own'] is Map || _realmCards['foster'] is Map) ...[
            const SizedBox(height: 14),
            _buildSectionTitle('结界卡倒计时', textTheme, colorScheme),
            const SizedBox(height: 6),
            if (_realmCards['own'] is Map)
              _buildRealmCard(
                '己方结界',
                _asMap(_realmCards['own']),
                colorScheme,
                textTheme,
              ),
            if (_realmCards['foster'] is Map) ...[
              const SizedBox(height: 6),
              _buildRealmCard(
                '寄养结界',
                _asMap(_realmCards['foster']),
                colorScheme,
                textTheme,
              ),
            ],
          ],
          if (_extraEntries.isNotEmpty) ...[
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                final next = !_extrasExpanded;
                setState(() => _extrasExpanded = next);
                _storage.write(_kPrefExtrasExpanded, next);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Row(
                  children: [
                    Text(
                      '更多资源（${_extraEntries.length} 项）',
                      style: textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      _extrasExpanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            if (_extrasExpanded) ...[
              const SizedBox(height: 6),
              _buildCardGrid(_extraEntries, colorScheme, textTheme),
            ],
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildCollapsibleGroupHeader(
    _ResourceGroupEntries group,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final expanded = _groupExpanded[group.id] == true;
    final summary = _groupSummary(group);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        final next = !expanded;
        setState(() => _groupExpanded[group.id] = next);
        _storage.write('$_kPrefGroupExpandedPrefix${group.id}', next);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          children: [
            Text(
              group.title,
              style: textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              summary,
              style: textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              expanded
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardGrid(
    List<_ResourceEntry> entries,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 240 ? 2 : 1;
        const spacing = 8.0;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: entries
              .map(
                (entry) => SizedBox(
                  width: itemWidth,
                  child: _buildResourceCard(entry, colorScheme, textTheme),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }

  Widget _buildSectionTitle(
    String title,
    TextTheme textTheme,
    ColorScheme colorScheme, {
    String? trailing,
  }) {
    return Row(
      children: [
        Text(
          title,
          style: textTheme.labelLarge?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (trailing != null && trailing.isNotEmpty) ...[
          const Spacer(),
          Text(
            trailing,
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
            ),
          ),
        ],
      ],
    );
  }

  Widget? _buildDeltaWidget(
    int? delta,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    if (delta == null) {
      return null;
    }
    if (delta == 0) {
      return Text(
        '0',
        style: textTheme.labelSmall?.copyWith(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.65),
          fontSize: 11,
        ),
      );
    }
    final isUp = delta > 0;
    final color = isUp ? _kDeltaUpColor : _kDeltaDownColor;
    final formatted = _formatCompact(delta.abs());
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isUp ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          size: 12,
          color: color,
        ),
        const SizedBox(width: 2),
        Flexible(
          child: Text(
            formatted,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResourceCard(
    _ResourceEntry entry,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final isZero = entry.numericValue == 0;
    final iconUrl = _api.workbenchIconUrl(entry.meta.key);
    final deltaWidget =
        _buildDeltaWidget(entry.deltaYesterday, colorScheme, textTheme);
    final tooltipLines = <String>[
      '${entry.meta.label}：${entry.exactValue}',
      if (entry.deltaYesterday != null && entry.deltaYesterday != 0)
        '${_deltaBaselineLabel.isNotEmpty ? _deltaBaselineLabel : '较昨日'}：${entry.deltaYesterday! > 0 ? '+' : '-'}${_kIntFormat.format(entry.deltaYesterday!.abs())}',
    ];

    return Tooltip(
      message: tooltipLines.join('\n'),
      waitDuration: const Duration(milliseconds: 350),
      child: Opacity(
        opacity: isZero ? 0.58 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: Image.network(
                    iconUrl,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    cacheWidth: 56,
                    cacheHeight: 56,
                    errorBuilder: (_, _, _) => Container(
                      color: entry.meta.tint.withValues(alpha: 0.14),
                      child: Icon(
                        entry.meta.fallbackIcon,
                        size: 16,
                        color: entry.meta.tint,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.meta.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      entry.displayValue,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (deltaWidget != null) ...[
                      const SizedBox(height: 1),
                      deltaWidget,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRealmCard(
    String label,
    Map<String, dynamic> row,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final active = row['active'] == true;
    final available = row['available'] == true;
    final status = active ? '进行中' : (available ? '可放置' : '未开放');
    final endsAt = row['ends_at'];
    String remaining = '—';
    if (endsAt is num && endsAt > 0) {
      final diffMs =
          endsAt.toDouble() * 1000 - DateTime.now().millisecondsSinceEpoch;
      if (diffMs > 0) {
        final hours = diffMs ~/ 3600000;
        final mins = (diffMs % 3600000) ~/ 60000;
        remaining = '$hours小时$mins分';
      } else {
        remaining = '已结束';
      }
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$label（$status）', style: textTheme.labelMedium),
                const SizedBox(height: 2),
                Text(
                  '剩余 $remaining',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '勾玉 ${row['expected_jade'] ?? 0}',
                style: textTheme.labelSmall,
              ),
              Text(
                '体力 ${row['expected_stamina'] ?? 0}',
                style: textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatCompact(int value) {
    final abs = value.abs();
    final sign = value < 0 ? '-' : '';
    if (abs >= 100000000) {
      final v = abs / 100000000.0;
      return '$sign${_trimDecimal(v.toStringAsFixed(v >= 10 ? 1 : 2))}亿';
    }
    if (abs >= 100000) {
      final v = abs / 10000.0;
      return '$sign${_trimDecimal(v.toStringAsFixed(v >= 1000 ? 0 : 1))}万';
    }
    return _kIntFormat.format(value);
  }

  String _trimDecimal(String raw) {
    if (!raw.contains('.')) {
      return raw;
    }
    return raw.replaceAll(RegExp(r'\.?0+$'), '');
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.cast<String, dynamic>();
    }
    return const <String, dynamic>{};
  }

  Map<String, dynamic> _pickNonEmptyMap(List<Map<String, dynamic>> candidates) {
    for (final m in candidates) {
      if (m.isNotEmpty) {
        return m;
      }
    }
    return const <String, dynamic>{};
  }

  int? _toInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value.trim());
    }
    return null;
  }

  String? _nonEmpty(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  String _formatShortTime(String raw) {
    if (raw.length >= 16) {
      return raw.replaceFirst('T', ' ').substring(0, 16);
    }
    return raw;
  }
}

class _ResourceGroupEntries {
  const _ResourceGroupEntries(
    this.id,
    this.title,
    this.entries, {
    this.collapsible = false,
  });

  final String id;
  final String title;
  final List<_ResourceEntry> entries;
  final bool collapsible;
}

class _ResourceEntry {
  const _ResourceEntry({
    required this.meta,
    required this.displayValue,
    required this.exactValue,
    this.numericValue,
    this.deltaYesterday,
  });

  final _ResourceMeta meta;
  final String displayValue;
  final String exactValue;
  final int? numericValue;
  final int? deltaYesterday;
}
