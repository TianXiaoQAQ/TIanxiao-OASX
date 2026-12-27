import 'package:flutter/material.dart';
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

const List<_ResourceMeta> _kPrimaryResources = [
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
  _ResourceMeta('card_douyu_5', '5星斗鱼', Icons.water_drop_rounded, Color(0xFF0EA5E9)),
  _ResourceMeta('card_douyu_6', '6星斗鱼', Icons.water_drop_rounded, Color(0xFF0284C7)),
  _ResourceMeta('card_taigu_5', '5星太鼓', Icons.album_rounded, Color(0xFFF59E0B)),
  _ResourceMeta('card_taigu_6', '6星太鼓', Icons.album_rounded, Color(0xFFD97706)),
  _ResourceMeta(
    'guild_medal',
    '阴阳寮勋章',
    Icons.workspace_premium_rounded,
    Color(0xFFDD6B20),
  ),
  _ResourceMeta('black_daruma', '黑蛋', Icons.egg_rounded, Color(0xFF374151)),
  _ResourceMeta(
    'black_daruma_shard',
    '黑蛋碎片',
    Icons.grain_rounded,
    Color(0xFF6B7280),
  ),
  _ResourceMeta('scroll_large', '大绘卷', Icons.menu_book_rounded, Color(0xFF9333EA)),
  _ResourceMeta('scroll_medium', '中绘卷', Icons.auto_stories_rounded, Color(0xFF7C3AED)),
  _ResourceMeta('scroll_small', '小绘卷', Icons.description_rounded, Color(0xFF6366F1)),
];

const Color _kDeltaUpColor = Color(0xFF16A34A);
const Color _kDeltaDownColor = Color(0xFFDC2626);

final NumberFormat _kIntFormat = NumberFormat('#,##0');

/// Displays account resources, direct game-process refresh controls,
/// yesterday delta arrows, realm cards, and soul statistics.
class ResourcesPanel extends StatefulWidget {
  const ResourcesPanel({super.key, required this.scriptName});

  final String scriptName;

  @override
  State<ResourcesPanel> createState() => _ResourcesPanelState();
}

class _ResourcesPanelState extends State<ResourcesPanel> {
  final ApiClient _api = ApiClient();

  bool _loading = false;
  bool _reading = false;
  String? _statusMessage;
  bool _statusIsError = false;

  String _serial = '';
  String _profile = '';
  String _capturedAt = '';
  String _sourceLabel = '';
  String _deltaBaselineLabel = '';

