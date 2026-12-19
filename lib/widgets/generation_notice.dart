import 'package:flutter/material.dart';

import '../design/tokens.dart';

class GenerationNotice extends StatelessWidget {
  const GenerationNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Divider(height: 1, color: MantiqColors.rule),
        const SizedBox(height: MantiqSpace.md),
        Row(
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              size: 16,
              color: MantiqColors.quiet,
            ),
            const SizedBox(width: MantiqSpace.sm),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'توليد الأصوات',
                    style: TextStyle(
                      color: MantiqColors.secondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'المحرّك الصوتي غير مدمج بعد؛ لا يتم إنشاء صوت الآن.',
                    style: TextStyle(
                      color: MantiqColors.quiet,
                      fontSize: 10,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: MantiqSpace.sm),
            const Text(
              'قيد التطوير',
              style: TextStyle(
                color: MantiqColors.warning,
                fontSize: 9,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
