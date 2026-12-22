import 'package:flutter/widgets.dart';

import '../../core/theme/album_theme.dart';

class StitchRing extends StatefulWidget {
  const StitchRing({super.key, this.circle = false});

  final bool circle;

  @override
  State<StitchRing> createState() => _StitchRingState();
}

class _StitchRingState extends State<StitchRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_motion.value != 1) _motion.value = 1;
      return;
    }
    if (_motion.status == AnimationStatus.dismissed) _motion.forward();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, _) => CustomPaint(
          painter: _StitchPainter(_motion.value, circle: widget.circle),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _StitchPainter extends CustomPainter {
  const _StitchPainter(this.progress, {required this.circle});

  final double progress;
  final bool circle;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || size.isEmpty) return;
    final rect = (Offset.zero & size).deflate(0.5);
    final path = Path();
    if (circle) {
      path.addOval(rect);
    } else {
      path.addRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(albumCardRadius)),
      );
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = albumTerracotta;
    for (final contour in path.computeMetrics()) {
      final length = contour.length * progress;
      var start = 0.0;
      while (start < length) {
        final end = start + 4 > length ? length : start + 4;
        canvas.drawPath(contour.extractPath(start, end), paint);
        start = end + 3;
      }
    }
  }

  @override
  bool shouldRepaint(_StitchPainter old) =>
      old.progress != progress || old.circle != circle;
}
