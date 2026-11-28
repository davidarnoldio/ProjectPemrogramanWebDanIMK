import 'package:dio/dio.dart';

class ApiService {
  // Current PC Wi-Fi LAN IP (updated to 192.168.100.99)
  static String baseUrl = "http://192.168.100.99:3000";
  static String? authToken;

  // Auto-discovery candidate hosts covering all development environments:
  // 1. Current PC Wi-Fi IP (Physical Phone)
  // 2. 10.0.2.2 (Android Emulator host loopback)
  // 3. localhost / 127.0.0.1 (Web, Windows Desktop, iOS Simulator)
  static List<String> get candidateHosts => [
    baseUrl,
    "http://192.168.100.99:3000",
    "http://10.0.2.2:3000",
    "http://localhost:3000",
    "http://127.0.0.1:3000",
    "http://192.168.100.58:3000",
  ];

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 4),
      headers: {
        "Content-Type": "application/json",
      },
    ),
  )..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = authToken;
          if (token != null && token.isNotEmpty) {
            options.headers["Authorization"] = "Bearer $token";
          }
          handler.next(options);
        },
      ),
    );

  /// Authenticate student via NIM and password on server with auto-host discovery
  Future<Map<String, dynamic>> login(String nim, String password) async {
    final hostsToTry = candidateHosts.toSet().toList();
    String lastNetworkError = "Gagal terhubung ke server kampus. Pastikan server web telah dijalankan (npm run dev).";

    for (final host in hostsToTry) {
      try {
        final res = await _dio.post(
          "$host/api/auth/login",
          data: {
            "identifier": nim,
            "password": password,
            "role": "STUDENT",
          },
        );

        if (res.statusCode == 200 && res.data["success"] == true) {
          baseUrl = host;
          authToken = res.data["token"]?.toString();
          return {
            "success": true,
            "student": res.data["student"],
            "token": res.data["token"],
            "mustChangePassword": res.data["mustChangePassword"] == true,
          };
        }

        if (res.statusCode == 400 || res.statusCode == 401 || res.statusCode == 404) {
          baseUrl = host;
          return {
            "success": false,
            "error": res.data["error"] ?? "NIM atau kata sandi tidak valid.",
          };
        }
      } on DioException catch (e) {
        if (e.response?.data != null) {
          baseUrl = host;
          return {
            "success": false,
            "error": e.response?.data?["error"] ?? "NIM atau kata sandi tidak valid.",
          };
        }
        lastNetworkError = "Tidak dapat menjangkau server di $host (Port 3000).";
      } catch (err) {
        lastNetworkError = err.toString();
      }
    }

    return {
      "success": false,
      "error": "Gagal terhubung ke server kampus. $lastNetworkError Pastikan server Next.js telah dijalankan dengan 'npm run dev' di PC.",
    };
  }

  /// Get student profile, enrolled courses, and attendance records
  Future<Map<String, dynamic>> getStudentDashboard(String nim) async {
    final hostsToTry = {baseUrl, ...candidateHosts}.toList();

    for (final host in hostsToTry) {
      try {
        final res = await _dio.get(
          "$host/api/student/me",
          queryParameters: {"nim": nim},
        );
        if (res.statusCode == 200) {
          baseUrl = host;
          return res.data;
        }
      } catch (_) {}
    }

    throw Exception("Gagal memuat data mahasiswa: Server tidak dapat dijangkau.");
  }

  /// Scan dynamic QR code and validate token with auto-host retry
  Future<Map<String, dynamic>> submitScan({
    required String sessionId,
    required String token,
    required String studentNim,
    required String studentId,
    String? preferredHost,
    String? deviceId,
    double? latitude,
    double? longitude,
  }) async {
    final hostsToTry = <String>[];
    if (preferredHost != null && preferredHost.isNotEmpty) {
      hostsToTry.add(preferredHost.startsWith("http") ? preferredHost : "http://$preferredHost");
    }
    hostsToTry.addAll(candidateHosts);
    final uniqueHosts = hostsToTry.toSet().toList();

    String lastError = "Gagal terhubung ke server kampus.";

    for (final host in uniqueHosts) {
      try {
        final res = await _dio.post(
          "$host/api/attendance/scan",
          data: {
            "sessionId": sessionId,
            "token": token,
            "studentNim": studentNim,
            "studentId": studentId,
            "deviceId": deviceId,
            "latitude": latitude,
            "longitude": longitude,
          },
        );

        if (res.statusCode == 200) {
          baseUrl = host;
          return {
            "success": true,
            "message": res.data["message"] ?? "Presensi Berhasil!",
            "data": res.data["data"],
          };
        }
      } on DioException catch (e) {
        if (e.response?.data != null) {
          return {
            "success": false,
            "error": e.response?.data?["error"] ?? "Token QR tidak valid.",
            "code": e.response?.data?["code"] ?? "ERROR",
          };
        }
        lastError = "Koneksi ke $host terputus atau tidak dapat dijangkau.";
      } catch (err) {
        lastError = err.toString();
      }
    }

    return {
      "success": false,
      "error": lastError,
      "code": "NETWORK_ERROR",
    };
  }

  /// Submit leave of absence / medical note (Izin / Sakit)
  Future<Map<String, dynamic>> submitPermission({
    required String sessionId,
    required String studentId,
    required String type, // "IZIN" or "SAKIT"
    required String reason,
    String? attachmentUrl,
  }) async {
    final hostsToTry = {baseUrl, ...candidateHosts}.toList();

    for (final host in hostsToTry) {
      try {
        final res = await _dio.post(
          "$host/api/student/permissions",
          data: {
            "session_id": sessionId,
            "student_id": studentId,
            "type": type,
            "reason": reason,
            "attachment_url": attachmentUrl,
          },
        );
        if (res.statusCode == 200 || res.statusCode == 201) {
          baseUrl = host;
          return {
            "success": true,
            "message": res.data["message"] ?? "Surat izin berhasil diajukan.",
          };
        }
      } on DioException catch (e) {
        if (e.response?.data != null) {
          return {
            "success": false,
            "error": e.response?.data?["error"] ?? "Gagal mengajukan izin.",
          };
        }
      } catch (_) {}
    }

    return {
      "success": false,
      "error": "Gagal terhubung ke server untuk mengajukan izin.",
    };
  }

  /// Upload permission attachment file
  Future<Map<String, dynamic>> uploadAttachment({
    required String base64Data,
    required String fileName,
  }) async {
    final hostsToTry = {baseUrl, ...candidateHosts}.toList();

    for (final host in hostsToTry) {
      try {
        final res = await _dio.post(
          "$host/api/upload",
          data: {
            "base64": base64Data,
            "name": fileName,
          },
        );
        if (res.statusCode == 200) {
          baseUrl = host;
          return {
            "success": true,
            "url": res.data["url"],
            "fileName": res.data["fileName"],
          };
        }
      } catch (_) {}
    }

    return {"success": false, "error": "Gagal mengunggah file ke server."};
  }

  /// Change password when must_change_password is true
  Future<Map<String, dynamic>> changePassword({
    required String nim,
    required String newPassword,
    String? currentPassword,
  }) async {
    final hostsToTry = {baseUrl, ...candidateHosts}.toList();

    for (final host in hostsToTry) {
      try {
        final res = await _dio.post(
          "$host/api/student/change-password",
          data: {
            "nim": nim,
            "newPassword": newPassword,
            if (currentPassword != null) "currentPassword": currentPassword,
          },
        );
        if (res.statusCode == 200) {
          baseUrl = host;
          return {
            "success": true,
            "message": res.data["message"] ?? "Password berhasil diperbarui.",
          };
        }
      } on DioException catch (e) {
        if (e.response?.data != null) {
          return {
            "success": false,
            "error": e.response?.data?["error"] ?? "Gagal mengubah kata sandi.",
          };
        }
      } catch (_) {}
    }

    return {
      "success": false,
      "error": "Gagal menghubungi server untuk mengubah password.",
    };
  }
}
