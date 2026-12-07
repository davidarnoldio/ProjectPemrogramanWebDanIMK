import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ug_attendance_mobile/screens/home_tab.dart';
import 'package:ug_attendance_mobile/screens/schedule_tab.dart';
import 'package:ug_attendance_mobile/screens/history_tab.dart';
import 'package:ug_attendance_mobile/screens/profile_tab.dart';
import 'package:ug_attendance_mobile/screens/qr_scanner_screen.dart';
import 'package:ug_attendance_mobile/services/api_service.dart';
import 'package:ug_attendance_mobile/widgets/aesthetic_page.dart';
import 'package:ug_attendance_mobile/widgets/batik_widgets.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> student;

  const HomeScreen({super.key, required this.student});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  late final PageController _pageController;
  Map<String, dynamic>? _dashboardData;
  late Map<String, dynamic> _currentStudent;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _currentStudent = Map<String, dynamic>.from(widget.student);
    _loadDashboard();
    // Auto-sync every 3 seconds to keep mobile and web synchronized in real-time
    _syncTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) {
        _loadDashboardSilently();
      }
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _currentIndex = index;
    });
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _loadDashboard() async {
    try {
      final nim = (_currentStudent["nim"] ?? "10124001").toString();
      final data = await ApiService().getStudentDashboard(nim);
      if (mounted) {
        setState(() {
          _dashboardData = data;
          if (data["student"] != null && data["student"] is Map) {
            _currentStudent = Map<String, dynamic>.from(data["student"]);
          }
        });
      }
    } catch (e) {
      debugPrint("Failed to load student dashboard: $e");
    }
  }

  Future<void> _loadDashboardSilently() async {
    try {
      final nim = (_currentStudent["nim"] ?? "10124001").toString();
      final data = await ApiService().getStudentDashboard(nim);
      if (mounted) {
        setState(() {
          _dashboardData = data;
          if (data["student"] != null && data["student"] is Map) {
            _currentStudent = Map<String, dynamic>.from(data["student"]);
          }
        });
      }
    } catch (_) {
      // Silently ignore temporary poll disconnects
    }
  }

  void _openScanner() {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      AestheticPageRoute(
        type: SwissTransitionType.modalSlideUp,
        page: QRScannerScreen(
          student: _currentStudent,
          onScanSuccess: () {
            _loadDashboard();
            setState(() {});
          },
        ),
      ),
    );
  }

  void _openSchedulePage() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      AestheticPageRoute(
        type: SwissTransitionType.editorialSlide,
        page: Scaffold(
          backgroundColor: const Color(0xFFF7F7F8),
          appBar: AppBar(
            backgroundColor: const Color(0xFFFFFFFF),
            foregroundColor: const Color(0xFF171717),
            title: const Text(
              'Jadwal Kuliah',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Color(0xFF171717),
              ),
            ),
            elevation: 0,
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: Color(0xFFE7E7EB)),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF171717)),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: BatikPageBackground(
            isLight: true,
            child: ScheduleTab(
              student: _currentStudent,
              schedules: _dashboardData?["schedules"] as List<dynamic>?,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      HomeTab(
        student: _currentStudent,
        dashboardData: _dashboardData,
        onRefresh: _loadDashboard,
        onOpenScanner: _openScanner,
        onNavigateToSchedule: _openSchedulePage,
        onNavigateToHistory: () => _selectTab(1),
      ),
      HistoryTab(
        student: _currentStudent,
        attendances: _dashboardData?["attendances"] as List<dynamic>?,
        sessions: _dashboardData?["sessions"] as List<dynamic>?,
        onRefresh: _loadDashboard,
      ),
      ProfileTab(
        student: _currentStudent,
        onNavigateToSchedule: _openSchedulePage,
        onNavigateToHistory: () => _selectTab(1),
      ),
    ];

    final Alignment indicatorAlignment = _currentIndex == 0
        ? Alignment.centerLeft
        : _currentIndex == 1
            ? Alignment.center
            : Alignment.centerRight;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F8),
      body: BatikPageBackground(
        isLight: true,
        child: PageView(
          controller: _pageController,
          physics: const BouncingScrollPhysics(),
          onPageChanged: (index) {
            if (_currentIndex != index) {
              HapticFeedback.selectionClick();
              setState(() {
                _currentIndex = index;
              });
            }
          },
          children: pages,
        ),
      ),

      // Swiss Minimalist QR Scanner Action Button with tactile press
      floatingActionButton: SwissPressable(
        onTap: _openScanner,
        pressedScale: 0.93,
        enableHaptic: false,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: const Color(0xFF542080),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF542080).withValues(alpha: 0.22),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.qr_code_scanner_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,

      // Clean 3-Tab Bottom Navigation Bar with Sliding Top Indicator
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFFFFFFF),
          border: Border(
            top: BorderSide(
              color: Color(0xFFE7E7EB),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Stack(
              children: [
                AnimatedAlign(
                  alignment: indicatorAlignment,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: FractionallySizedBox(
                    widthFactor: 1 / 3,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        width: 28,
                        height: 3,
                        decoration: const BoxDecoration(
                          color: Color(0xFF542080),
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(
                      index: 0,
                      icon: Icons.home_rounded,
                      label: 'Beranda',
                      isSelected: _currentIndex == 0,
                    ),
                    _buildNavItem(
                      index: 1,
                      icon: Icons.history_rounded,
                      label: 'Riwayat',
                      isSelected: _currentIndex == 1,
                    ),
                    _buildNavItem(
                      index: 2,
                      icon: Icons.person_rounded,
                      label: 'Profil',
                      isSelected: _currentIndex == 2,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
    required bool isSelected,
  }) {
    const activeColor = Color(0xFF542080);
    const inactiveColor = Color(0xFF777780);

    return Expanded(
      child: InkWell(
        onTap: () => _selectTab(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: Icon(
                icon,
                size: 22,
                color: isSelected ? activeColor : inactiveColor,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
