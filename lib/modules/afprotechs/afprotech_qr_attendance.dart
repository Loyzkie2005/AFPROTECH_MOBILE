import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:http/http.dart' as http;
import 'config/api_config.dart';
import '../../../services/user_session.dart';

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scanAnimation;
  late final MobileScannerController _cameraController;
  bool _isProcessing = false;
  String? _lastScannedCode;

  @override
  void initState() {
    super.initState();
    _cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      torchEnabled: false,
      returnImage: false,
    );
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat(reverse: true);
    _scanAnimation = Tween<double>(
      begin: 0,
      end: 220,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _cameraController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _recordAttendance(String studentId) async {
    if (_isProcessing) return;

    if (mounted) {
      setState(() => _isProcessing = true);
    }

    try {
      // First, check if attendance is still open
      final countdownUrls = AfprotechApiConfig.getCountdownUrls();
      bool isAttendanceOpen = false;

      for (final url in countdownUrls) {
        try {
          debugPrint('📡 Checking attendance status from $url');
          final res = await http
              .get(Uri.parse(url))
              .timeout(const Duration(seconds: 3));
          if (res.statusCode == 200) {
            final data = json.decode(res.body);
            if (data['success'] == true && data['countdown'] != null) {
              final endTimeValue = data['countdown']['endTime'];
              final endTime = endTimeValue is int
                  ? DateTime.fromMillisecondsSinceEpoch(endTimeValue)
                  : DateTime.parse(endTimeValue.toString());
              if (endTime.isAfter(DateTime.now())) {
                isAttendanceOpen = true;
                debugPrint('✅ Attendance is open');
                break;
              }
            }
          }
        } catch (e) {
          debugPrint('❌ Failed to check attendance status from $url: $e');
          continue;
        }
      }

      if (!isAttendanceOpen) {
        debugPrint('❌ Attendance is closed');
        if (mounted) {
          _showErrorSnackbar(
            'Attendance is closed. Cannot record attendance at this time.',
          );
          setState(() => _isProcessing = false);
        }
        return;
      }

      final urls = AfprotechApiConfig.allServers
          .map(
            (server) =>
                '$server/modules/afprotech/backend/afprotechs_record_attendance.php',
          )
          .toList();

      Map<String, dynamic>? response;

      for (final url in urls) {
        try {
          debugPrint('📡 Trying attendance URL: $url');
          final res = await http
              .post(Uri.parse(url), body: {'student_id': studentId})
              .timeout(const Duration(seconds: 5));

          if (res.statusCode == 200) {
            response = json.decode(res.body);
            debugPrint('✅ Attendance response: $response');
            break;
          }
        } catch (e) {
          debugPrint('❌ Failed URL $url: $e');
          continue;
        }
      }

      if (response != null && mounted) {
        if (response['success'] == true) {
          final student = response['student'] as Map<String, dynamic>?;
          final alreadyRecorded = response['already_recorded'] == true;

          if (alreadyRecorded) {
            // Show warning for duplicate scan
            HapticFeedback.heavyImpact();
            _showAlreadyRecordedDialog(
              studentName: (student?['name'] ?? 'Unknown').toString(),
              studentId: (student?['id_number'] ?? studentId).toString(),
            );
          } else {
            // Show success for new attendance
            HapticFeedback.mediumImpact();
            final yr = (student?['year'] ?? '').toString();
            final sec = (student?['section'] ?? '').toString();
            // If section already contains year (e.g., "3A"), use it directly
            // Otherwise combine year + section (e.g., "3" + "A" = "3A")
            String yearSection;
            if (sec.isNotEmpty && RegExp(r'^\d').hasMatch(sec)) {
              yearSection = sec; // Section already has year prefix
            } else {
              yearSection = '$yr$sec'.trim();
            }
            if (yearSection.isEmpty) yearSection = 'N/A';

            _showSuccessDialog(
              studentName: (student?['name'] ?? 'Unknown').toString(),
              studentId: (student?['id_number'] ?? studentId).toString(),
              section: yearSection,
              course: (student?['course'] ?? '').toString(),
              year: yr,
              alreadyRecorded: false,
            );
          }
        } else {
          _showErrorSnackbar(
            (response['message'] ?? 'Failed to record attendance').toString(),
          );
        }
      } else {
        _showErrorSnackbar('Could not connect to server');
      }
    } catch (e) {
      debugPrint('❌ Attendance error: $e');
      _showErrorSnackbar('Error: $e');
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
      // Reset last scanned code after a short delay to allow scanning different codes
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() => _lastScannedCode = null);
        }
      });
    }
  }

  void _showMismatchDialog({
    required String scannedId,
    required String loggedInId,
  }) {
    HapticFeedback.heavyImpact();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Error Icon
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close_rounded,
                color: Colors.white,
                size: 50,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Attendance Signin Denied!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.qr_code, color: Colors.red.shade700, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Scanned ID: $scannedId',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.person, color: Colors.red.shade700, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your ID: $loggedInId',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Section: 3A',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Please scan your own ID card.',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAlreadyRecordedDialog({
    required String studentName,
    required String studentId,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Warning Icon
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.orange.shade600,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.warning_rounded,
                color: Colors.white,
                size: 50,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Already Recorded!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.orange,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              studentName,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF333333),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'ID: $studentId',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.orange.shade700,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This student has already recorded attendance today.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.orange.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade600,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessDialog({
    required String studentName,
    required String studentId,
    required String section,
    required String course,
    required String year,
    required bool alreadyRecorded,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // User Icon at top
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Color(0xFF000080),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person, color: Colors.white, size: 50),
            ),
            const SizedBox(height: 16),
            // Student Name
            Text(
              studentName,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF333333),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            // Section Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF000080),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                section,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Student ID
            Text(
              'ID: $studentId',
              style: const TextStyle(fontSize: 14, color: Color(0xFF666666)),
            ),
            if (course.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                course,
                style: const TextStyle(fontSize: 13, color: Color(0xFF888888)),
              ),
            ],
          ],
        ),
        actions: [
          Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF000080),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'OK',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              ),
              if (alreadyRecorded) ...[
                const SizedBox(height: 8),
                Text(
                  'Already Recorded',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange.shade700,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _showErrorSnackbar(String message) {
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(top: 50, left: 16, right: 16, bottom: 16),
      ),
    );
  }

  void _onDetect(BuildContext context, BarcodeCapture capture) async {
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final String? code = barcodes.first.rawValue;
    if (code == null || code.isEmpty) return;

    // Prevent duplicate processing of the SAME code while processing
    if (_isProcessing) return;

    // Allow scanning different codes immediately, only block same code
    if (code == _lastScannedCode) {
      debugPrint("📱 Same QR code detected, skipping: $code");
      return;
    }

    // Update last scanned code
    if (mounted) {
      setState(() => _lastScannedCode = code);
    }
    debugPrint("📱 QR Code RAW: $code");

    // Extract student ID from QR code - handle various formats
    String scannedStudentId = code.trim();

    // Try to extract numeric student ID from the QR code
    // QR might contain: just ID, "ID|name", JSON, or other formats
    if (code.contains('|')) {
      scannedStudentId = code.split('|').first.trim();
    }

    // Try to find a student ID in the code (10 digits or alphanumeric like 33A)
    final idMatch = RegExp(r'(\d{10}|\d+[A-Za-z]+|\d+)').firstMatch(code);
    if (idMatch != null) {
      scannedStudentId = idMatch.group(1)!;
    }

    // Get logged-in user's student ID
    final loggedInStudentId = (UserSession.studentId ?? '').trim();

    debugPrint(
      "📱 Extracted ID: '$scannedStudentId', Logged-in ID: '$loggedInStudentId'",
    );

    // Verify the scanned QR matches the logged-in user
    // Only check if user is logged in (has a student ID)
    if (loggedInStudentId.isNotEmpty && scannedStudentId.isNotEmpty) {
      // Compare the scanned QR code with logged-in user's ID
      if (scannedStudentId != loggedInStudentId) {
        // QR code doesn't match logged-in user - show error
        debugPrint(
          "📱 ID MISMATCH! Scanned: $scannedStudentId, Expected: $loggedInStudentId",
        );
        _showMismatchDialog(
          scannedId: scannedStudentId,
          loggedInId: loggedInStudentId,
        );
        return;
      }
      debugPrint("📱 ID MATCH! Proceeding with attendance...");
    }

    // Record attendance for the scanned student
    await _recordAttendance(scannedStudentId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          "Attendance Scanner",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF000080),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: ValueListenableBuilder<TorchState>(
              valueListenable: _cameraController.torchState,
              builder: (context, state, child) {
                if (state == TorchState.on) {
                  return const Icon(Icons.flashlight_on);
                } else {
                  return const Icon(Icons.flashlight_off);
                }
              },
            ),
            onPressed: () => _cameraController.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch),
            onPressed: () => _cameraController.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        alignment: Alignment.center,
        children: [
          // Camera View
          MobileScanner(
            controller: _cameraController,
            onDetect: (capture) => _onDetect(context, capture),
          ),
          // Processing Overlay
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Recording attendance...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          // Instructional overlays at the top
          Positioned(
            top: 75,
            left: 0,
            right: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.qr_code, size: 54, color: Colors.white),
                const SizedBox(height: 14),
                const Text(
                  'Position QR Code Inside Frame',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 3),
                const Text(
                  'Hold steady for scanning',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          // Scanner Overlay
          Center(
            child: SizedBox(
              width: 260,
              height: 260,
              child: Stack(
                children: [
                  Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.8),
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _scanAnimation,
                    builder: (context, child) {
                      return Positioned(
                        left: 10,
                        right: 10,
                        top: _scanAnimation.value,
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: _isProcessing
                                ? Colors.orange.withValues(alpha: 0.9)
                                : Colors.green.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    (_isProcessing
                                            ? Colors.orange
                                            : Colors.green)
                                        .withValues(alpha: 0.35),
                                blurRadius: 2,
                                spreadRadius: 0.5,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
