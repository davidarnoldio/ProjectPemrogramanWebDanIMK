import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ug_attendance_mobile/services/api_service.dart';

class PermissionScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final String? preselectedSessionId;
  final VoidCallback? onSubmitted;

  const PermissionScreen({
    super.key,
    required this.student,
    this.preselectedSessionId,
    this.onSubmitted,
  });

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> {
  final ApiService _apiService = ApiService();
  final ImagePicker _imagePicker = ImagePicker();
  String _selectedType = "IZIN"; // "IZIN" or "SAKIT"
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _attachmentController = TextEditingController();
  String _attachedFileName = "Belum ada lampiran dipilih";
  String _attachedFileSize = "Opsional • Foto atau dokumen pendukung";
  bool _isLoading = false;
  bool _loadingSessions = true;
  bool _showCustomUrl = false;

  String? _selectedSessionId;
  List<Map<String, dynamic>> _availableSessions = [];

  @override
  void initState() {
    super.initState();
    _selectedSessionId = widget.preselectedSessionId;
    _loadAvailableSessions();
  }

  Future<void> _loadAvailableSessions() async {
    try {
      final nim = widget.student["nim"]?.toString();
      if (nim == null || nim.isEmpty) {
        if (mounted) setState(() => _loadingSessions = false);
        return;
      }
      final dash = await _apiService.getStudentDashboard(nim);
      final active = (dash["activeSessions"] as List<dynamic>?) ?? [];
      final all = (dash["sessions"] as List<dynamic>?) ?? [];

      final seenIds = <String>{};
      final merged = <Map<String, dynamic>>[];

      for (final raw in [...active, ...all]) {
        if (raw is Map) {
          final mapItem = Map<String, dynamic>.from(raw);
          final id = mapItem["id"]?.toString();
          if (id != null && id.isNotEmpty && !seenIds.contains(id)) {
            seenIds.add(id);
            merged.add(mapItem);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _availableSessions = merged;
        if (_selectedSessionId == null || !seenIds.contains(_selectedSessionId)) {
          _selectedSessionId = merged.isNotEmpty ? merged.first["id"].toString() : null;
        }
        _loadingSessions = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingSessions = false;
        });
      }
    }
  }

  String _formatSessionOptionLabel(Map<String, dynamic> sess) {
    final courseName = sess["classes"]?["courses"]?["name"]?.toString() ??
        sess["topic"]?.toString() ??
        "Mata Kuliah";
    final meeting = sess["meeting_number"]?.toString() ?? "-";
    final isOpen = sess["status"]?.toString().toUpperCase() == "OPEN";
    return "$courseName • Pertemuan $meeting${isOpen ? ' (Aktif)' : ''}";
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (picked == null) return;

      setState(() {
        _isLoading = true;
      });

      final bytes = await picked.readAsBytes();
      final base64Str = base64Encode(bytes);
      final ext = picked.name.split('.').last.toLowerCase();
      final mime = ext == 'png' ? 'image/png' : 'image/jpeg';
      final dataUri = "data:$mime;base64,$base64Str";

      final uploadRes = await _apiService.uploadAttachment(
        base64Data: dataUri,
        fileName: picked.name,
      );

      if (!mounted) return;
      if (uploadRes["success"] == true && uploadRes["url"] != null) {
        final kb = (bytes.length / 1024).toStringAsFixed(0);
        setState(() {
          _attachedFileName = picked.name;
          _attachedFileSize = "$kb KB • Terunggah";
          _attachmentController.text = uploadRes["url"].toString();
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(uploadRes["error"] ?? "Gagal mengunggah lampiran."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Gagal memilih gambar: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showAttachmentPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  "Pilih Sumber Dokumen / Foto",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Unggah surat keterangan sakit dokter atau surat izin dispensasi resmi.",
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF5FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF581C87)),
                  ),
                  title: const Text(
                    "Ambil Foto Surat dengan Kamera",
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF0F172A)),
                  ),
                  subtitle: const Text("Foto langsung surat keterangan fisik Anda", style: TextStyle(fontSize: 11)),
                  onTap: () {
                    Navigator.pop(context);
                    _pickAndUploadImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: Color(0xFF2563EB)),
                  ),
                  title: const Text(
                    "Pilih dari Galeri Smartphone",
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF0F172A)),
                  ),
                  subtitle: const Text("Pilih berkas/gambar dari galeri HP", style: TextStyle(fontSize: 11)),
                  onTap: () {
                    Navigator.pop(context);
                    _pickAndUploadImage(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleSubmit() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Alasan permohonan izin/sakit wajib diisi."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final sessionId = _selectedSessionId ?? widget.preselectedSessionId;
      final studentId = widget.student["id"]?.toString();
      if (sessionId == null || sessionId.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Belum ada sesi perkuliahan aktif/tersedia untuk pengajuan izin."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      if (studentId == null || studentId.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Identitas mahasiswa tidak valid. Silakan login ulang."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final res = await _apiService.submitPermission(
        sessionId: sessionId,
        studentId: studentId,
        type: _selectedType,
        reason: reason,
        attachmentUrl: _attachmentController.text.trim(),
      );

      if (!mounted) return;

      if (res["success"] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Pengajuan izin berhasil dikirim ke Dosen Pengampu."),
            backgroundColor: Color(0xFF15803D),
          ),
        );
        widget.onSubmitted?.call();
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res["error"] ?? "Gagal mengirim pengajuan izin."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFFFF),
        foregroundColor: const Color(0xFF171717),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF171717)),
        title: const Text(
          "Pengajuan Izin / Dispensasi",
          style: TextStyle(
            color: Color(0xFF171717),
            fontWeight: FontWeight.w700,
            fontSize: 17,
            letterSpacing: -0.2,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE7E7EB)),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Student summary card - Swiss Minimalist Surface
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFFFF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE7E7EB)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: const Color(0xFFF5EFFA),
                      foregroundColor: const Color(0xFF542080),
                      child: Text(
                        (widget.student["name"] ?? "M").toString().substring(0, 1).toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.student["name"] ?? "Mahasiswa",
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: Color(0xFF171717),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "NIM ${widget.student["nim"] ?? "-"} • Kelas ${widget.student["class_group"] ?? "-"}",
                            style: const TextStyle(
                              fontSize: 12,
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
              const SizedBox(height: 22),

              // Session Selector (Course & Meeting Number)
              const Text(
                "MATA KULIAH & SESI PERTEMUAN",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF777780),
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 10),
              if (_loadingSessions)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE7E7EB)),
                  ),
                  child: const Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF542080)),
                        ),
                      ),
                      SizedBox(width: 10),
                      Text(
                        "Memuat daftar sesi perkuliahan...",
                        style: TextStyle(fontSize: 13, color: Color(0xFF777780)),
                      ),
                    ],
                  ),
                )
              else if (_availableSessions.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF4E6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF5D49B)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFFD98A24)),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          "Belum ada sesi pertemuan yang dibuka oleh Dosen untuk kelas Anda.",
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF171717),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _availableSessions.any((s) => s["id"]?.toString() == _selectedSessionId)
                      ? _selectedSessionId
                      : _availableSessions.first["id"].toString(),
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF542080)),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE7E7EB)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE7E7EB)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF542080), width: 1.5),
                    ),
                  ),
                  items: _availableSessions.map((sess) {
                    final id = sess["id"].toString();
                    return DropdownMenuItem<String>(
                      value: id,
                      child: Text(
                        _formatSessionOptionLabel(sess),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF171717),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedSessionId = val;
                    });
                  },
                ),

              const SizedBox(height: 22),

              // Select Type (High Contrast Swiss Label)
              const Text(
                "TIPE DISPENSASI",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF777780),
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedType = "IZIN";
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: _selectedType == "IZIN"
                              ? const Color(0xFF542080)
                              : const Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedType == "IZIN"
                                ? const Color(0xFF542080)
                                : const Color(0xFFE7E7EB),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.assignment_outlined,
                              color: _selectedType == "IZIN"
                                  ? Colors.white
                                  : const Color(0xFF542080),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "IZIN KEPERLUAN",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _selectedType == "IZIN"
                                    ? Colors.white
                                    : const Color(0xFF171717),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedType = "SAKIT";
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: _selectedType == "SAKIT"
                              ? const Color(0xFFD98A24)
                              : const Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedType == "SAKIT"
                                ? const Color(0xFFD98A24)
                                : const Color(0xFFE7E7EB),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.medical_services_outlined,
                              color: _selectedType == "SAKIT"
                                  ? Colors.white
                                  : const Color(0xFFD98A24),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "SURAT SAKIT",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _selectedType == "SAKIT"
                                    ? Colors.white
                                    : const Color(0xFF171717),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Reason
              const Text(
                "ALASAN / KETERANGAN",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF777780),
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _reasonController,
                maxLines: 4,
                style: const TextStyle(color: Color(0xFF171717), fontSize: 14),
                decoration: InputDecoration(
                  hintText: "Jelaskan alasan ketidakhadiran Anda secara terperinci...",
                  hintStyle: const TextStyle(color: Color(0xFF777780)),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE7E7EB)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE7E7EB)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF542080), width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Attachment Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "LAMPIRAN SURAT / BUKTI",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF777780),
                      letterSpacing: 0.7,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _showCustomUrl = !_showCustomUrl;
                      });
                    },
                    icon: Icon(
                      _showCustomUrl ? Icons.visibility_off_outlined : Icons.link_rounded,
                      size: 14,
                      color: const Color(0xFF542080),
                    ),
                    label: Text(
                      _showCustomUrl ? "Sembunyikan URL" : "Edit URL Manual",
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF542080),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Swiss Minimalist Attachment Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE7E7EB)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _selectedType == "SAKIT"
                                ? const Color(0xFFFEF4E6)
                                : const Color(0xFFF5EFFA),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _selectedType == "SAKIT"
                                ? Icons.medical_services_outlined
                                : Icons.file_present_outlined,
                            color: _selectedType == "SAKIT"
                                ? const Color(0xFFD98A24)
                                : const Color(0xFF542080),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _attachedFileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: Color(0xFF171717),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _attachedFileSize,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF777780),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _showAttachmentPicker,
                        icon: const Icon(Icons.attach_file_rounded, size: 16),
                        label: const Text(
                          "Pilih / Unggah Berkas Surat",
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF542080),
                          side: const BorderSide(color: Color(0xFF542080), width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (_showCustomUrl) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _attachmentController,
                  style: const TextStyle(color: Color(0xFF171717), fontSize: 13),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.link, color: Color(0xFF542080)),
                    hintText: "https://...",
                    hintStyle: const TextStyle(color: Color(0xFF777780)),
                    filled: true,
                    fillColor: Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE7E7EB)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF542080), width: 1.5),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 28),

              // Submit Button - Swiss Primary Purple
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF542080),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          "Kirim Pengajuan ke Dosen",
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
