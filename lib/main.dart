import 'package:flutter/material.dart';

import 'design/tokens.dart';
import 'screens/home_screen.dart';

void main() => runApp(const MantiqAlTayrApp());

class MantiqAlTayrApp extends StatelessWidget {
  const MantiqAlTayrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'منطق الطير',
      debugShowCheckedModeBanner: false,
      theme: MantiqTheme.dark,
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: HomeScreen(),
      ),
    );
  }
}
