import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:animations/animations.dart';
import 'theme/app_theme.dart';
import 'services/auth_service.dart';
import 'pages/home_page.dart';
import 'pages/upload_page.dart';
import 'pages/live_page.dart';
import 'pages/login_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/collections_page.dart';
import 'pages/notifications_page.dart';

void main() {
  runApp(const WhisperAIApp());
}

class WhisperAIApp extends StatefulWidget {
  const WhisperAIApp({super.key});

  @override
  State<WhisperAIApp> createState() => _WhisperAIAppState();
}

class _WhisperAIAppState extends State<WhisperAIApp> {
  final AuthService _auth = AuthService();

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
  }

  void _onAuthChanged() => setState(() {});

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WhisperAI',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme().copyWith(
        textTheme: GoogleFonts.interTextTheme(buildAppTheme().textTheme),
      ),
      home: _auth.isLoggedIn
          ? _AuthenticatedApp(auth: _auth)
          : LoginPage(auth: _auth),
    );
  }
}

// ─── Authenticated Shell ───────────────────────────────────────────────────────

class _AuthenticatedApp extends StatefulWidget {
  final AuthService auth;
  const _AuthenticatedApp({required this.auth});

  @override
  State<_AuthenticatedApp> createState() => _AuthenticatedAppState();
}

class _AuthenticatedAppState extends State<_AuthenticatedApp> {
  // Desktop page indices: 0=Home 1=Dashboard 2=Upload 3=Live 4=Collections 5=Notifications
  // Mobile nav indices:   0=Home 1=Library(4) 2=Insights(1) 3=Alerts(5)
  int _currentIndex = 0;

  static const _mobileToDesktop = [0, 4, 1, 5];
  static const _desktopToMobile = {0: 0, 4: 1, 1: 2, 5: 3};

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      HomePage(
        auth: widget.auth,
        onNavigate: (i) {
          HapticFeedback.selectionClick();
          setState(() => _currentIndex = i);
        },
      ),
      DashboardPage(auth: widget.auth),
      UploadPage(auth: widget.auth),
      LivePage(auth: widget.auth),
      CollectionsPage(auth: widget.auth),
      NotificationsPage(auth: widget.auth),
    ];
  }

  void _openRecorder(BuildContext context) {
    HapticFeedback.heavyImpact();
    Navigator.of(context).push(PageRouteBuilder(
      fullscreenDialog: true,
      pageBuilder: (_, animation, __) => LivePage(isModal: true, auth: widget.auth),
      transitionsBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ));
  }

  Widget _buildTransitionSwitcher(int index) {
    return PageTransitionSwitcher(
      duration: const Duration(milliseconds: 280),
      transitionBuilder: (child, primaryAnimation, secondaryAnimation) =>
          SharedAxisTransition(
            animation: primaryAnimation,
            secondaryAnimation: secondaryAnimation,
            transitionType: SharedAxisTransitionType.horizontal,
            child: child,
          ),
      child: KeyedSubtree(
        key: ValueKey(index),
        child: _pages[index],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 600) {
        // ── Mobile shell ──────────────────────────────
        final mobileIndex = _desktopToMobile[_currentIndex] ?? 0;
        return _MobileShell(
          body: MediaQuery(
            // Add bottom padding so scroll views don't go behind nav bar
            data: MediaQuery.of(context).copyWith(
              padding: MediaQuery.of(context).padding.copyWith(
                bottom: MediaQuery.of(context).padding.bottom + 80,
              ),
            ),
            child: _buildTransitionSwitcher(_currentIndex),
          ),
          currentIndex: mobileIndex,
          onNavTap: (i) {
            HapticFeedback.selectionClick();
            setState(() => _currentIndex = _mobileToDesktop[i]);
          },
          onFabTap: () => _openRecorder(context),
        );
      }

      // ── Desktop / tablet shell (≥ 600 px) ──────────
      return Scaffold(
        body: Column(
          children: [
            _AppHeader(
              auth: widget.auth,
              currentIndex: _currentIndex,
              onNavTap: (i) => setState(() => _currentIndex = i),
            ),
            Expanded(child: _buildTransitionSwitcher(_currentIndex)),
          ],
        ),
      );
    });
  }
}

// ─── Mobile Shell ─────────────────────────────────────────────────────────────

class _MobileShell extends StatelessWidget {
  final Widget body;
  final int currentIndex;
  final ValueChanged<int> onNavTap;
  final VoidCallback onFabTap;

  const _MobileShell({
    required this.body,
    required this.currentIndex,
    required this.onNavTap,
    required this.onFabTap,
  });

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bgSecondary,
    ));

    return Scaffold(
      extendBody: true,
      body: body,
      bottomNavigationBar: _GlassBottomBar(
        currentIndex: currentIndex,
        onTap: onNavTap,
      ),
      floatingActionButton: _RecordFAB(onTap: onFabTap),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}

