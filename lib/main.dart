import 'package:flutter/material.dart';
import 'screens/game_screen.dart'; // Importa el archivo que creamos

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Carrera Espacial',
      theme: ThemeData(brightness: Brightness.dark),
      home: const GameScreen(),
    );
  }
}