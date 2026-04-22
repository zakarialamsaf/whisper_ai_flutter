import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:http/http.dart' as http;
import '../theme/app_theme.dart';
import '../services/auth_service.dart';
import 'live_page.dart';
import 'upload_page.dart';

class HomePage extends StatefulWidget {
  final AuthService? auth;
  final ValueChanged<int>? onNavigate; // desktop tab index

  const HomePage({super.key, this.auth, this.onNavigate});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  List<dynamic>? _recent;
  bool _loadingRecent = false;
  int? _totalSamples;
  final _pageController = PageController(viewportFraction: 0.88);

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _loadData();
  }

  Future<void> _loadData() async {
    if (widget.auth == null) return;
    setState(() => _loadingRecent = true);
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${widget.auth!.token}',
      };
      final results = await Future.wait([
        http.get(Uri.parse('https://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai/api/dashboard/recent'),
            headers: headers),
        http.get(Uri.parse('https://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai/api/dashboard/stats'),
            headers: headers),
      ]);
      if (mounted && results[0].statusCode == 200) {
        final data = jsonDecode(results[0].body);
        final list = data is List
            ? data
            : (data['items'] ?? data['samples'] ?? []) as List;
        setState(() => _recent = list.take(5).toList());
      }
      if (mounted && results[1].statusCode == 200) {
        final stats = jsonDecode(results[1].body);
        setState(() => _totalSamples = stats['total_samples'] as int?);
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingRecent = false);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _openRecorder() {
    HapticFeedback.heavyImpact();
    Navigator.of(context).push(PageRouteBuilder(
      fullscreenDialog: true,
      pageBuilder: (_, animation, __) => LivePage(isModal: true, auth: widget.auth),
      transitionsBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ));
  }

  String _formatNumber(int n) {
    if (n >= 1000) {
      return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}k+';
    }
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final fullName = widget.auth?.user?.fullName ?? '';
    final name = fullName.isEmpty ? 'there' : fullName.split(' ').first;
    // Static training corpus size for the fine-tuned Whisper-v4 model.
    // This card advertises the dataset the model was trained on, not the
    // number of samples the current user has collected.
    const targetSamples = 23594;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding:
          EdgeInsets.fromLTRB(16, isMobile ? 56 : 32, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildGreeting(name),
              const SizedBox(height: 10),
              _buildStatusChip(),
              const SizedBox(height: 24),
              _buildHeroStat(targetSamples),
              const SizedBox(height: 20),
              _buildRecordButton(),
              const SizedBox(height: 28),
              _buildRecentSection(),
              const SizedBox(height: 28),
              _buildQuickActions(),
              const SizedBox(height: 24),
              _buildFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGreeting(String name) {
    return Text(
      'Welcome back, $name',
      style: const TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        letterSpacing: -1.0,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildStatusChip() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (_, __) {
        final pulse = 0.4 + 0.6 * ((sin(_pulseController.value * 2 * pi) + 1) / 2);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.success,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.success.withOpacity(0.7 * pulse),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'Model ready · Whisper V4',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeroStat(int targetSamples) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppGradients.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderPrimary),
        boxShadow: AppShadows.card,
      ),
      child: Stack(
        children: [
          // Sparkline backdrop
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: CustomPaint(painter: _SparklinePainter()),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.bgAccentBlue,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: AppColors.accentBlue.withOpacity(0.3)),
                    ),
                    child: const Icon(LucideIcons.database,
                        color: AppColors.accentBlue, size: 18),
                  ),
                  const SizedBox(width: 10),
                  const Flexible(
                    child: Text(
                      'Training Samples',
                      style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textTertiary,
                          fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: targetSamples.toDouble()),
                duration: const Duration(milliseconds: 1500),
                curve: Curves.easeOut,
                builder: (_, value, __) => Text(
                  _formatNumber(value.toInt()),
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: -1.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'whispered & normal speech recordings',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecordButton() {
    return _PressableScale(
      onTap: _openRecorder,
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          gradient: AppGradients.accent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppShadows.glow(AppColors.accentBlue),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.mic, color: Colors.white, size: 20),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'Start recording',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: -0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4),
          child: Text(
            'Recent',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 112,
          child: _loadingRecent
              ? _buildRecentShimmer()
              : (_recent == null || _recent!.isEmpty)
                  ? _buildRecentEmpty()
                  : PageView.builder(
                      controller: _pageController,
                      itemCount: _recent!.length,
                      itemBuilder: (_, i) => AnimatedBuilder(
                        animation: _pageController,
                        builder: (_, child) {
                          double value = 1.0;
                          if (_pageController.position.hasContentDimensions) {
                            value =
                                (_pageController.page ?? 0) - i.toDouble();
                            value = (1 - value.abs() * 0.15).clamp(0.85, 1.0);
                          }
                          return Transform.scale(
                            scale: value,
                            child: Opacity(
                              opacity: value,
                              child: child,
                            ),
                          );
                        },
                        child: _buildRecentCard(_recent![i]),
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildRecentShimmer() {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: AppColors.bgSecondary,
        highlightColor: AppColors.bgTertiary,
        child: Container(
          width: 240,
          decoration: BoxDecoration(
            color: AppColors.bgSecondary,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentEmpty() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: const Center(
        child: Text('No recent recordings',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
      ),
    );
  }

  Widget _buildRecentCard(Map<String, dynamic> item) {
    final speechType = (item['speech_type'] ?? '').toString();
    final isWhispered = speechType.toLowerCase().contains('whisper');
    final color = isWhispered ? AppColors.orange : AppColors.accentBlue;
    final bgColor =
        isWhispered ? AppColors.bgOrange : AppColors.bgAccentBlue;

    return Container(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isWhispered ? LucideIcons.volumeX : LucideIcons.volume2,
                  size: 14,
                  color: color,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item['filename'] ?? 'Recording',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              item['transcript'] ?? '',
              style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textTertiary,
                  height: 1.4),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4),
          child: Text(
            'Quick actions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        _QuickActionTile(
          icon: LucideIcons.upload,
          iconColor: AppColors.accentBlue,
          iconBg: AppColors.bgAccentBlue,
          title: 'Upload audio',
          subtitle: 'Transcribe MP3, WAV, M4A, OGG, FLAC',
          onTap: () {
            HapticFeedback.selectionClick();
            if (widget.onNavigate != null) {
              widget.onNavigate!(2);
            } else {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => UploadPage(auth: widget.auth)));
            }
          },
        ),
        const SizedBox(height: 8),
        _QuickActionTile(
          icon: LucideIcons.folderOpen,
          iconColor: AppColors.success,
          iconBg: AppColors.bgSuccess,
          title: 'View library',
          subtitle: 'Browse and manage your recordings',
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onNavigate?.call(4);
          },
        ),
        const SizedBox(height: 8),
        _QuickActionTile(
          icon: LucideIcons.bell,
          iconColor: AppColors.orange,
          iconBg: AppColors.bgOrange,
          title: 'Notifications',
          subtitle: 'Alerts and system messages',
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onNavigate?.call(5);
          },
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return const Text(
      'Powered by fine-tuned OpenAI Whisper V4 · Custom whisper-detection model',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, color: AppColors.textMuted),
    );
  }
}

// ─── Press-scale wrapper ──────────────────────────────────────────────────────

class _PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _PressableScale({required this.child, required this.onTap});

  @override
  State<_PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<_PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        setState(() => _pressed = true);
        HapticFeedback.selectionClick();
      },
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: widget.child,
      ),
    );
  }
}

