import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ug_attendance_mobile/widgets/aesthetic_page.dart';

class HistoryTab extends StatefulWidget {
  final Map<String, dynamic> student;
  final List<dynamic>? historyRecords;
  final List<dynamic>? sessions;
  final List<dynamic>? attendances;
  final Future<void> Function()? onRefresh;

  const HistoryTab({
    super.key,
    required this.student,
    this.historyRecords,
    this.sessions,
    this.attendances,
    this.onRefresh,
  });

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  String _selectedCourse = "Semua Mata Kuliah";
  String _selectedMonth = "Semua Bulan";

  static String _monthName(int month) {
    const months = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"];
    if (month >= 1 && month <= 12) return months[month - 1];
    return "";
  }

  List<Map<String, dynamic>> get _allRecords {
    if (widget.attendances != null && widget.attendances!.isNotEmpty) {
      final List<Map<String, dynamic>> list = [];
      for (final att in widget.attendances!) {
        dynamic session;
        if (widget.sessions != null) {
          try {
            session = widget.sessions!.firstWhere(
              (s) => s['id'] == att['session_id'],
              orElse: () => null,
            );
          } catch (_) {
            session = null;
          }
        }

        final statusStr = (att['status'] ?? 'HADIR').toString().toUpperCase();
        Color color;
        Color bgColor;
        IconData icon;

        switch (statusStr) {
          case 'IZIN':
            color = const Color(0xFFD98A24);
            bgColor = const Color(0xFFFEF4E6);
            icon = Icons.assignment_turned_in_rounded;
            break;
          case 'SAKIT':
            color = const Color(0xFFD98A24);
            bgColor = const Color(0xFFFEF4E6);
            icon = Icons.medical_services_rounded;
            break;
          case 'ALPA':
            color = const Color(0xFFD43B3B);
            bgColor = const Color(0xFFFDECEC);
            icon = Icons.cancel_rounded;
            break;
          case 'HADIR':
          default:
            color = const Color(0xFF168653);
            bgColor = const Color(0xFFE8F5EE);
            icon = Icons.check_circle_rounded;
            break;
        }

        final rawDate = (att['scanned_at'] ?? session?['date'] ?? session?['created_at'] ?? '').toString();
        String formattedDate = "Hari ini";
        String formattedTime = "-";
        String monthLabel = "Bulan Ini";
        if (rawDate.isNotEmpty) {
          try {
            final dt = DateTime.parse(rawDate).toLocal();
            formattedDate = "${dt.day} ${_monthName(dt.month)} ${dt.year}";
            formattedTime = "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} WIB";
            monthLabel = "${_monthName(dt.month)} ${dt.year}";
          } catch (_) {
            formattedDate = rawDate;
          }
        }

        final courseName = (session != null && session['classes'] != null && session['classes']['courses'] != null)
            ? session['classes']['courses']['name'].toString()
            : (session != null && session['course_name'] != null)
                ? session['course_name'].toString()
                : "Mata Kuliah Kampus";

        final topic = (session != null && session['topic'] != null)
            ? "Pertemuan: ${session['topic']}"
            : "Pertemuan Perkuliahan";

        list.add({
          "date": formattedDate,
          "time": formattedTime,
          "month": monthLabel,
          "course": courseName,
          "topic": topic,
          "status": statusStr[0] + statusStr.substring(1).toLowerCase(),
          "color": color,
          "bgColor": bgColor,
          "icon": icon,
        });
      }
      if (list.isNotEmpty) return list;
    }
    return [];
  }

  List<String> get _courseOptions {
    final set = <String>{"Semua Mata Kuliah"};
    for (final r in _allRecords) {
      final c = r["course"]?.toString();
      if (c != null && c.isNotEmpty) set.add(c);
    }
    return set.toList();
  }

  List<String> get _monthOptions {
    final set = <String>{"Semua Bulan"};
    for (final r in _allRecords) {
      final m = r["month"]?.toString();
      if (m != null && m.isNotEmpty) set.add(m);
    }
    return set.toList();
  }

  List<Map<String, dynamic>> get _displayRecords {
    return _allRecords.where((r) {
      final matchCourse = _selectedCourse == "Semua Mata Kuliah" ||
          r["course"] == _selectedCourse;
      final matchMonth =
          _selectedMonth == "Semua Bulan" || r["month"] == _selectedMonth;
      return matchCourse && matchMonth;
    }).toList();
  }