  List<_ResourceEntry> _entries = const [];
  Map<String, dynamic> _realmCards = const {};
  Map<String, dynamic> _soulAssets = const {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant ResourcesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scriptName != widget.scriptName) {
      _statusMessage = null;
      _statusIsError = false;
      _loadData();
    }
  }

  Future<void> _loadData({bool silent = false}) async {
    final config = widget.scriptName.trim();
    if (!silent && mounted) {
      setState(() => _loading = true);
    }
    try {
      final results = await Future.wait<dynamic>([
        _api.getWorkbenchAssetsLive(config),
        _api.getWorkbenchOverview(config: config),
      ]);
      final liveResp = results[0] as Map<String, dynamic>?;
      final overview = results[1] as Map<String, dynamic>?;
      if (!mounted || widget.scriptName.trim() != config) {
        return;
      }
      _applyData(liveResp, overview);
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = '读取资源失败：$e';
        _statusIsError = true;
      });
    } finally {
      if (mounted && !silent) {
        setState(() => _loading = false);
      }
    }
  }

  void _applyData(
    Map<String, dynamic>? liveResp,
    Map<String, dynamic>? overview,
  ) {
    final state = _asMap(liveResp?['state']);
    final live = _asMap(liveResp?['live']);
    final stateItems = _asMap(state['items']);
    final liveAssets = _asMap(live['assets']);
    final liveCurrencies = _asMap(live['currencies']);
    final overviewAssets = _asMap(overview?['assets']);
    final overviewCurrencies = _asMap(overviewAssets['currencies']);

    final yesterdayDelta = _pickNonEmptyMap([
      _asMap(liveResp?['yesterday_delta']),
      _asMap(state['yesterday_delta']),
      _asMap(live['yesterday_delta']),
      _asMap(overviewAssets['yesterday_delta']),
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
        _nonEmpty(overviewAssets['asset_serial']) ??
        '';
    final profile =
        _nonEmpty(state['profile']) ??
        _nonEmpty(live['profile']) ??
        _nonEmpty(_asMap(overview?['profile'])['name']) ??
        '';
    final capturedAt =
        _nonEmpty(state['captured_at']) ??
        _nonEmpty(live['captured_at']) ??
        _nonEmpty(overviewAssets['currencies_at']) ??
        '';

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

    final entries = <_ResourceEntry>[];

    void addIfPresent(
      _ResourceMeta meta, {
      required dynamic value,
      int? deltaYesterday,
    }) {
      if (value == null) {
        return;
      }
      final displayValue =
          value is num ? _kIntFormat.format(value) : value.toString();
      entries.add(
        _ResourceEntry(
          meta: meta,
          displayValue: displayValue,
          deltaYesterday: deltaYesterday,
        ),
      );
    }

    for (final meta in _kPrimaryResources) {
      final item = _asMap(stateItems[meta.key]);
      final deltaVal = resolveDelta(meta.key, item);
      if (item.isNotEmpty && item['value'] != null) {
        addIfPresent(
          meta,
          value: item['value'],
          deltaYesterday: deltaVal,
        );
        continue;
      }
      if (overviewCurrencies.containsKey(meta.key) &&
          overviewCurrencies[meta.key] != null) {
        addIfPresent(
          meta,
          value: overviewCurrencies[meta.key],
          deltaYesterday: deltaVal,
        );
        continue;
      }
      if (meta.key == 'ap' && overviewCurrencies['action_point'] != null) {
        addIfPresent(
          meta,
          value: overviewCurrencies['action_point'],
          deltaYesterday: deltaVal,
        );
        continue;
      }
      if (liveCurrencies[meta.key] != null) {
        addIfPresent(
          meta,
          value: liveCurrencies[meta.key],
          deltaYesterday: deltaVal,
        );
        continue;
      }
      if (meta.key == 'mystery_amulet' && liveAssets['ofuda'] != null) {
        addIfPresent(
          meta,
          value: liveAssets['ofuda'],
          deltaYesterday: deltaVal,
        );
        continue;
      }
      addIfPresent(
        meta,
        value: liveAssets[meta.key],
        deltaYesterday: deltaVal,
      );
    }

    final rawSrc =
        _nonEmpty(overviewAssets['currencies_source']) ??
        _nonEmpty(state['last_source']) ??
        _nonEmpty(live['source']) ??
        '';
    final String sourceLabel;
    if (entries.isEmpty) {
      sourceLabel = '暂无数据';
    } else if (rawSrc == 'paz-live') {
      sourceLabel = '直连实时';
    } else if (rawSrc.contains('snapshot') || rawSrc.contains('paz')) {
      sourceLabel = '快照数据';
    } else {
      sourceLabel = '已读取';
    }

    setState(() {
      _serial = serial;
      _profile = profile;
      _capturedAt = capturedAt;
      _sourceLabel = sourceLabel;
      _deltaBaselineLabel = deltaBaselineLabel;
      _entries = entries;
      _realmCards = _asMap(overviewAssets['realm_cards']);
      _soulAssets = overviewAssets['total'] != null
          ? overviewAssets
          : const <String, dynamic>{};
    });
  }

  Future<void> _runLiveRead() async {
    if (_reading) {
      return;
    }
    final config = widget.scriptName.trim();
    setState(() {
      _reading = true;
      _statusMessage = '正在直连游戏进程读取资源，请稍候…';
      _statusIsError = false;
    });
    try {
      final res = await _api.triggerWorkbenchLiveRead(
        config: config,
        serial: _serial,
      );
      if (!mounted) {
        return;
      }
      final ok = res['ok'] == true;
      final err = _nonEmpty(res['error']);
      setState(() {
        _statusMessage = ok
            ? '直连读取完成（${_formatShortTime(_nonEmpty(res['captured_at']) ?? '')}）'
            : (err ?? '直连读取未完成');
        _statusIsError = !ok;
      });
      await _loadData(silent: true);
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = '直连读取请求失败：$e';
        _statusIsError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _reading = false);
      }
    }
  }

  Future<void> _openWebWorkbench() async {
    final uri = _api.buildWorkbenchUiUri(fragment: 'asset-sec');
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      setState(() {
        _statusMessage = '无法打开浏览器，请手动访问 $uri';
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildToolbar(colorScheme, textTheme),
        if (_statusMessage != null && _statusMessage!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _statusIsError
                  ? colorScheme.errorContainer.withValues(alpha: 0.6)
                  : colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _statusMessage!,
              style: textTheme.bodySmall?.copyWith(
                color: _statusIsError
                    ? colorScheme.onErrorContainer
                    : colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: _loading && _entries.isEmpty && _soulAssets.isEmpty
              ? const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : _entries.isEmpty && _soulAssets.isEmpty && _realmCards.isEmpty
              ? _buildEmptyState(colorScheme, textTheme)
              : _buildContent(colorScheme, textTheme),
        ),
      ],
    );
  }

  Widget _buildToolbar(ColorScheme colorScheme, TextTheme textTheme) {
    final subtitleParts = <String>[
      if (widget.scriptName.trim().isNotEmpty) widget.scriptName.trim(),
      if (_profile.isNotEmpty) _profile,
      if (_serial.isNotEmpty) _serial,
    ];
    final timeLineParts = <String>[
      if (_capturedAt.isNotEmpty) '更新于 ${_capturedAt.replaceFirst('T', ' ')}',
      if (_deltaBaselineLabel.isNotEmpty) '$_deltaBaselineLabel增减'
      else if (_entries.isNotEmpty) '今日首记（明日显示昨日增减）',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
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
                color: _entries.isEmpty
                    ? colorScheme.surfaceContainerHighest
                    : colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _sourceLabel.isEmpty ? '待读取' : _sourceLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: _entries.isEmpty
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: _reading ? null : _runLiveRead,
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
            OutlinedButton.icon(
              onPressed: _loading ? null : () => _loadData(),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('刷新'),
            ),
            OutlinedButton.icon(
              onPressed: _openWebWorkbench,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('工作台/导入'),
            ),
          ],
        ),
        if (timeLineParts.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            timeLineParts.join(' · '),
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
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
              '打开游戏（MuMu 模拟器或 PC 桌面端）进入庭院后点击上方「直连读取」，\n或点「工作台/导入」上传离线快照 JSON。',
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

  Widget _buildContent(ColorScheme colorScheme, TextTheme textTheme) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_entries.isNotEmpty) ...[
            _buildSectionTitle(
              _deltaBaselineLabel.isNotEmpty
                  ? '货币与资源（$_deltaBaselineLabel）'
                  : '货币与资源',
              textTheme,
              colorScheme,
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 240 ? 2 : 1;
                const spacing = 8.0;
                final itemWidth =
                    (constraints.maxWidth - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: _entries
                      .map(
                        (entry) => SizedBox(
                          width: itemWidth,
                          child: _buildResourceCard(
                            entry,
                            colorScheme,
                            textTheme,
                          ),
                        ),
                      )
                      .toList(growable: false),
                );
              },
            ),
          ],
          if (_realmCards['own'] is Map || _realmCards['foster'] is Map) ...[
            const SizedBox(height: 14),
            _buildSectionTitle('结界卡', textTheme, colorScheme),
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
          if (_soulAssets.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildSectionTitle('御魂统计', textTheme, colorScheme),
            const SizedBox(height: 6),
            _buildSoulStatsCard(colorScheme, textTheme),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(
    String title,
    TextTheme textTheme,
    ColorScheme colorScheme,
  ) {
    return Text(
      title,
      style: textTheme.labelLarge?.copyWith(
        color: colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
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
          color: colorScheme.onSurfaceVariant,
          fontSize: 11,
        ),
      );
    }
    final isUp = delta > 0;
    final color = isUp ? _kDeltaUpColor : _kDeltaDownColor;
    final formatted = _kIntFormat.format(delta.abs());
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
    final iconUrl = _api.workbenchIconUrl(entry.meta.key);
    final deltaWidget =
        _buildDeltaWidget(entry.deltaYesterday, colorScheme, textTheme);
    return Container(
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

  Widget _buildSoulStatsCard(ColorScheme colorScheme, TextTheme textTheme) {
    final total = _soulAssets['total'] ?? 0;
    final maturity = _nonEmpty(_soulAssets['maturity']) ?? '—';
    final bySet = _asMap(_soulAssets['by_set']);
    final bySlot = _asMap(_soulAssets['by_slot']);
    final slotValues = List<int>.generate(6, (idx) {
      final key = '${idx + 1}';
      final raw = bySlot[key] ?? bySlot[idx + 1] ?? 0;
      return raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0;
    });
    final maxSlot = slotValues.fold<int>(1, (a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '总数 $total',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '套装 ${bySet.length} · 练度 $maturity',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...List<Widget>.generate(6, (idx) {
            final count = slotValues[idx];
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${idx + 1} 号位',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (count / maxSlot).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '$count',
                      textAlign: TextAlign.right,
                      style: textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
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

class _ResourceEntry {
  const _ResourceEntry({
    required this.meta,
    required this.displayValue,
    this.deltaYesterday,
  });

  final _ResourceMeta meta;
  final String displayValue;
  final int? deltaYesterday;
}