// ─── Quick Action Tile ────────────────────────────────────────────────────────

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.bgSecondary,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderPrimary),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: iconColor.withOpacity(0.25)),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textTertiary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(LucideIcons.chevronRight,
                size: 16, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

// ─── Sparkline Painter ────────────────────────────────────────────────────────

class _SparklinePainter extends CustomPainter {
  static const _points = [
    0.30, 0.45, 0.35, 0.55, 0.48, 0.65, 0.58, 0.72, 0.68, 0.85, 0.80, 1.00
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final n = _points.length;

    // Fill path
    final fill = Path()..moveTo(0, h * (1 - _points[0] * 0.55));
    for (int i = 1; i < n; i++) {
      fill.lineTo(w * i / (n - 1), h * (1 - _points[i] * 0.55));
    }
    fill.lineTo(w, h);
    fill.lineTo(0, h);
    fill.close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.accentBlue.withOpacity(0.16),
            AppColors.accentBlue.withOpacity(0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h))
        ..style = PaintingStyle.fill,
    );

    // Stroke path
    final stroke = Path()..moveTo(0, h * (1 - _points[0] * 0.55));
    for (int i = 1; i < n; i++) {
      stroke.lineTo(w * i / (n - 1), h * (1 - _points[i] * 0.55));
    }
    canvas.drawPath(
      stroke,
      Paint()
        ..color = AppColors.accentBlue.withOpacity(0.35)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
