import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';

class DashboardPage extends StatefulWidget {
  final AuthService auth;
  const DashboardPage({super.key, required this.auth});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  static const String _baseUrl =
      'https://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai';
  Map<String, dynamic>? _stats;
  List<dynamic>? _recent;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${widget.auth.token}',
      };

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final statsFuture =
          http.get(Uri.parse('$_baseUrl/api/dashboard/stats'), headers: _headers);
      final recentFuture =
          http.get(Uri.parse('$_baseUrl/api/dashboard/recent'), headers: _headers);

      final results = await Future.wait([statsFuture, recentFuture]);

      if (results[0].statusCode == 200) _stats = jsonDecode(results[0].body);
      if (results[1].statusCode == 200) {
        final decoded = jsonDecode(results[1].body);
        // Backend returns {"items": [...]}; older responses were a bare list.
        _recent = decoded is List
            ? decoded
            : (decoded is Map && decoded['items'] is List
                ? decoded['items'] as List
                : <dynamic>[]);
      }
    } catch (e) {
      debugPrint('Dashboard load error: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppColors.accentBlue,
      backgroundColor: AppColors.bgSecondary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 20),
                _loading ? _buildStatsShimmer() : _buildStatsGrid(),
                const SizedBox(height: 20),
                _buildRecentSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Insights',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Welcome back, ${(widget.auth.user?.fullName ?? '').split(' ').first}',
                style: const TextStyle(fontSize: 13, color: AppColors.textTertiary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            _loadData();
          },
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.bgSecondary,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderPrimary),
            ),
            child: const Icon(LucideIcons.refreshCw,
                size: 16, color: AppColors.textTertiary),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsShimmer() {
    return LayoutBuilder(builder: (ctx, c) {
      final cols = c.maxWidth > 900
          ? 4
          : c.maxWidth > 500
              ? 2
              : 1;
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: cols == 1 ? 3.4 : 1.7,
        ),
        itemCount: 4,
        itemBuilder: (_, __) => Shimmer.fromColors(
          baseColor: AppColors.bgSecondary,
          highlightColor: AppColors.bgTertiary,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.bgSecondary,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildStatsGrid() {
    final stats = _stats ?? const {};
    final cards = [
      _StatCard(
        icon: LucideIcons.database,
        label: 'Total samples',
        value: '${stats['total_samples'] ?? 0}',
        color: AppColors.accentBlue,
        bgColor: AppColors.bgAccentBlue,
      ),
      _StatCard(
        icon: LucideIcons.checkCircle,
        label: 'Verified',
        value: '${stats['verified'] ?? stats['verified_samples'] ?? 0}',
        color: AppColors.success,
        bgColor: AppColors.bgSuccess,
      ),
      _StatCard(
        icon: LucideIcons.barChart3,
        label: 'Avg CPPS',
        value: '${(stats['avg_cpps'] ?? 0.0).toStringAsFixed(1)} dB',
        color: AppColors.orange,
        bgColor: AppColors.bgOrange,
      ),
      _StatCard(
        icon: LucideIcons.clock,
        label: 'Total hours',
        value: '${(stats['total_hours'] ?? 0.0).toStringAsFixed(1)}h',
        color: AppColors.accentBlue,
        bgColor: AppColors.bgAccentBlue,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 900
            ? 4
            : constraints.maxWidth > 500
                ? 2
                : 1;
        return AnimationLimiter(
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: crossAxisCount == 1 ? 3.4 : 1.7,
            ),
            itemCount: cards.length,
            itemBuilder: (_, i) => AnimationConfiguration.staggeredGrid(
              position: i,
              duration: const Duration(milliseconds: 400),
              columnCount: crossAxisCount,
              child: ScaleAnimation(
                scale: 0.9,
                child: FadeInAnimation(child: cards[i]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRecentSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.fileAudio, size: 16, color: AppColors.accentBlue),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Recent transcriptions',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            Column(
              children: List.generate(
                4,
                (_) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Shimmer.fromColors(
                    baseColor: AppColors.bgPrimary,
                    highlightColor: AppColors.bgTertiary,
                    child: Container(
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.bgPrimary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else if (_recent == null || _recent!.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No transcriptions yet',
                  style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
                ),
              ),
            )
          else
            AnimationLimiter(
              child: Column(
                children: List.generate(
                  _recent!.take(10).length,
                  (i) {
                    final item = _recent![i] as Map<String, dynamic>;
                    return AnimationConfiguration.staggeredList(
                      position: i,
                      duration: const Duration(milliseconds: 320),
                      child: SlideAnimation(
                        verticalOffset: 16,
                        child: FadeInAnimation(child: _buildRecentItem(item)),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentItem(Map<String, dynamic> item) {
    final speechType = item['speech_type'] ?? 'Normal';
    final isWhispered = speechType.toLowerCase().contains('whisper');

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.bgPrimary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isWhispered ? AppColors.bgOrange : AppColors.bgAccentBlue,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isWhispered ? LucideIcons.volumeX : LucideIcons.volume2,
              size: 15,
              color: isWhispered ? AppColors.orange : AppColors.accentBlue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['filename'] ?? 'Audio file',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${item['model_used'] ?? ''} • ${((item['confidence'] ?? 0.0) * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textTertiary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isWhispered ? AppColors.bgOrange : AppColors.bgAccentBlue,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: (isWhispered ? AppColors.orange : AppColors.accentBlue)
                    .withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              speechType,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isWhispered ? AppColors.orange : AppColors.accentBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderPrimary),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 15, color: color),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, t, __) => Opacity(
              opacity: t,
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
