import 'package:flutter/material.dart';

void main() {
  runApp(const BeApp());
}

class BeApp extends StatelessWidget {
  const BeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BE App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121417),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0A7EA4),
          brightness: Brightness.dark,
        ),
      ),
      home: const EmptyHomePage(),
    );
  }
}

class EmptyHomePage extends StatelessWidget {
  const EmptyHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: SizedBox(
          key: Key('be-mark'),
          width: 28,
          height: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xFF0A7EA4),
              borderRadius: BorderRadius.all(Radius.circular(2)),
            ),
          ),
        ),
      ),
    );
  }
}
