import 'package:flutter/material.dart';

import '../design/tokens.dart';

class HeroSection extends StatelessWidget {
  const HeroSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '﴿وَعُلِّمْنَا مَنطِقَ الطَّيْرِ﴾',
          key: Key('quran-verse'),
          textAlign: TextAlign.start,
          style: TextStyle(
            color: MantiqColors.ink,
            fontSize: 21,
            height: 1.75,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: MantiqSpace.xxs),
        Row(
          children: [
            Container(
              width: 18,
              height: 1,
              color: MantiqColors.peak,
            ),
            const SizedBox(width: MantiqSpace.xs),
            const Expanded(
              child: Text(
                'استكشف الصوت، واكتشف أنماطه',
                style: TextStyle(
                  color: MantiqColors.secondary,
                  fontSize: 12,
                  height: 1.6,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