class _GlassBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const _GlassBottomBar({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: BottomAppBar(
          color: AppColors.bgSecondary.withOpacity(0.88),
          elevation: 0,
          shape: const CircularNotchedRectangle(),
          notchMargin: 8,
          child: SizedBox(
            height: 60,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _BottomNavItem(
                  icon: LucideIcons.home,
                  label: 'Home',
                  isActive: currentIndex == 0,
                  onTap: () => onTap(0),
                ),
                _BottomNavItem(
                  icon: LucideIcons.folderOpen,
                  label: 'Library',
                  isActive: currentIndex == 1,
                  onTap: () => onTap(1),
                ),
                const SizedBox(width: 56), // space for center FAB
                _BottomNavItem(
                  icon: LucideIcons.barChart3,
                  label: 'Insights',
                  isActive: currentIndex == 2,
                  onTap: () => onTap(2),
                ),
                _BottomNavItem(
                  icon: LucideIcons.bell,
                  label: 'Alerts',
                  isActive: currentIndex == 3,
                  onTap: () => onTap(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 64,
        height: 60,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: isActive ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 180),
              child: Icon(
                icon,
                size: 22,
                color: isActive ? AppColors.accentBlue : AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isActive ? AppColors.accentBlue : AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordFAB extends StatefulWidget {
  final VoidCallback onTap;
  const _RecordFAB({required this.onTap});

  @override
  State<_RecordFAB> createState() => _RecordFABState();
}

class _RecordFABState extends State<_RecordFAB> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppGradients.accent,
            boxShadow: AppShadows.glow(AppColors.accentBlue),
          ),
          child: const Icon(LucideIcons.mic, color: Colors.white, size: 26),
        ),
      ),
    );
  }
}

// ─── Desktop Header (unchanged from original) ─────────────────────────────────

class _AppHeader extends StatelessWidget {
  final AuthService auth;
  final int currentIndex;
  final ValueChanged<int> onNavTap;

  const _AppHeader({
    required this.auth,
    required this.currentIndex,
    required this.onNavTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(bottom: BorderSide(color: AppColors.borderPrimary)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Logo
          GestureDetector(
            onTap: () => onNavTap(0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.bgAccentBlue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(LucideIcons.mic,
                      color: AppColors.accentBlue, size: 16),
                ),
                const SizedBox(width: 8),
                const Text(
                  'WhisperAI',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),

          // Nav items — horizontally scrollable to prevent overflow
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _NavItem(icon: LucideIcons.home, label: 'Home',
                      isActive: currentIndex == 0, onTap: () => onNavTap(0)),
                  const SizedBox(width: 2),
                  _NavItem(icon: LucideIcons.layoutDashboard, label: 'Dashboard',
                      isActive: currentIndex == 1, onTap: () => onNavTap(1)),
                  const SizedBox(width: 2),
                  _NavItem(icon: LucideIcons.upload, label: 'Upload',
                      isActive: currentIndex == 2, onTap: () => onNavTap(2)),
                  const SizedBox(width: 2),
                  _NavItem(icon: LucideIcons.mic, label: 'Live',
                      isActive: currentIndex == 3, onTap: () => onNavTap(3)),
                  const SizedBox(width: 2),
                  _NavItem(icon: LucideIcons.folderOpen, label: 'Collections',
                      isActive: currentIndex == 4, onTap: () => onNavTap(4)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Notification bell
          GestureDetector(
            onTap: () => onNavTap(5),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: currentIndex == 5 ? AppColors.bgSecondary : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: currentIndex == 5
                      ? AppColors.borderSecondary
                      : Colors.transparent,
                ),
              ),
              child: Icon(LucideIcons.bell,
                  size: 17,
                  color: currentIndex == 5
                      ? AppColors.accentBlue
                      : AppColors.textTertiary),
            ),
          ),
          const SizedBox(width: 8),

          // User menu
          PopupMenuButton<String>(
            offset: const Offset(0, 48),
            color: AppColors.bgSecondary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.borderSecondary),
            ),
            onSelected: (value) {
              if (value == 'logout') auth.logout();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(auth.user?.fullName ?? '',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(auth.user?.email ?? '',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textTertiary)),
                    if (auth.isAdmin)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: AppColors.bgSuccess,
                            borderRadius: BorderRadius.circular(4)),
                        child: const Text('Admin',
                            style: TextStyle(
                                fontSize: 10,
                                color: AppColors.success,
                                fontWeight: FontWeight.w600)),
                      ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: Row(children: [
                  Icon(LucideIcons.logOut, size: 14, color: AppColors.error),
                  SizedBox(width: 8),
                  Text('Sign Out',
                      style: TextStyle(fontSize: 13, color: AppColors.error)),
                ]),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.bgTertiary,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderSecondary),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: AppColors.bgAccentBlue,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Center(
                      child: Text(
                        (auth.user?.fullName ?? 'U')[0].toUpperCase(),
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentBlue),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(LucideIcons.chevronDown,
                      size: 14, color: AppColors.textTertiary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.isActive
        ? AppColors.accentBlue
        : _hovered
            ? AppColors.textBody
            : AppColors.textTertiary;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: widget.isActive ? AppColors.bgSecondary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.isActive
                  ? AppColors.borderSecondary
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      widget.isActive ? FontWeight.w500 : FontWeight.w400,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
