import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:ug_attendance_mobile/theme/swiss_theme.dart';

class AttendanceSuccessScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final String courseName;
  final String timeFormatted;
  final String roomInfo;
  final String parentPhone;

  const AttendanceSuccessScreen({
    super.key,
    required this.student,
    this.courseName = "Mata Kuliah",
    this.timeFormatted = "Tercatat Real-Time",
    this.roomInfo = "Ruang Kuliah",
    this.parentPhone = "-",
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SwissColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 28.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),

              // Success Icon / Lottie
              Center(
                child: SizedBox(
                  width: 112,
                  height: 112,
                  child: Lottie.asset(
                    'assets/lottie/success_check.json',
                    repeat: false,
                    animate: true,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: 80,
                        height: 80,
                        decoration: const BoxDecoration(
                          color: SwissColors.successBg,
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.check_rounded,
                            color: SwissColors.success,
                            size: 44,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Heading & Subtitle (High Contrast Swiss Editorial)
              const Text(
                'Presensi Berhasil',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: SwissColors.primaryText,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Kehadiran Anda telah tercatat otomatis pada sistem akademik Universitas Gunadarma.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  color: SwissColors.secondaryText,
                  height: 1.45,
                ),
              ),

              const SizedBox(height: 28),

              // Structured Verification Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: SwissColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SwissColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            courseName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: SwissColors.primaryText,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: SwissColors.successBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: SwissColors.successBorder),
                          ),
                          child: const Text(
                            'Hadir',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: SwissColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: SwissColors.secondaryText,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            timeFormatted,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: SwissColors.secondaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.meeting_room_outlined,
                          size: 15,
                          color: SwissColors.secondaryText,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            roomInfo,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: SwissColors.secondaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: SwissColors.border),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(
                          Icons.mark_chat_read_outlined,
                          size: 16,
                          color: SwissColors.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Notifikasi WhatsApp dikirim ke wali ($parentPhone)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: SwissColors.success,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Primary Purple CTA Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SwissColors.primaryPurple,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Kembali ke Beranda',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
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
}
