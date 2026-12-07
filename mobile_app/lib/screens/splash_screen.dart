import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ug_attendance_mobile/screens/login_screen.dart';
import 'package:ug_attendance_mobile/screens/home_screen.dart';
import 'package:ug_attendance_mobile/services/api_service.dart';
import 'package:ug_attendance_mobile/widgets/aesthetic_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _scaleAnimation = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _controller.forward();

    // Auto-navigate after 2.3 seconds with session check
    Future.delayed(const Duration(milliseconds: 2300), () {
      if (mounted) {
        _checkSessionAndNavigate();
      }
    });
  }

  Future<void> _checkSessionAndNavigate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedServer = prefs.getString("server_url");
      if (savedServer != null && savedServer.trim().isNotEmpty) {
        ApiService.baseUrl = savedServer.trim();
      }
      final sessionStr = prefs.getString("student_session");
      final tokenStr = prefs.getString("auth_token");
      if (sessionStr != null &&
          sessionStr.isNotEmpty &&
          tokenStr != null &&
          tokenStr.isNotEmpty) {
        ApiService.authToken = tokenStr;
        final student = jsonDecode(sessionStr) as Map<String, dynamic>;
        if (mounted) {
          Navigator.pushReplacement(
            context,
            AestheticPageRoute(
              page: HomeScreen(student: student),
              type: SwissTransitionType.revealFadeScale,
            ),
          );
          return;
        }
      }
    } catch (e) {
      debugPrint("Error reading session: $e");
    }

    if (mounted) {
      Navigator.pushReplacement(
        context,
        AestheticPageRoute(
          page: const LoginScreen(),
          type: SwissTransitionType.revealFadeScale,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F8),
      body: GestureDetector(
        onTap: _checkSessionAndNavigate,
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Center Editorial Brand Block
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _controller,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _scaleAnimation.value,
                            child: Opacity(
                              opacity: _fadeAnimation.value,
                              child: Hero(
                                tag: 'ug_brand_logo',
                                child: Container(
                                  width: 96,
                                  height: 96,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFFFF),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFE7E7EB),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Image.asset(
                                    'assets/images/logogundar.png',
                                    fit: BoxFit.contain,
                                    errorBuilder: (context, error, stackTrace) =>
                                        const Icon(
                                      Icons.school_rounded,
                                      size: 40,
                                      color: Color(0xFF542080),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 28),

                      // Minimal Editorial University Label
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5EFFA),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE3D3F2)),
                        ),
                        child: const Text(
                          'UNIVERSITAS GUNADARMA',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF542080),
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Bold Swiss Heading
                      const Text(
                        'UG ATTENDANCE',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF171717),
                          letterSpacing: -0.4,
                        ),
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        'Sistem Presensi Perkuliahan Digital',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF777780),
                        ),
                      ),

                      const SizedBox(height: 36),

                      // Minimal Linear Progress Indicator
                      SizedBox(
                        width: 120,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: const LinearProgressIndicator(
                            minHeight: 3,
                            backgroundColor: Color(0xFFE7E7EB),
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF542080)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Minimal Institutional Footer
              const Positioned(
                bottom: 28,
                left: 24,
                right: 24,
                child: Column(
                  children: [
                    Text(
                      'Biro Administrasi Akademik & Kemahasiswaan (BAAK)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF777780),
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Akreditasi Unggul BAN-PT • Versi 2.0',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF777780),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
