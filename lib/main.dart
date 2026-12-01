import 'package:flutter/material.dart';
import 'package:pre_manager/splash_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz;
//import 'login_page.dart'; // Make sure this file exists

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://cljldjsjrydyvdudysxp.supabase.co',      // Replace with your Supabase URL
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNsamxkanNqcnlkeXZkdWR5c3hwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTM2MTQxNjMsImV4cCI6MjA2OTE5MDE2M30.55mIc6uXr5TyauK5Mo8d8S-tlhTXKj7j-HRUPRog0IU',                        // Replace with your Supabase anon key
  );
  tz.initializeTimeZones();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PreManager',
      theme: ThemeData(primarySwatch: Colors.blue),
      //home: LoginPage(), // 👈 Make sure this matches the filename and class
      home: const SplashScreen(),
    );
  }
}