  void _showFilterSheet({
    required String title,
    required List<String> options,
    required String currentValue,
    required ValueChanged<String> onSelected,
  }) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFFFFFF),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7E7EB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF171717),
                  ),
                ),
                const SizedBox(height: 10),
                ...options.map((opt) {
                  final active = opt == currentValue;
                  return InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelected(opt);
                      Navigator.pop(ctx);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFFF5EFFA)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active
                              ? const Color(0xFFE3D3F2)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              opt,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight:
                                    active ? FontWeight.w700 : FontWeight.w500,
                                color: active
                                    ? const Color(0xFF542080)
                                    : const Color(0xFF171717),
                              ),
                            ),
                          ),
                          if (active)
                            const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: Color(0xFF542080),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  int _countStatus(String status) {
    return _displayRecords.where((r) => (r["status"] as String).toLowerCase() == status.toLowerCase()).length;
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
              // Top Header
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Text(
                  'Riwayat Presensi',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF171717),
                    letterSpacing: -0.4,
                  ),
                ),
              ),

              // Interactive Filter Row - Clean Swiss Surface
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: SwissPressable(
                        onTap: () => _showFilterSheet(
                          title: "Filter Mata Kuliah",
                          options: _courseOptions,
                          currentValue: _selectedCourse,
                          onSelected: (val) =>
                              setState(() => _selectedCourse = val),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _selectedCourse != "Semua Mata Kuliah"
                                  ? const Color(0xFF542080)
                                  : const Color(0xFFE7E7EB),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _selectedCourse,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF171717),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.keyboard_arrow_down_rounded,
                                  size: 18, color: Color(0xFF542080)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SwissPressable(
                      onTap: () => _showFilterSheet(
                        title: "Filter Bulan",
                        options: _monthOptions,
                        currentValue: _selectedMonth,
                        onSelected: (val) =>
                            setState(() => _selectedMonth = val),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedMonth != "Semua Bulan"
                                ? const Color(0xFF542080)
                                : const Color(0xFFE7E7EB),
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              _selectedMonth,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF171717),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.keyboard_arrow_down_rounded,
                                size: 18, color: Color(0xFF542080)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 4 Stat Summary Pills (Exact Swiss Semantic Palette)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    _buildStatPill("Hadir", "${_countStatus('Hadir')}", const Color(0xFFE8F5EE),
                        const Color(0xFF168653)),
                    const SizedBox(width: 8),
                    _buildStatPill("Izin", "${_countStatus('Izin')}", const Color(0xFFFEF4E6),
                        const Color(0xFFD98A24)),
                    const SizedBox(width: 8),
                    _buildStatPill("Sakit", "${_countStatus('Sakit')}", const Color(0xFFFEF4E6),
                        const Color(0xFFD98A24)),
                    const SizedBox(width: 8),
                    _buildStatPill("Alpa", "${_countStatus('Alpa')}", const Color(0xFFFDECEC),
                        const Color(0xFFD43B3B)),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Chronological list - Solid White Cards with Smooth Filter Transition
              Expanded(
                child: RefreshIndicator(
                  color: const Color(0xFF542080),
                  backgroundColor: Colors.white,
                  onRefresh: widget.onRefresh ?? () async {},
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    child: _displayRecords.isEmpty
                        ? ListView(
                            key: ValueKey("empty-$_selectedCourse-$_selectedMonth"),
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 60),
                              Center(
                                child: Text(
                                  "Belum ada riwayat presensi tercatat.",
                                  style: TextStyle(
                                    color: Color(0xFF777780),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            key: ValueKey("list-$_selectedCourse-$_selectedMonth-${_displayRecords.length}"),
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                            itemCount: _displayRecords.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final record = _displayRecords[index];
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
                                          Text(
                                            "${record['date']} • ${record['time']}",
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF777780),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: record["bgColor"] as Color,
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              record["status"] as String,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: record["color"] as Color,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        record["course"] as String,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF171717),
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        record["topic"] as String,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w400,
                                          color: Color(0xFF777780),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatPill(
      String label, String value, Color bgColor, Color textColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
