import 'dart:io';

import 'package:flutter/material.dart';

import '../design/tokens.dart';

class BirdPhotoCover extends StatelessWidget {
  const BirdPhotoCover({
    super.key,
    required this.imagePath,
    required this.title,
    required this.height,
  });

  final String? imagePath;
  final String title;
  final double height;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (path == null)
            const ColoredBox(
              color: MantiqColors.plot,
              child: Center(
                child: Icon(
                  Icons.flutter_dash_rounded,
                  color: MantiqColors.quiet,
                  size: 28,
                ),
              ),
            )
          else
            Image.file(
              File(path),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const ColoredBox(
                color: MantiqColors.plot,
                child: Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: MantiqColors.quiet,
                    size: 25,
                  ),
                ),
              ),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x11000000),
                  Color(0x22000000),
                  Color(0xCC050907),
                ],
                stops: [0, 0.48, 1],
              ),
            ),
          ),
          PositionedDirectional(
            start: 14,
            end: 14,
            bottom: 11,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MantiqColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
