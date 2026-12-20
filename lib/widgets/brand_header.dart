import 'package:flutter/material.dart';

import '../design/tokens.dart';

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.onOpenLibrary});

  final VoidCallback? onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Semantics(
          label: 'منطق الطير، مختبر صوتي يعمل محليًا',
          child: const _SignalMark(),
        ),
        const SizedBox(width: MantiqSpace.sm),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'MANTIQ AL-TAYR',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: MantiqColors.ink,
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.35,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'مختبر صوتيات الطيور',
                style: TextStyle(
                  color: MantiqColors.quiet,
                  fontSize: 10,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('open-bird-library'),
          onPressed: onOpenLibrary,
          tooltip: 'مكتبة التسجيلات',
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 34, height: 34),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.library_music_outlined, size: 19),
        ),
        const SizedBox(width: 3),
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _OfflineIndicator(),
            SizedBox(width: 6),
            Text(
              'محلي',
              style: TextStyle(
                color: MantiqColors.secondary,
                fontSize: 10,
                height: 1.2,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SignalMark extends StatelessWidget {
  const _SignalMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 28,
      child: CustomPaint(painter: _SignalMarkPainter()),
    );
  }
}

class _SignalMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = MantiqColors.signal
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final centerY = size.height / 2;
    final bars = <double>[8, 15, 22, 12, 18];
    for (var i = 0; i < bars.length; i++) {
      final x = 3.5 + i * 5.2;
      final half = bars[i] / 2;
      canvas.drawLine(
          Offset(x, centerY - half), Offset(x, centerY + half), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OfflineIndicator extends StatelessWidget {
  const _OfflineIndicator();

  @override
  Widget build(BuildContext context) => Container(
        width: 6,
        height: 6,
        decoration: const BoxDecoration(
          color: MantiqColors.signal,
          shape: BoxShape.circle,
        ),
      );
}
