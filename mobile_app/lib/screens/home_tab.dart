import 'package:flutter/material.dart';
import 'package:ug_attendance_mobile/screens/permission_screen.dart';
import 'package:ug_attendance_mobile/widgets/aesthetic_page.dart';

class HomeTab extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic>? dashboardData;
  final Future<void> Function()? onRefresh;
  final VoidCallback onOpenScanner;
  final VoidCallback onNavigateToSchedule;
  final VoidCallback onNavigateToHistory;

  const HomeTab({
    super.key,
    required this.student,
    this.dashboardData,
    this.onRefresh,
    required this.onOpenScanner,
    required this.onNavigateToSchedule,
    required this.onNavigateToHistory,
  });

  String _formatIndonesianDate() {
    final now = DateTime.now();
    const days = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    final dayName = days[now.weekday % 7];
    final monthName = months[now.month - 1];
    return '$dayName, ${now.day} $monthName ${now.year}';
  }

  String _todayIndonesianDayName() {
    const fullDays = [
      'Minggu',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
    ];
    return fullDays[DateTime.now().weekday % 7];
  }

  bool _isSameLocalDay(dynamic isoValue) {
    if (isoValue == null) return false;
    final parsed = DateTime.tryParse(isoValue.toString())?.toLocal();
    if (parsed == null) return false;
    final now = DateTime.now();
    return parsed.year == now.year &&
        parsed.month == now.month &&
        parsed.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final studentName = student["name"] ?? "Mahasiswa";
    final firstName = studentName.toString().split(" ").first;

    final stats = dashboardData?["stats"] as Map<String, dynamic>?;
    final double attendanceRate =
        (stats?["attendanceRate"] as num?)?.toDouble() ?? 0.0;
    final double progressValue = (attendanceRate / 100.0).clamp(0.0, 1.0);
    final schedulesList = (dashboardData?["schedules"] as List<dynamic>?) ?? [];
    final activeSessionsList =
        (dashboardData?["activeSessions"] as List<dynamic>?) ?? [];
    final attendancesList =
        (dashboardData?["attendances"] as List<dynamic>?) ?? [];
    final allSessionsList =
        (dashboardData?["sessions"] as List<dynamic>?) ?? [];

    // Detect if there is an active session that hasn't been scanned by this student
    dynamic unattemptedActiveSession;
    try {
      unattemptedActiveSession = activeSessionsList.firstWhere(
        (sess) {
          final sessId = sess["id"];
          return !attendancesList.any(
            (a) => a["session_id"] == sessId && a["status"] == "HADIR",
          );
        },
        orElse: () => null,
      );
    } catch (_) {
      unattemptedActiveSession = null;
    }

    final formattedDate = _formatIndonesianDate();
    final todayDayName = _todayIndonesianDayName();

    final todaySchedulesList = schedulesList.where((item) {
      final scheduleDay =
          (item["schedule_day"] ?? "").toString().trim().toLowerCase();
      final classId = item["id"];
      final hasOpenSession = activeSessionsList.any(
        (sess) => sess["class_id"] == classId && sess["status"] == "OPEN",
      );
      return scheduleDay == todayDayName.toLowerCase() || hasOpenSession;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: AestheticPageWrapper(
          child: RefreshIndicator(
            onRefresh: onRefresh ?? () async {},
            color: const Color(0xFF581C87),
            backgroundColor: Colors.white,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Top Brand Header: Gunadarma Logo + "UG ATTENDANCE" + Action Menu
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Hero(
                            tag: 'ug_brand_logo',
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                border: Border.all(
                                  color: const Color(0xFFE7E7EB),
                                  width: 1.5,
                                ),
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/images/logogundar.png',
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(
                                    Icons.school_rounded,
                                    size: 20,
                                    color: Color(0xFF542080),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'UG ATTENDANCE',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF3B0764),
                                  letterSpacing: 0.3,
                                  height: 1.1,
                                ),
                              ),
                              Text(
                                'Universitas Gunadarma',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.menu_rounded,
                          size: 20,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // 2. Clean Swiss Minimalist Greeting Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF542080),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Halo, $firstName',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                formattedDate,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.82),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.school_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Live Active Attendance Alert Banner (Clean Harmonious Academic Style)
                  if (unattemptedActiveSession != null) ...[
                    SwissPressable(
                      onTap: onOpenScanner,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: const Color(0xFFD1FAE5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: Color(0xFF047857),
                                  size: 22,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 7,
                                        color: Color(0xFF059669),
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        "SESI PRESENSI AKTIF",
                                        style: TextStyle(
                                          color: Color(0xFF047857),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    unattemptedActiveSession["classes"]?["courses"]?["name"] ??
                                        unattemptedActiveSession["topic"] ??
                                        "Mata Kuliah Berlangsung",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF0F172A),
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF059669),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                children: [
                                  Text(
                                    "Scan",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 3),
                                  Icon(Icons.arrow_forward_rounded, size: 14, color: Colors.white),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 3. Attendance Gauge Card (Solid White Card + Emerald Ring)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFE2E8F0),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF581C87).withValues(alpha: 0.05),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Emerald Green Circular Gauge
                        SizedBox(
                          width: 66,
                          height: 66,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 66,
                                height: 66,
                                child: CircularProgressIndicator(
                                  value: progressValue,
                                  strokeWidth: 6.5,
                                  backgroundColor: const Color(0xFFDCFCE7), // Soft mint track
                                  valueColor: const AlwaysStoppedAnimation<Color>(
                                    Color(0xFF10B981), // Vibrant emerald progress
                                  ),
                                  strokeCap: StrokeCap.round,
                                ),
                              ),
                              const Icon(
                                Icons.check_rounded,
                                color: Color(0xFF10B981),
                                size: 24,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${attendanceRate.toStringAsFixed(1).replaceAll('.', ',')}%',
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF0F172A),
                                  letterSpacing: -0.6,
                                  height: 1.0,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Total Kehadiran',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFAF5FF),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFE9D5FF),
                            ),
                          ),
                          child: const Text(
                            'Target >=75%',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF7E22CE),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // 4. Section: Jadwal Kuliah Hari Ini & Date Indicator
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 16,
                            color: Color(0xFF581C87),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Jadwal Kuliah Hari Ini',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        formattedDate,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // 5. Course Schedule Cards (Filtered for Today + Active Rescheduled Sessions)
                  if (todaySchedulesList.isNotEmpty) ...[
                    ...todaySchedulesList.map((item) {
                      final courseName = (item["courses"]?["name"] ??
                          item["name"] ??
                          "Mata Kuliah") as String;
                      final courseTime =
                          "${item["start_time"] ?? "08.00"} - ${item["end_time"] ?? "10.00"} WIB";
                      final courseRoom =
                          "Kelas ${item["class_name"] ?? student["class_group"] ?? "-"} • ${item["room"] ?? "Ruang Kuliah"}";

                      final classId = item["id"];
                      dynamic matchingActiveSession;
                      try {
                        matchingActiveSession = activeSessionsList.firstWhere(
                          (sess) =>
                              sess["class_id"] == classId &&
                              sess["status"] == "OPEN",
                          orElse: () => null,
                        );
                      } catch (_) {
                        matchingActiveSession = null;
                      }

                      dynamic matchingAttendance;
                      try {
                        matchingAttendance = attendancesList.firstWhere(
                          (att) {
                            final sess = allSessionsList.firstWhere(
                              (s) => s["id"] == att["session_id"],
                              orElse: () => null,
                            );
                            if (sess == null || sess["class_id"] != classId) {
                              return false;
                            }
                            final isCurrentActive = matchingActiveSession != null &&
                                sess["id"] == matchingActiveSession["id"];
                            final isTodaySession = _isSameLocalDay(
                                  sess["started_at"] ?? sess["created_at"],
                                ) ||
                                _isSameLocalDay(att["scanned_at"]);
                            return isCurrentActive || isTodaySession;
                          },
                          orElse: () => null,
                        );
                      } catch (_) {
                        matchingAttendance = null;
                      }

                      String badgeText = "Menunggu";
                      bool isHadir = false;
                      Color badgeColor = const Color(0xFF64748B);
                      Color badgeBgColor = const Color(0xFFF1F5F9);

                      if (matchingAttendance != null) {
                        final status = (matchingAttendance["status"] ?? "HADIR")
                            .toString()
                            .toUpperCase();
                        if (status == "HADIR") {
                          badgeText = "Hadir";
                          isHadir = true;
                          badgeColor = const Color(0xFF15803D);
                          badgeBgColor = const Color(0xFFDCFCE7);
                        } else if (status == "IZIN") {
                          badgeText = "Izin";
                          isHadir = false;
                          badgeColor = const Color(0xFF1D4ED8);
                          badgeBgColor = const Color(0xFFDBEAFE);
                        } else if (status == "SAKIT") {
                          badgeText = "Sakit";
                          isHadir = false;
                          badgeColor = const Color(0xFFB45309);
                          badgeBgColor = const Color(0xFFFEF3C7);
                        }
                      } else if (matchingActiveSession != null) {
                        badgeText = "Live (Scan)";
                        isHadir = false;
                        badgeColor = const Color(0xFF7E22CE);
                        badgeBgColor = const Color(0xFFF3E8FF);
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildCourseCard(
                          icon: Icons.code_rounded,
                          title: courseName,
                          time: courseTime,
                          room: courseRoom,
                          badgeText: badgeText,
                          isHadir: isHadir,
                          badgeColor: badgeColor,
                          badgeBgColor: badgeBgColor,
                        ),
                      );
                    }),
                  ] else if (schedulesList.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE7E7EB)),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.event_available_outlined,
                            size: 30,
                            color: Color(0xFF542080),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tidak Ada Jadwal Hari $todayDayName',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF171717),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Tidak ada perkuliahan terjadwal untuk hari ini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF777780),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: onNavigateToSchedule,
                            child: const Text(
                              'Lihat Jadwal Mingguan →',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF542080),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE7E7EB)),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.event_note_outlined,
                            size: 32,
                            color: Color(0xFF777780),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Belum Ada Jadwal Kuliah',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF171717),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Jadwal perkuliahan Anda akan tampil di sini setelah diunggah oleh Admin/Dosen.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF777780),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 22),

                  // 6. Quick Dynamic 5s QR Presensi Action Banner (Swiss Flat Primary)
                  SwissPressable(
                    onTap: onOpenScanner,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF542080),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.qr_code_scanner_rounded,
                              color: Color(0xFF542080),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Presensi QR Dinamis (5 Detik)',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Scan barcode di proyektor kelas',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFFF3E8FF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              children: [
                                Text(
                                  'Scan',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF542080),
                                  ),
                                ),
                                SizedBox(width: 2),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: Color(0xFF542080),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 7. Grid Actions: Jadwal, Riwayat, Dispensasi
                  Row(
                    children: [
                      Expanded(
                        child: _buildActionTile(
                          icon: Icons.calendar_month_rounded,
                          title: 'Jadwal Kuliah',
                          subtitle: 'Minggu ini',
                          onTap: onNavigateToSchedule,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildActionTile(
                          icon: Icons.history_rounded,
                          title: 'Riwayat Hadir',
                          subtitle: 'Catatan presensi',
                          onTap: onNavigateToHistory,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildActionTile(
                          icon: Icons.assignment_turned_in_rounded,
                          title: 'Dispensasi',
                          subtitle: 'Surat izin sakit',
                          onTap: () {
                            Navigator.push(
                              context,
                              AestheticPageRoute(
                                type: SwissTransitionType.editorialSlide,
                                page: PermissionScreen(student: student),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCourseCard({
    required IconData icon,
    required String title,
    required String time,
    required String room,
    required String badgeText,
    required bool isHadir,
    Color? badgeColor,
    Color? badgeBgColor,
  }) {
    final effectiveBgColor =
        badgeBgColor ?? (isHadir ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9));
    final effectiveTextColor =
        badgeColor ?? (isHadir ? const Color(0xFF15803D) : const Color(0xFF64748B));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFFAF5FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFE9D5FF),
              ),
            ),
            child: Icon(
              icon,
              color: const Color(0xFF581C87),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$time • $room',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: effectiveBgColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: effectiveTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SwissPressable(
      onTap: onTap,
      pressedScale: 0.96,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE7E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFFAF5FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE9D5FF)),
              ),
              child: Icon(
                icon,
                size: 18,
                color: const Color(0xFF581C87),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
