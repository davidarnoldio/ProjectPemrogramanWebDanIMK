import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ug_attendance_mobile/widgets/aesthetic_page.dart';

class ScheduleTab extends StatefulWidget {
  final Map<String, dynamic> student;
  final List<dynamic>? schedules;

  const ScheduleTab({
    super.key,
    required this.student,
    this.schedules,
  });

  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  late int _selectedDayIndex;
  late int _previousDayIndex;

  static const List<String> _shortDays = ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab"];
  static const List<String> _fullDayNames = ["Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu"];

  late final List<Map<String, String>> _weekdays;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    // Monday = 1 .. Saturday = 6; if Sunday (7), default to Monday (0)
    _selectedDayIndex = (now.weekday >= 1 && now.weekday <= 6) ? now.weekday - 1 : 0;
    _previousDayIndex = _selectedDayIndex;
    final monday = now.subtract(Duration(days: now.weekday - 1));
    _weekdays = List.generate(6, (i) {
      final d = monday.add(Duration(days: i));
      return {"day": _shortDays[i], "date": "${d.day}"};
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: AestheticPageWrapper(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  children: [
                    const Text(
                      'Jadwal Kuliah',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Text(
                        'T.A. 2026/2027 Ganjil',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF581C87),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Horizontal Weekday Selector - Clean Academic Purple for selected, White for unselected
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(_weekdays.length, (index) {
                    final isSelected = index == _selectedDayIndex;
                    final item = _weekdays[index];
                    return GestureDetector(
                      onTap: () {
                        if (_selectedDayIndex == index) return;
                        HapticFeedback.selectionClick();
                        setState(() {
                          _previousDayIndex = _selectedDayIndex;
                          _selectedDayIndex = index;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 48,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0xFF542080) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF542080)
                                : const Color(0xFFE7E7EB),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item["day"]!,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.85)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item["date"]!,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),

              const SizedBox(height: 18),

              // Class list for selected day with directional slide transition
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final slideForward = _selectedDayIndex >= _previousDayIndex;
                    final offsetTween = Tween<Offset>(
                      begin: Offset(slideForward ? 0.14 : -0.14, 0),
                      end: Offset.zero,
                    );
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: offsetTween.animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: Builder(
                    key: ValueKey<int>(_selectedDayIndex),
                    builder: (context) {
                      final allClasses = widget.schedules ?? const <dynamic>[];
                      final selectedFullDay = _fullDayNames[_selectedDayIndex].toLowerCase();
                      final displayedClasses = allClasses.where((item) {
                        final day = (item["schedule_day"] ?? "").toString().trim().toLowerCase();
                        return day == selectedFullDay;
                      }).toList();

                      if (displayedClasses.isEmpty) {
                        return Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE7E7EB)),
                            ),
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.event_busy_rounded,
                                  size: 44,
                                  color: Color(0xFF777780),
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Belum Ada Jadwal Kuliah',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF171717),
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Jadwal perkuliahan belum diunggah oleh Dosen Pengampu.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF777780),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                        itemCount: displayedClasses.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = displayedClasses[index];
                          final startTime = item["start_time"]?.toString();
                          final endTime = item["end_time"]?.toString();
                          final timeLabel = (startTime != null && endTime != null)
                              ? "$startTime - $endTime"
                              : (item["time"]?.toString() ?? "-");
                          final courseLabel = (item["courses"] is Map
                                  ? item["courses"]["name"]?.toString()
                                  : null) ??
                              item["course"]?.toString() ??
                              item["name"]?.toString() ??
                              "Mata Kuliah";
                          final lecturerLabel = (item["lecturers"] is Map
                                  ? item["lecturers"]["name"]?.toString()
                                  : null) ??
                              item["lecturer"]?.toString();
                          final classNameLabel = item["class_name"]?.toString();
                          final roomRaw = item["room"]?.toString() ?? "Ruang Kuliah";
                          final roomLabel = classNameLabel != null
                              ? "Kelas $classNameLabel • $roomRaw"
                              : roomRaw;
                          final statusLabel = item["status"]?.toString() ??
                              (item["schedule_day"]?.toString() ?? "Terjadwal");

                          return SwissStaggerItem(
                            index: index,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFE7E7EB)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.access_time_rounded,
                                            size: 14,
                                            color: Color(0xFF777780),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            timeLabel,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF777780),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: (item["bgColor"] as Color?) ?? const Color(0xFFF5EFFA),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          statusLabel,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: (item["color"] as Color?) ?? const Color(0xFF542080),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    courseLabel,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF171717),
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lecturerLabel != null ? "$roomLabel • $lecturerLabel" : roomLabel,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF777780),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
