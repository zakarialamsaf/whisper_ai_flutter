import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';

class NotificationsPage extends StatefulWidget {
  final AuthService auth;
  const NotificationsPage({super.key, required this.auth});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static const String _baseUrl =
      'https://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai';
  List<dynamic> _items = [];
  int _unreadCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${widget.auth.token}',
      };

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await http.get(
        Uri.parse('$_baseUrl/api/notifications?limit=50'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        _items = data['items'] ?? [];
        _unreadCount = data['unread_count'] ?? 0;
      }
    } catch (e) {
      debugPrint('Notifications load error: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _markRead(int id) async {
    HapticFeedback.selectionClick();
    setState(() {
      final idx = _items.indexWhere((i) => i['id'] == id);
      if (idx >= 0 && !(_items[idx]['read'] ?? false)) {
        _items[idx]['read'] = true;
        _unreadCount = (_unreadCount - 1).clamp(0, 999);
      }
    });
    try {
      await http.patch(
        Uri.parse('$_baseUrl/api/notifications/$id/read'),
        headers: _headers,
      );
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    HapticFeedback.mediumImpact();
    setState(() {
      for (final i in _items) {
        i['read'] = true;
      }
      _unreadCount = 0;
    });
    try {
      await http.post(
        Uri.parse('$_baseUrl/api/notifications/mark-all-read'),
        headers: _headers,
      );
    } catch (_) {}
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'warning':
        return LucideIcons.alertTriangle;
      case 'error':
        return LucideIcons.alertCircle;
      case 'success':
        return LucideIcons.checkCircle;
      default:
        return LucideIcons.info;
    }
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'warning':
        return AppColors.orange;
      case 'error':
        return AppColors.error;
      case 'success':
        return AppColors.success;
      default:
        return AppColors.accentBlue;
    }
  }

  Color _typeBg(String type) {
    switch (type) {
      case 'warning':
        return AppColors.bgOrange;
      case 'error':
        return AppColors.bgError;
      case 'success':
        return AppColors.bgSuccess;
      default:
        return AppColors.bgAccentBlue;
    }
  }

  String _dayLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(d).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7) return '${diff}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  List<_Group> _groupItems() {
    final groups = <String, List<dynamic>>{};
    final order = <String>[];
    for (final item in _items) {
      final raw = item['created_at'] ?? '';
      String label = 'Earlier';
      try {
        final dt = DateTime.parse(raw);
        label = _dayLabel(dt);
      } catch (_) {}
      if (!groups.containsKey(label)) {
        order.add(label);
        groups[label] = [];
      }
      groups[label]!.add(item);
    }
    return order.map((l) => _Group(label: l, items: groups[l]!)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.accentBlue,
      backgroundColor: AppColors.bgSecondary,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
            sliver: SliverToBoxAdapter(child: _buildHeader()),
          ),
          if (_loading)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: 4,
                itemBuilder: (_, __) => _buildShimmer(),
              ),
            )
          else if (_items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmpty(),
            )
          else
            ..._buildGroupSlivers(),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  List<Widget> _buildGroupSlivers() {
    final slivers = <Widget>[];
    int running = 0;
    for (final group in _groupItems()) {
      slivers.add(SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
        sliver: SliverToBoxAdapter(
          child: Text(
            group.label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textTertiary,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ));
      slivers.add(SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (ctx, i) {
              final item = group.items[i] as Map<String, dynamic>;
              final pos = running + i;
              return AnimationConfiguration.staggeredList(
                position: pos,
                duration: const Duration(milliseconds: 320),
                child: SlideAnimation(
                  verticalOffset: 20,
                  child: FadeInAnimation(child: _buildDismissible(item)),
                ),
              );
            },
            childCount: group.items.length,
          ),
        ),
      ));
      running += group.items.length;
    }
    return slivers;
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.bgAccentBlue,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.3)),
              ),
              child: const Icon(LucideIcons.bell, size: 18, color: AppColors.accentBlue),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Alerts',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_unreadCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.bgAccentBlue,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.3)),
                ),
                child: Text(
                  '$_unreadCount new',
                  style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.accentBlue,
                      fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        if (_unreadCount > 0) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: _markAllRead,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.bgTertiary,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderSecondary),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.checkCheck, size: 13, color: AppColors.textTertiary),
                    SizedBox(width: 6),
                    Text('Mark all read',
                        style: TextStyle(fontSize: 12, color: AppColors.textTertiary)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildShimmer() {
    return Shimmer.fromColors(
      baseColor: AppColors.bgSecondary,
      highlightColor: AppColors.bgTertiary,
      child: Container(
        height: 80,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.bgSecondary,
          borderRadius: BorderRadius.circular(14),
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
              child: const Icon(LucideIcons.bellOff, size: 32, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            const Text('All caught up',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textBody)),
            const SizedBox(height: 4),
            const Text(
              'New alerts will appear here.',
              style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDismissible(Map<String, dynamic> item) {
    final id = item['id'] as int;
    final isRead = item['read'] ?? false;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey('notif-$id'),
        direction: isRead ? DismissDirection.none : DismissDirection.startToEnd,
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: AppColors.bgAccentBlue,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(LucideIcons.check, size: 20, color: AppColors.accentBlue),
              SizedBox(width: 10),
              Text('Mark read',
                  style: TextStyle(
                      color: AppColors.accentBlue, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        confirmDismiss: (_) async {
          if (!isRead) await _markRead(id);
          return false;
        },
        child: _buildItem(item),
      ),
    );
  }

  Widget _buildItem(Map<String, dynamic> item) {
    final type = item['type'] ?? 'info';
    final isRead = item['read'] ?? false;
    final id = item['id'];

    return GestureDetector(
      onTap: () {
        if (!isRead) _markRead(id);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isRead ? AppColors.bgSecondary : AppColors.bgTertiary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isRead
                ? AppColors.borderPrimary
                : _typeColor(type).withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _typeBg(type),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(_typeIcon(type), size: 16, color: _typeColor(type)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item['title'] ?? '',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isRead ? FontWeight.w500 : FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!isRead) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _typeColor(type),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item['message'] ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textTertiary,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatTime(item['created_at'] ?? ''),
                    style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(String isoTime) {
    if (isoTime.isEmpty) return '';
    try {
      final dt = DateTime.parse(isoTime);
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return '';
    }
  }
}

class _Group {
  final String label;
  final List<dynamic> items;
  _Group({required this.label, required this.items});
}
