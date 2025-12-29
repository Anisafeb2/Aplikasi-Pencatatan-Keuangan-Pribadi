import 'package:flutter/material.dart';
import 'package:uts/login.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();


  // Inisialisasi Supabase sebelum aplikasi berjalan
  await Supabase.initialize(
    url: 'https://ewwawglkzooxphihprxv.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImV3d2F3Z2xrem9veHBoaWhwcnh2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjQyMzg0MDYsImV4cCI6MjA3OTgxNDQwNn0.Iv-38JRdO9a5-8aBsXo4X6mWJ01GnqySmDFOyMuxlVM',
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Finance App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const LoginScreen(), // tetap mulai dari login
    );
  }
}
