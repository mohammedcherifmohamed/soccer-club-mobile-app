import 'package:flutter/material.dart';
import 'model.dart';
import 'screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  runApp(MaterialApp(
    title: 'Soccer Star',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: ink).copyWith(primary: ink),
      appBarTheme: const AppBarTheme(backgroundColor: ink, foregroundColor: Colors.white),
    ),
    home: const HomeScreen(),
  ));
}
