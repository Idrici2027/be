import 'package:flutter/material.dart';

/// A restrained field-instrument palette: color marks meaning, not decoration.
abstract final class MantiqColors {
  static const canvas = Color(0xFF0B0F0E);
  static const plot = Color(0xFF101716);
  static const raised = Color(0xFF171E1C);
  static const ink = Color(0xFFF0EFE8);
  static const secondary = Color(0xFFADB4AE);
  static const quiet = Color(0xFF737D77);
  static const rule = Color(0xFF29312D);
  static const signal = Color(0xFF91D7C5);
  static const peak = Color(0xFFD9B98C);
  static const recording = Color(0xFFE08278);
  static const warning = Color(0xFFC9AA79);
}

abstract final class MantiqSpace {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

abstract final class MantiqCorners {
  static const hairline = 1.0;
  static const subtle = 3.0;
  static const round = 999.0;
}

abstract final class MantiqMotion {
  static const feedback = Duration(milliseconds: 140);
  static const transition = Duration(milliseconds: 190);
}

abstract final class MantiqTheme {
  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        fontFamily: 'IBMPlexSansArabic',
        scaffoldBackgroundColor: MantiqColors.canvas,
        colorScheme: const ColorScheme.dark(
          primary: MantiqColors.signal,
          secondary: MantiqColors.peak,
          surface: MantiqColors.raised,
          onSurface: MantiqColors.ink,
          outline: MantiqColors.rule,
        ),
        dividerColor: MantiqColors.rule,
        iconTheme: const IconThemeData(color: MantiqColors.secondary),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: MantiqColors.raised,
          contentTextStyle: TextStyle(color: MantiqColors.ink, fontSize: 12),
          behavior: SnackBarBehavior.floating,
        ),
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: MantiqColors.signal,
          selectionColor: Color(0x553C8172),
          selectionHandleColor: MantiqColors.signal,
        ),
        sliderTheme: const SliderThemeData(
          activeTrackColor: MantiqColors.signal,
          inactiveTrackColor: MantiqColors.rule,
          thumbColor: MantiqColors.signal,
          overlayColor: Color(0x223C8172),
          trackHeight: 2,
          thumbShape: RoundSliderThumbShape(enabledThumbRadius: 5),
          overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
        ),
      );
}
