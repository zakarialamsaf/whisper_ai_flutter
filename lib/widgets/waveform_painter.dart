import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class WaveformPainter extends CustomPainter {
  final double animationValue;
  final bool isActive;
  final int barCount;

  WaveformPainter({
    required this.animationValue,
    required this.isActive,
    this.barCount = 64,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final barWidth = size.width / (barCount * 2);
    final centerY = size.height / 2;

    for (int i = 0; i < barCount; i++) {
      double height;
      if (isActive) {
        height = (sin((i / barCount) * pi * 4 + animationValue * pi * 2) *
                    0.3 +
                sin((i / barCount) * pi * 2 + animationValue * pi * 3) * 0.2 +
                0.5) *
            size.height *
            0.8;
      } else {
        height = 4.0;
      }

      final x = i * (barWidth * 2) + barWidth / 2;
      final halfH = height / 2;

      final paint = Paint()
        ..color = isActive
            ? AppColors.accentBlue.withValues(alpha: 0.4 + (height / size.height) * 0.6)
            : AppColors.borderSecondary
        ..style = PaintingStyle.fill;

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(x, centerY - halfH, x + barWidth, centerY + halfH),
        const Radius.circular(2),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.isActive != isActive;
  }
}

class WaveformWidget extends StatefulWidget {
  final bool isActive;
  final double height;

  const WaveformWidget({
    super.key,
    required this.isActive,
    this.height = 128,
  });

  @override
  State<WaveformWidget> createState() => _WaveformWidgetState();
}

class _WaveformWidgetState extends State<WaveformWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: WaveformPainter(
            animationValue: _controller.value,
            isActive: widget.isActive,
          ),
        );
      },
    );
  }
}
