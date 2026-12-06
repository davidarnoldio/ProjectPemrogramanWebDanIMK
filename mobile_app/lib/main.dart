import 'package:flutter/material.dart';
import 'package:ug_attendance_mobile/screens/splash_screen.dart';
import 'package:ug_attendance_mobile/theme/swiss_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const UGAttendanceApp());
}

class UGAttendanceApp extends StatelessWidget {
  const UGAttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UG Attendance',
      debugShowCheckedModeBanner: false,
      theme: SwissTheme.lightTheme,
      home: const SplashScreen(),
    );
  }
}
