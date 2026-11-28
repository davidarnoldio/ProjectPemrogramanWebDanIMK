import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ug_attendance_mobile/services/api_service.dart';
import 'package:ug_attendance_mobile/widgets/batik_widgets.dart';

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
  bool _showCustomUrl = false;

  String? _selectedSessionId;

  @override
  void initState() {
    super.initState();
    _selectedSessionId = widget.preselectedSessionId;
    if (_selectedSessionId == null) {
      _loadFirstAvailableSession();
    }
  }

  Future<void> _loadFirstAvailableSession() async {
    try {
      final nim = widget.student["nim"]?.toString();
      if (nim == null || nim.isEmpty) return;
      final dash = await _apiService.getStudentDashboard(nim);
      final active = (dash["activeSessions"] as List<dynamic>?) ?? [];
      final all = (dash["sessions"] as List<dynamic>?) ?? [];
      final chosen = active.isNotEmpty ? active.first : (all.isNotEmpty ? all.first : null);
      if (chosen != null && chosen["id"] != null && mounted) {
        setState(() {
          _selectedSessionId = chosen["id"].toString();
        });
      }
    } catch (_) {}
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
      backgroundColor: const Color(0xFF140224),
      appBar: AppBar(
        backgroundColor: const Color(0xFF140224),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "Pengajuan Izin / Dispensasi",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(3),
          child: BatikRibbonTrim(height: 3),
        ),
      ),
      body: BatikPageBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Student summary card - Solid White
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: const Color(0xFFFAF5FF),
                      foregroundColor: const Color(0xFF581C87),
                      child: Text(
                        (widget.student["name"] ?? "M").substring(0, 1),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.student["name"] ?? "Mahasiswa",
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "NIM: ${widget.student["nim"]} • Kelas ${widget.student["class_group"]}",
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Select Type
              const Text(
                "TIPE DISPENSASI",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFDE047),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedType = "IZIN";
                        });
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: _selectedType == "IZIN"
                              ? const Color(0xFFFDE047)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _selectedType == "IZIN"
                                ? const Color(0xFFFDE047)
                                : const Color(0xFFE2E8F0),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.assignment_outlined,
                              color: _selectedType == "IZIN"
                                  ? const Color(0xFF140224)
                                  : const Color(0xFF581C87),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "IZIN KEPERLUAN",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: _selectedType == "IZIN"
                                    ? const Color(0xFF140224)
                                    : const Color(0xFF0F172A),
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
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: _selectedType == "SAKIT"
                              ? const Color(0xFF38BDF8)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _selectedType == "SAKIT"
                                ? const Color(0xFF38BDF8)
                                : const Color(0xFFE2E8F0),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.medical_services_outlined,
                              color: _selectedType == "SAKIT"
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFF0284C7),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "SURAT SAKIT",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: _selectedType == "SAKIT"
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Reason
              const Text(
                "ALASAN / KETERANGAN",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFDE047),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _reasonController,
                maxLines: 4,
                style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14),
                decoration: InputDecoration(
                  hintText: "Jelaskan alasan ketidakhadiran Anda secara terperinci...",
                  hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFF581C87), width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Attachment Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "LAMPIRAN SURAT / BUKTI RESMI",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFDE047),
                      letterSpacing: 0.5,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _showCustomUrl = !_showCustomUrl;
                      });
                    },
                    icon: Icon(
                      _showCustomUrl ? Icons.visibility_off : Icons.link,
                      size: 14,
                      color: const Color(0xFFCBD5E1),
                    ),
                    label: Text(
                      _showCustomUrl ? "Sembunyikan URL" : "Edit URL Manual",
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFCBD5E1),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Solid White Interactive Document Attachment Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _selectedType == "SAKIT"
                                ? const Color(0xFFEFF6FF)
                                : const Color(0xFFFAF5FF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _selectedType == "SAKIT"
                                  ? const Color(0xFFBFDBFE)
                                  : const Color(0xFFE9D5FF),
                            ),
                          ),
                          child: Icon(
                            _selectedType == "SAKIT"
                                ? Icons.medical_services_rounded
                                : Icons.file_present_rounded,
                            color: _selectedType == "SAKIT"
                                ? const Color(0xFF2563EB)
                                : const Color(0xFF7E22CE),
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _attachedFileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDCFCE7),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      "Siap Unggah",
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _attachedFileSize,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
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
                          "Pilih / Ganti Berkas Surat",
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF581C87),
                          side: const BorderSide(color: Color(0xFF7E22CE), width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.link, color: Color(0xFF581C87)),
                    hintText: "https://...",
                    hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFF581C87), width: 1.5),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 28),

              // Submit Button - Solid White
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF581C87),
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF581C87)),
                          ),
                        )
                      : const Text(
                          "Kirim Pengajuan ke Dosen",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF581C87),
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
