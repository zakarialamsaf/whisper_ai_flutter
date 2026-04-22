import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';

class CollectionsPage extends StatefulWidget {
  final AuthService auth;
  const CollectionsPage({super.key, required this.auth});

  @override
  State<CollectionsPage> createState() => _CollectionsPageState();
}

class _CollectionsPageState extends State<CollectionsPage> {
  static const String _baseUrl =
      'https://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai';
  List<dynamic> _samples = [];
  Map<String, dynamic>? _stats;
  bool _loading = true;
  int _page = 1;
  int _totalPages = 1;
  String _searchQuery = '';
  String _speechFilter = 'all';
  String _verifiedFilter = 'all';
  final _searchCtrl = TextEditingController();
  final Set<int> _selected = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${widget.auth.token}',
      };

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // Backend (/api/collections) expects `limit` (not `page_size`)
      // and `q` (not `search`). Pagination response uses `pages`.
      final params = <String, String>{
        'page': '$_page',
        'limit': '20',
      };
      if (_searchQuery.isNotEmpty) params['q'] = _searchQuery;
      if (_speechFilter != 'all') params['speech_type'] = _speechFilter;
      if (_verifiedFilter != 'all') {
        params['verified'] = _verifiedFilter == 'verified' ? 'true' : 'false';
      }

      final uri = Uri.parse('$_baseUrl/api/collections').replace(queryParameters: params);
      final resFuture = http.get(uri, headers: _headers);
      final statsFuture =
          http.get(Uri.parse('$_baseUrl/api/collections/stats'), headers: _headers);

      final results = await Future.wait([resFuture, statsFuture]);

      if (results[0].statusCode == 200) {
        final data = jsonDecode(results[0].body);
        _samples = data['items'] ?? data['samples'] ?? [];
        _totalPages = data['pages'] ?? data['total_pages'] ?? 1;
      }
      if (results[1].statusCode == 200) {
        _stats = jsonDecode(results[1].body);
      }
    } catch (e) {
      debugPrint('Collections load error: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleVerified(int id, bool current) async {
    HapticFeedback.selectionClick();
    // Optimistic update
    setState(() {
      final idx = _samples.indexWhere((s) => s['id'] == id);
      if (idx >= 0) _samples[idx]['verified'] = !current;
    });
    try {
      await http.patch(
        Uri.parse('$_baseUrl/api/collections/$id'),
        headers: _headers,
        body: jsonEncode({'verified': !current}),
      );
    } catch (_) {
      // Revert on error
      setState(() {
        final idx = _samples.indexWhere((s) => s['id'] == id);
        if (idx >= 0) _samples[idx]['verified'] = current;
      });
    }
  }

  Future<void> _deleteSample(int id) async {
    try {
      await http.delete(
        Uri.parse('$_baseUrl/api/collections/$id'),
        headers: _headers,
      );
    } catch (_) {}
  }

  void _onSwipeDelete(Map<String, dynamic> sample) {
    HapticFeedback.mediumImpact();
    final removed = Map<String, dynamic>.from(sample);
    final idx = _samples.indexOf(sample);
    setState(() => _samples.remove(sample));

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Sample deleted'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.accentBlue,
            onPressed: () {
              setState(() {
                _samples.insert(idx.clamp(0, _samples.length), removed);
              });
            },
          ),
          duration: const Duration(seconds: 4),
          onVisible: () {},
        ),
      )
      .closed
      .then((reason) {
        if (reason != SnackBarClosedReason.action) {
          _deleteSample(removed['id']);
        }
      });
  }

  void _toggleSelect(int id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
  }

  void _clearSelection() {
    setState(_selected.clear);
  }

  Future<void> _bulkDelete() async {
    HapticFeedback.heavyImpact();
    final ids = _selected.toList();
    setState(() {
      _samples.removeWhere((s) => ids.contains(s['id']));
      _selected.clear();
    });
    for (final id in ids) {
      await _deleteSample(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectionMode = _selected.isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.accentBlue,
        backgroundColor: AppColors.bgSecondary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar.medium(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              pinned: true,
              leading: selectionMode
                  ? IconButton(
                      icon: const Icon(LucideIcons.x, size: 20),
                      onPressed: _clearSelection,
                    )
                  : null,
              title: Text(
                selectionMode ? '${_selected.length} selected' : 'Library',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              actions: [
                if (selectionMode)
                  IconButton(
                    icon: const Icon(LucideIcons.trash2, size: 20, color: AppColors.error),
                    onPressed: _bulkDelete,
                  )
                else
                  IconButton(
                    icon: const Icon(LucideIcons.refreshCw, size: 18),
                    onPressed: _load,
                  ),
                const SizedBox(width: 4),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_stats != null) _buildStatsWrap(),
                    if (_stats != null) const SizedBox(height: 12),
                    _buildSearchField(),
                    const SizedBox(height: 10),
                    _buildFilterChipsRow(),
                  ],
                ),
              ),
            ),
            if (_loading)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: 5,
                  itemBuilder: (_, __) => _buildShimmerCard(),
                ),
              )
            else if (_samples.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmpty(),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) {
                      final s = _samples[i] as Map<String, dynamic>;
                      return AnimationConfiguration.staggeredList(
                        position: i,
                        duration: const Duration(milliseconds: 350),
                        child: SlideAnimation(
                          verticalOffset: 24,
                          child: FadeInAnimation(
                            child: _buildDismissibleCard(s),
                          ),
                        ),
                      );
                    },
                    childCount: _samples.length,
                  ),
                ),
              ),
            if (!_loading && _samples.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: _buildPagination(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsWrap() {
    final s = _stats!;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _buildMiniStat('Total', '${s['total_samples'] ?? s['total'] ?? 0}', LucideIcons.database, AppColors.accentBlue),
        _buildMiniStat('Verified', '${s['verified'] ?? 0}', LucideIcons.checkCircle, AppColors.success),
        _buildMiniStat('Unverified', '${s['unverified'] ?? 0}', LucideIcons.circle, AppColors.orange),
      ],
    );
  }

  Widget _buildMiniStat(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchCtrl,
      style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
      onSubmitted: (v) {
        _searchQuery = v.trim();
        _page = 1;
        _load();
      },
      decoration: InputDecoration(
        hintText: 'Search filenames or transcripts...',
        prefixIcon: const Icon(LucideIcons.search, size: 18, color: AppColors.textTertiary),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(LucideIcons.x, size: 16, color: AppColors.textTertiary),
                onPressed: () {
                  _searchCtrl.clear();
                  _searchQuery = '';
                  _page = 1;
                  _load();
                },
              )
            : null,
      ),
    );
  }

  Widget _buildFilterChipsRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildFilterChip('All', 'all', _speechFilter, (v) {
            _speechFilter = v;
            _page = 1;
            _load();
          }),
          const SizedBox(width: 6),
          _buildFilterChip('Normal', 'Normal', _speechFilter, (v) {
            _speechFilter = v;
            _page = 1;
            _load();
          }),
          const SizedBox(width: 6),
          _buildFilterChip('Whispered', 'Whispered', _speechFilter, (v) {
            _speechFilter = v;
            _page = 1;
            _load();
          }),
          const SizedBox(width: 12),
          Container(width: 1, height: 20, color: AppColors.borderSecondary),
          const SizedBox(width: 12),
          _buildFilterChip('Verified', 'verified', _verifiedFilter, (v) {
            _verifiedFilter = _verifiedFilter == v ? 'all' : v;
            _page = 1;
            _load();
          }),
          const SizedBox(width: 6),
          _buildFilterChip('Unverified', 'unverified', _verifiedFilter, (v) {
            _verifiedFilter = _verifiedFilter == v ? 'all' : v;
            _page = 1;
            _load();
          }),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, String current, ValueChanged<String> onTap) {
    final active = current == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap(value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.bgAccentBlue : AppColors.bgSecondary,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? AppColors.accentBlue.withValues(alpha: 0.5) : AppColors.borderPrimary,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? AppColors.accentBlue : AppColors.textTertiary,
          ),
        ),
      ),
    );
  }

  Widget _buildShimmerCard() {
    return Shimmer.fromColors(
      baseColor: AppColors.bgSecondary,
      highlightColor: AppColors.bgTertiary,
      child: Container(
        height: 140,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.bgSecondary,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.bgSecondary,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderPrimary),
              ),
              child: const Icon(LucideIcons.inbox, size: 32, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            const Text('No samples yet',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textBody)),
            const SizedBox(height: 4),
            const Text(
              'Record or upload audio to start\nbuilding your library.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textTertiary, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDismissibleCard(Map<String, dynamic> sample) {
    final id = sample['id'] as int;
    final verified = sample['verified'] ?? false;
    final selected = _selected.contains(id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey('sample-$id'),
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: AppColors.bgSuccess,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(verified ? LucideIcons.circle : LucideIcons.checkCircle,
                  size: 22, color: AppColors.success),
              const SizedBox(width: 10),
              Text(verified ? 'Unverify' : 'Verify',
                  style: const TextStyle(
                      color: AppColors.success, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: AppColors.bgError,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('Delete',
                  style: TextStyle(
                      color: AppColors.error, fontWeight: FontWeight.w600)),
              SizedBox(width: 10),
              Icon(LucideIcons.trash2, size: 22, color: AppColors.error),
            ],
          ),
        ),
        confirmDismiss: (dir) async {
          if (dir == DismissDirection.startToEnd) {
            await _toggleVerified(id, verified);
            return false; // don't remove
          }
          return true; // remove for delete
        },
        onDismissed: (dir) {
          if (dir == DismissDirection.endToStart) {
            _onSwipeDelete(sample);
          }
        },
        child: _buildSampleCard(sample, selected),
      ),
    );
  }

  Widget _buildSampleCard(Map<String, dynamic> sample, bool selected) {
    final id = sample['id'] as int;
    final speechType = sample['speech_type'] ?? 'Normal';
    final isWhispered = speechType.toLowerCase().contains('whisper');
    final verified = sample['verified'] ?? false;
    final cpps = (sample['cpps'] ?? 0.0).toDouble();
    final confidence = (sample['confidence'] ?? 0.0).toDouble();

    return GestureDetector(
      onLongPress: () => _toggleSelect(id),
      onTap: _selected.isNotEmpty ? () => _toggleSelect(id) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.bgSecondary,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.accentBlue : AppColors.borderPrimary,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected ? AppShadows.glow(AppColors.accentBlue) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (_selected.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      selected ? LucideIcons.checkCircle2 : LucideIcons.circle,
                      size: 20,
                      color: selected ? AppColors.accentBlue : AppColors.textMuted,
                    ),
                  ),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isWhispered ? AppColors.bgOrange : AppColors.bgAccentBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isWhispered ? LucideIcons.volumeX : LucideIcons.volume2,
                    size: 16,
                    color: isWhispered ? AppColors.orange : AppColors.accentBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sample['filename'] ?? 'Audio',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${sample['model_used'] ?? ''} • ${sample['language'] ?? 'en'}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _VerifyToggle(
                  verified: verified,
                  onTap: () => _toggleVerified(id, verified),
                ),
              ],
            ),
            if (sample['transcript'] != null &&
                (sample['transcript'] as String).isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.bgPrimary,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderPrimary),
                ),
                child: Text(
                  sample['transcript'] ?? '',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textBody, height: 1.4),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildStatChip(isWhispered ? 'Whisper' : 'Normal', null,
                    isWhispered ? LucideIcons.volumeX : LucideIcons.volume2,
                    color: isWhispered ? AppColors.orange : AppColors.accentBlue),
                _buildStatChip('CPPS', '${cpps.toStringAsFixed(1)} dB', LucideIcons.activity),
                _buildStatChip(
                    'Conf', '${(confidence * 100).toStringAsFixed(0)}%', LucideIcons.target),
                _buildStatChip(
                    'Dur', '${(sample['duration'] ?? 0.0).toStringAsFixed(1)}s', LucideIcons.clock),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatChip(String label, String? value, IconData icon, {Color? color}) {
    final c = color ?? AppColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.bgPrimary,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: c),
          const SizedBox(width: 4),
          Text(
            value == null ? label : '$label: $value',
            style: TextStyle(
                fontSize: 10,
                color: color ?? AppColors.textTertiary,
                fontWeight: color != null ? FontWeight.w600 : FontWeight.w400),
          ),
        ],
      ),
    );
  }

  Widget _buildPagination() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _PagerButton(
          icon: LucideIcons.chevronLeft,
          enabled: _page > 1,
          onTap: () {
            _page--;
            _load();
          },
        ),
        const SizedBox(width: 14),
        Text('Page $_page of $_totalPages',
            style: const TextStyle(fontSize: 13, color: AppColors.textTertiary)),
        const SizedBox(width: 14),
        _PagerButton(
          icon: LucideIcons.chevronRight,
          enabled: _page < _totalPages,
          onTap: () {
            _page++;
            _load();
          },
        ),
      ],
    );
  }
}

class _VerifyToggle extends StatelessWidget {
  final bool verified;
  final VoidCallback onTap;
  const _VerifyToggle({required this.verified, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 1),
        duration: const Duration(milliseconds: 300),
        curve: Curves.elasticOut,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: verified ? AppColors.bgSuccess : AppColors.bgPrimary,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: verified
                  ? AppColors.success.withValues(alpha: 0.5)
                  : AppColors.borderSecondary,
            ),
          ),
          child: Icon(
            verified ? LucideIcons.checkCircle : LucideIcons.circle,
            size: 16,
            color: verified ? AppColors.success : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _PagerButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  const _PagerButton({required this.icon, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              onTap();
            }
          : null,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.bgSecondary,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borderSecondary),
        ),
        child: Icon(icon,
            size: 16, color: enabled ? AppColors.textBody : AppColors.textMuted),
      ),
    );
  }
}
