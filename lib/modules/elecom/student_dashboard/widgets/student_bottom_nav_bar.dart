import 'package:centralized_societree/main.dart';
import 'package:flutter/material.dart';
import 'dart:ui';
import 'dart:async';
import '../../services/elecom_voting_service.dart';
import 'package:centralized_societree/services/user_session.dart';
import '../services/student_dashboard_service.dart';
import 'package:centralized_societree/modules/elecom/voting/voting_screen.dart';
import 'package:centralized_societree/modules/elecom/voting/voting_receipt_screen.dart';
import 'package:centralized_societree/modules/elecom/voting/receipt_landing_screen.dart';
import 'package:centralized_societree/modules/elecom/widgets/voting_action_button.dart';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:centralized_societree/config/api_config.dart';
import 'package:get/get.dart';
import 'package:centralized_societree/modules/elecom/student_dashboard/controllers/elecom_nav_controller.dart';

class StudentBottomNavBar {
  // Session-scoped notification state
  static final ValueNotifier<int> _unreadCount = ValueNotifier<int>(0);
  static String? _lastSeenTs; // ISO string
  static String? _latestServerTs; // ISO string
  static Timer? _notifTimer;
  // Results visibility for dynamic bottom bar labeling
  static final ValueNotifier<bool> _resultsVisible = ValueNotifier<bool>(false);
  static Timer? _windowTimer;
  // Window-closed flag for immediate local gating
  static final ValueNotifier<bool> _windowEnded = ValueNotifier<bool>(false);
  // Window-not-started flag for instant gating
  static final ValueNotifier<bool> _windowNotStarted = ValueNotifier<bool>(false);
  // Public read-only accessors (instant checks for other screens)
  static bool get windowEnded => _windowEnded.value;
  static bool get windowNotStarted => _windowNotStarted.value;
  // Public: ping listeners when Home is tapped to trigger a refresh in dashboard parts that subscribe
  static final ValueNotifier<int> homeRefreshTick = ValueNotifier<int>(0);

  static bool _truthy(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      final s = v.toLowerCase();
      return s == '1' || s == 'true' || s == 'open' || s == 'yes' || s == 'allowed';
    }
    return false;
  }

  static bool _hasLocalReceipt(String sid) {
    if (sid.isEmpty) return false;
    if (UserSession.lastReceiptStudentId != sid) return false;
    final ridAny = UserSession.lastReceiptId;
    final selAny = UserSession.lastReceiptSelections;
    bool hasId = false;
    if (ridAny is num) {
      hasId = (ridAny as num) > 0;
    } else if (ridAny is String) {
      final t = (ridAny).trim();
      hasId = t.isNotEmpty && t != '0' && t.toLowerCase() != 'null';
    }
    bool hasSelections = false;
    if (selAny is Iterable) {
      hasSelections = (selAny as Iterable).isNotEmpty;
    } else if (selAny is Map) {
      hasSelections = (selAny as Map).isNotEmpty;
    } else if (selAny is String) {
      final t = (selAny as String).trim();
      hasSelections = t.isNotEmpty && t != '[]' && t != '{}' && t.toLowerCase() != 'null';
    }
    return hasId && hasSelections;
  }

  static bool _isWithinWindow(String? start, String? end) {
    if ((start == null || start.isEmpty) && (end == null || end.isEmpty)) return true;
    DateTime? s, e;
    try { if (start != null && start.isNotEmpty) s = DateTime.parse(start); } catch (_) {}
    try { if (end != null && end.isNotEmpty) e = DateTime.parse(end); } catch (_) {}
    final now = DateTime.now();
    if (s != null && now.isBefore(s)) return false;
    if (e != null && now.isAfter(e)) return false;
    return true;
  }

  static Future<bool> _checkVotingOpen(String sid) async {
    try {
      final list = await ElecomVotingService.getVotingStatus(sid);
      if (list.isEmpty) return false; // strict: consider closed when no data
      for (final m in list) {
        final open = _truthy(m['open'] ?? m['is_open'] ?? m['voting_open'] ?? m['window_open'] ?? m['allowed'] ?? m['status']);
        final start = (m['start'] ?? m['window_start'] ?? m['opens_at'] ?? '').toString();
        final end = (m['end'] ?? m['window_end'] ?? m['closes_at'] ?? '').toString();
        final within = _isWithinWindow(start, end);
        if (open && within) return true;
      }
      return false;
    } catch (_) {
      return false; // strict: block on network errors to prevent late voting
    }
  }

  static Widget? build({
    required BuildContext context,
    required bool isElecom,
    required bool isMenuOpen,
    bool isVisible = true,
  }) {
    if (!isElecom) return null;

    final theme = Theme.of(context);

    // Best-effort refresh of notification timestamp each build
    _refreshNotifications();
    // Start background polling every 30s to detect new notifications
    _notifTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      _refreshNotifications();
    });
    // Refresh results visibility now and every 60s
    _refreshResultsVisibility();
    _windowTimer ??= Timer.periodic(const Duration(seconds: 60), (_) {
      _refreshResultsVisibility();
    });

    final ctrl = Get.put(ElecomNavController());
    ctrl.bindTo(_resultsVisible, _unreadCount);
    // We're on the Elecom dashboard; default highlight should be Home
    if (ctrl.currentIndex.value != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ctrl.currentIndex.value != 0) {
          ctrl.currentIndex.value = 0;
        }
      });
    }
    Widget wrappedNavBar = ListenableBuilder(
      listenable: themeNotifier,
      builder: (context, child) {
        final currentIsDarkMode = themeNotifier.isDarkMode;
        return ClipRect(
          child: AnimatedOpacity(
            opacity: isVisible ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: AnimatedSlide(
              offset: isVisible ? Offset.zero : const Offset(0, 1),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              child: Container(
                color: currentIsDarkMode
                    ? const Color(0xFF121212)
                    : theme.scaffoldBackgroundColor,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: currentIsDarkMode
                          ? Colors.grey[800]
                          : Colors.grey[300],
                    ),
                    Obx(() {
                      final resVisible = ctrl.resultsVisible.value;
                      final isDarkBar = currentIsDarkMode;
                      return BottomNavigationBar(
                          backgroundColor: currentIsDarkMode
                              ? const Color(0xFF121212)
                              : theme.scaffoldBackgroundColor,
                          selectedItemColor: isDarkBar ? Colors.white : Colors.black,
                          unselectedItemColor: currentIsDarkMode
                              ? Colors.white70
                              : Colors.grey[600],
                          selectedLabelStyle: TextStyle(
                        color: currentIsDarkMode ? Colors.white : null,
                      ),
                      unselectedLabelStyle: TextStyle(
                        color: currentIsDarkMode ? Colors.white70 : null,
                      ),
                      showUnselectedLabels: true,
                      elevation: 0,
                      currentIndex: ctrl.currentIndex.value,
                      onTap: (i) async {
                        ctrl.currentIndex.value = i;
                        if (i == 0) {
                          // Notify observers to refresh; cheap and instant.
                          homeRefreshTick.value = homeRefreshTick.value + 1;
                          return;
                        }
                        if (i == 1) {
                          // If window not started yet (based on periodic poll), show prompt instantly
                          if (_windowNotStarted.value) {
                            await _showBlurDialog(
                              context,
                              AlertDialog(
                                title: Row(
                                  children: [
                                    const Expanded(child: Text('Voting not started')),
                                    IconButton(
                                      icon: const Icon(Icons.close),
                                      tooltip: 'Close',
                                      onPressed: () => Navigator.of(context).pop(),
                                    ),
                                  ],
                                ),
                                content: const Text('The voting has not started yet. Please check back later.'),
                              ),
                              barrierDismissible: true,
                            );
                            ctrl.currentIndex.value = 0;
                            homeRefreshTick.value = homeRefreshTick.value + 1;
                            return;
                          }
                          // If window already ended (based on periodic poll), show prompt instantly without network delay
                          if (_windowEnded.value) {
                            await _showBlurDialog(
                              context,
                              AlertDialog(
                                title: Row(
                                  children: [
                                    const Expanded(child: Text('Voting has ended')),
                                    IconButton(
                                      icon: const Icon(Icons.close),
                                      tooltip: 'Close',
                                      onPressed: () => Navigator.of(context).pop(),
                                    ),
                                  ],
                                ),
                                content: const Text('The voting window is closed. You can no longer submit a vote.'),
                              ),
                              barrierDismissible: true,
                            );
                            ctrl.currentIndex.value = 0;
                            homeRefreshTick.value = homeRefreshTick.value + 1;
                            return;
                          }
                          // Instant route decision using only local state
                          final sid = UserSession.studentId ?? '';
                          final hasCachedReceipt = _hasLocalReceipt(sid);
                          if (hasCachedReceipt) {
                            // Validate with backend to prevent false positives
                            bool already = false;
                            try { already = await ElecomVotingService.checkAlreadyVotedDirect(sid); } catch (_) {}
                            if (already) {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const ReceiptLandingScreen()),
                              );
                            } else {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const VotingScreen()),
                              );
                            }
                          } else {
                            // Window is considered open from local flags; navigate instantly to voting
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const VotingScreen()),
                            );
                          }
                          return;
                        }

 
                        if (i == 2) {
                          if (_resultsVisible.value) {
                            _openWinnersSheet(context);
                          } else {
                            _openResultsSheet(context);
                          }
                          return;
                        }
                        if (i == 3) {
                          // Navigate instantly to a lightweight landing; it handles showing cached receipt or no-receipt message without loading
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const ReceiptLandingScreen()),
                          );
                          return;
                        }
                        if (i == 4) {
                          _openNotificationsSheet(context);
                          return;
                        }
                        if (i != 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                [
                                  'Home',
                                  'Election',
                                  'Results',
                                  'Receipt',
                                  'Notifications',
                                ][i],
                              ),
                            ),
                          );
                        }
                      },
                      type: BottomNavigationBarType.fixed,
                      items: [
                        BottomNavigationBarItem(
                          icon: Icon(
                            Icons.home_outlined,
                            color: currentIsDarkMode ? Colors.white70 : null,
                          ),
                          activeIcon: Icon(
                            Icons.home,
                            color: currentIsDarkMode ? Colors.white : Colors.black,
                          ),
                          label: 'Home',
                        ),
                        BottomNavigationBarItem(
                          icon: Icon(
                            Icons.how_to_vote_outlined,
                            color: currentIsDarkMode ? Colors.white70 : null,
                          ),
                          activeIcon: Icon(
                            Icons.how_to_vote,
                            color: currentIsDarkMode ? Colors.white : Colors.black,
                          ),
                          label: 'Election',
                        ),
                        BottomNavigationBarItem(
                          icon: Icon(
                            resVisible ? Icons.emoji_events_outlined : Icons.analytics_outlined,
                            color: currentIsDarkMode ? Colors.white70 : null,
                          ),
                          activeIcon: Icon(
                            resVisible ? Icons.emoji_events : Icons.analytics,
                            color: currentIsDarkMode ? Colors.white : Colors.black,
                          ),
                          label: resVisible ? 'Winners' : 'Results',
                        ),
                        BottomNavigationBarItem(
                          icon: Icon(
                            Icons.receipt_long_outlined,
                            color: currentIsDarkMode ? Colors.white70 : null,
                          ),
                          activeIcon: Icon(
                            Icons.receipt_long,
                            color: currentIsDarkMode ? Colors.white : Colors.black,
                          ),
                          label: 'Receipt',
                        ),
                        BottomNavigationBarItem(
                          icon: Obx(() {
                            final count = ctrl.unreadCount.value;
                            final base = Icon(
                              Icons.notifications_outlined,
                              color: currentIsDarkMode ? Colors.white70 : null,
                            );
                            if (count <= 0) return base;
                            final text = count > 9 ? '9+' : count.toString();
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                base,
                                Positioned(
                                  right: -4,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                    decoration: const BoxDecoration(color: Colors.red, borderRadius: BorderRadius.all(Radius.circular(9))),
                                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                                    child: Center(
                                      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                          activeIcon: Obx(() {
                            final count = ctrl.unreadCount.value;
                            final base = Icon(
                              Icons.notifications,
                              color: currentIsDarkMode ? Colors.white : Colors.black,
                            );
                            if (count <= 0) return base;
                            final text = count > 9 ? '9+' : count.toString();
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                base,
                                Positioned(
                                  right: -6,
                                  top: -6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                    decoration: const BoxDecoration(color: Colors.red, borderRadius: BorderRadius.all(Radius.circular(9))),
                                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                    child: Center(
                                      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                          label: 'Notifications',
                        ),
                      ],
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (isMenuOpen) {
      return Stack(
        children: [
          wrappedNavBar,
          Positioned.fill(
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                child: Container(color: Colors.white.withOpacity(0.1)),
              ),
            ),
          ),
        ],
      );
    }

    return wrappedNavBar;
  }

  static Future<void> _refreshResultsVisibility() async {
    try {
      final uri = Uri.parse('$apiBaseUrl/get_vote_window.php');
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      final json = ElecomVotingService.decodeJson(res.body);
      bool visible = false;
      bool ended = false;
      bool notStarted = false;
      if (json is Map && json['success'] == true && json['window'] is Map) {
        final w = (json['window'] as Map).cast<String, dynamic>();
        final startAt = w['start_at']?.toString();
        final endAt = w['end_at']?.toString();
        final resultsAt = w['results_at']?.toString();
        if (resultsAt != null && resultsAt.isNotEmpty) {
          visible = DateTime.now().isAfter(DateTime.parse(resultsAt));
        } else if (endAt != null && endAt.isNotEmpty) {
          visible = DateTime.now().isAfter(DateTime.parse(endAt));
        }
        if (startAt != null && startAt.isNotEmpty) {
          notStarted = DateTime.now().isBefore(DateTime.parse(startAt));
        }
        if (endAt != null && endAt.isNotEmpty) {
          ended = DateTime.now().isAfter(DateTime.parse(endAt));
        }
      }
      if (_resultsVisible.value != visible) {
        _resultsVisible.value = visible;
      }
      if (_windowEnded.value != ended) {
        _windowEnded.value = ended;
      }
      if (_windowNotStarted.value != notStarted) {
        _windowNotStarted.value = notStarted;
      }
    } catch (_) {}
  }

  static Future<void> _openResultsSheet(BuildContext context) async {
    final currentIsDarkMode = themeNotifier.isDarkMode;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final sheetColor = currentIsDarkMode ? const Color(0xFF121212) : theme.scaffoldBackgroundColor;
        return Stack(
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(color: Colors.black.withOpacity(0.15)),
              ),
            ),
            DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.9,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              builder: (_, controller) {
                return Container(
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    color: sheetColor,
                    child: _ResultsChartsSheet(controller: controller),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  static Future<void> _openNotificationsSheet(BuildContext context) async {
    final currentIsDarkMode = themeNotifier.isDarkMode;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final sheetColor = currentIsDarkMode ? const Color(0xFF121212) : theme.scaffoldBackgroundColor;
        Future<Map<String, dynamic>?> loadWindow() async {
          try {
            final uri = Uri.parse('$apiBaseUrl/get_vote_window.php');
            final res = await http.get(uri).timeout(const Duration(seconds: 10));
            final json = ElecomVotingService.decodeJson(res.body);
            if (json is Map && json['success'] == true) {
              final w = json['window'];
              if (w is Map) return w.cast<String, dynamic>();
            }
          } catch (_) {}
          return null;
        }

        Future<List<Map<String, dynamic>>> loadUserNotifications() async {
          final sid = UserSession.studentId ?? '';
          if (sid.isEmpty) return const [];
          try {
            final uri = Uri.parse('$apiBaseUrl/user_notifications_get.php?student_id=${Uri.encodeComponent(sid)}&limit=50');
            final res = await http.get(uri).timeout(const Duration(seconds: 10));
            final json = ElecomVotingService.decodeJson(res.body);
            if (json is Map && json['success'] == true && json['notifications'] is List) {
              return List<Map<String, dynamic>>.from(json['notifications'] as List);
            }
          } catch (_) {}
          return const [];
        }

        Future<(Map<String, dynamic>?, List<Map<String, dynamic>>)> loadBoth() async {
          final w = await loadWindow();
          // If results are visible, ask backend to create/update a single summary notification for this student
          final sid = UserSession.studentId ?? '';
          if (sid.isNotEmpty && w != null) {
            try {
              final startAt = w['start_at']?.toString();
              final endAt = w['end_at']?.toString();
              final resultsAt = w['results_at']?.toString();
              bool resultsVisible;
              if (resultsAt != null && resultsAt.isNotEmpty) {
                resultsVisible = DateTime.now().isAfter(DateTime.parse(resultsAt));
              } else if (endAt != null && endAt.isNotEmpty) {
                resultsVisible = DateTime.now().isAfter(DateTime.parse(endAt));
              } else {
                resultsVisible = false;
              }
              if (resultsVisible) {
                await http
                    .post(Uri.parse('$apiBaseUrl/user_results_summary.php'), body: {'student_id': sid})
                    .timeout(const Duration(seconds: 8));
              }
            } catch (_) {}
          }
          final n = await loadUserNotifications();
          return (w, n);
        }

        String fmt(String? iso) {
          if (iso == null || iso.isEmpty) return '—';
          try { return DateFormat('MMM d, yyyy • h:mm a').format(DateTime.parse(iso)); } catch (_) { return iso; }
        }

        bool isPast(String? iso) {
          try { return iso != null && iso.isNotEmpty && DateTime.now().isAfter(DateTime.parse(iso)); } catch (_) { return false; }
        }

        String rel(String? iso) {
          if (iso == null || iso.isEmpty) return '';
          try {
            final t = DateTime.parse(iso);
            final now = DateTime.now();
            final d = now.difference(t);
            if (d.inSeconds < 60) return '${d.inSeconds}s ago';
            if (d.inMinutes < 60) return '${d.inMinutes}m ago';
            if (d.inHours < 24) return '${d.inHours}h ago';
            if (d.inDays < 7) return '${d.inDays}d ago';
            return DateFormat('MMM d').format(t);
          } catch (_) { return ''; }
        }

        return Stack(
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(color: Colors.black.withOpacity(0.15)),
              ),
            ),
            DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.6,
              maxChildSize: 0.95,
              minChildSize: 0.4,
              builder: (_, controller) {
                return Container(
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    color: sheetColor,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        child: FutureBuilder<(Map<String, dynamic>?, List<Map<String, dynamic>>)>( // Changed here
                          future: loadBoth(),
                          builder: (context, snap) {
                            final w = snap.data?.$1;
                            final userNotifs = snap.data?.$2 ?? const <Map<String, dynamic>>[];
                            final startAt = w?['start_at']?.toString();
                            final endAt = w?['end_at']?.toString();
                            final resultsAt = w?['results_at']?.toString();
                            final has = w != null;
                            final votingOpen = has && startAt != null && endAt != null
                                ? (DateTime.now().isAfter(DateTime.parse(startAt)) && DateTime.now().isBefore(DateTime.parse(endAt)))
                                : false;
                            final resultsVisible = has && resultsAt != null
                                ? DateTime.now().isAfter(DateTime.parse(resultsAt))
                                : (has && endAt != null ? DateTime.now().isAfter(DateTime.parse(endAt)) : false);

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text('Notifications', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                                    const Spacer(),
                                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(ctx).pop()),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (snap.connectionState != ConnectionState.done)
                                  const Expanded(child: Center(child: CircularProgressIndicator()))
                                else
                                  Expanded(
                                    child: ListView(
                                      controller: controller,
                                      children: [
                                        if (userNotifs.isNotEmpty) ...[
                                          ...userNotifs.map((n) {
                                            final t = (n['title'] ?? '').toString();
                                            final b = (n['body'] ?? '').toString();
                                            final ts = (n['created_at'] ?? '').toString();
                                            final idVal = int.tryParse((n['id'] ?? '').toString()) ?? (n['id'] is int ? n['id'] as int : 0);
                                            final readAt = (n['read_at'] ?? '').toString();
                                            final unread = readAt.isEmpty;
                                            final pinned = ((n['pinned'] ?? 0).toString() == '1');
                                            final tl = t.trim().toLowerCase();
                                            final isResults = tl.startsWith('winners announced') || tl.startsWith('election results');
                                            final iconColor = isResults
                                                ? Colors.amber[700]
                                                : (unread ? theme.colorScheme.primary : (theme.brightness == Brightness.dark ? Colors.white70 : Colors.grey[600]));
                                            final titleStyle = theme.textTheme.bodyLarge?.copyWith(fontWeight: unread ? FontWeight.w700 : FontWeight.w500);
                                            final timeText = (rel(ts).isNotEmpty ? rel(ts) : fmt(ts));
                                            String resultsPreview = '';
                                            if (isResults && b.isNotEmpty) {
                                              final lines = b.replaceAll('\r', '').split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
                                              resultsPreview = lines.take(2).join(' • ');
                                              if (lines.length > 2) resultsPreview += ' • …';
                                            }
                                            return Container(
                                              decoration: BoxDecoration(
                                                color: pinned
                                                    ? theme.colorScheme.secondaryContainer
                                                    : (unread ? (theme.colorScheme.primary.withOpacity(0.08)) : Colors.transparent),
                                                borderRadius: const BorderRadius.all(Radius.circular(10)),
                                              ),
                                              margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                                              child: ListTile(
                                                contentPadding: const EdgeInsets.only(left: 12, right: 6),
                                                leading: Icon(isResults ? Icons.emoji_events_outlined : Icons.notifications_active_outlined, color: iconColor),
                                                title: Row(
                                                  crossAxisAlignment: CrossAxisAlignment.center,
                                                  children: [
                                                    Expanded(child: Text(t.isEmpty ? 'Notification' : t, style: titleStyle)),
                                                    if (pinned)
                                                      Padding(
                                                        padding: const EdgeInsets.only(left: 6),
                                                        child: Icon(
                                                          Icons.push_pin,
                                                          size: 16,
                                                          color: theme.colorScheme.onSecondaryContainer,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                subtitle: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    if (!isResults && b.isNotEmpty)
                                                      Text(b, style: theme.textTheme.bodyMedium),
                                                    if (isResults && resultsPreview.isNotEmpty)
                                                      Text(resultsPreview, style: theme.textTheme.bodyMedium),
                                                    Text(
                                                      timeText,
                                                      style: theme.textTheme.bodySmall?.copyWith(
                                                        color: theme.brightness == Brightness.dark ? Colors.white70 : Colors.grey[600],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                onTap: () async {
                                                  if (!isResults) return;
                                                  final canOpen = resultsVisible || StudentBottomNavBar.windowEnded;
                                                  if (!canOpen) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      const SnackBar(content: Text('Results will be available after voting ends.')),
                                                    );
                                                    return;
                                                  }
                                                  if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
                                                  await Future.delayed(const Duration(milliseconds: 100));
                                                  if (context.mounted) {
                                                    _openWinnersSheet(context);
                                                  }
                                                },
                                                trailing: PopupMenuButton<String>(
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                                  icon: Icon(
                                                    Icons.more_horiz_rounded,
                                                    size: 18,
                                                    color: theme.brightness == Brightness.dark ? Colors.white70 : Colors.grey[700],
                                                  ),
                                                  onSelected: (val) async {
                                                    final sid = UserSession.studentId ?? '';
                                                    if (sid.isEmpty || idVal <= 0) return;
                                                    try {
                                                      if (val == 'pin') {
                                                        await http
                                                            .post(Uri.parse('$apiBaseUrl/user_notifications_pin.php'), body: {
                                                              'student_id': sid,
                                                              'id': idVal.toString(),
                                                              'pinned': pinned ? '0' : '1',
                                                            })
                                                            .timeout(const Duration(seconds: 8));
                                                      } else if (val == 'delete') {
                                                        await http
                                                            .post(Uri.parse('$apiBaseUrl/user_notifications_delete.php'), body: {
                                                              'student_id': sid,
                                                              'id': idVal.toString(),
                                                            })
                                                            .timeout(const Duration(seconds: 8));
                                                      }
                                                    } catch (_) {}
                                                    // Refresh badge and list by closing and reopening
                                                    _refreshNotifications();
                                                    if (context.mounted) {
                                                      await Navigator.of(context).maybePop();
                                                    }
                                                    await Future.delayed(const Duration(milliseconds: 150));
                                                    if (context.mounted) {
                                                      _openNotificationsSheet(context);
                                                    }
                                                  },
                                                  itemBuilder: (c) => [
                                                    PopupMenuItem<String>(
                                                      value: 'pin',
                                                      child: Row(
                                                        children: [
                                                          Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined, size: 18),
                                                          const SizedBox(width: 8),
                                                          Text(pinned ? 'Unpin' : 'Pin'),
                                                        ],
                                                      ),
                                                    ),
                                                    const PopupMenuItem<String>(
                                                      value: 'delete',
                                                      child: Row(
                                                        children: [
                                                          Icon(Icons.delete_outline, size: 18),
                                                          SizedBox(width: 8),
                                                          Text('Delete'),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }),
                                          const Divider(),
                                        ],
                                        if (has) ...[
                                          Padding(
                                            padding: const EdgeInsets.only(left: 12, top: 4, bottom: 6),
                                            child: Text('Election Schedule', style: theme.textTheme.labelLarge),
                                          ),
                                          ListTile(
                                            leading: const Icon(Icons.event_available_outlined),
                                            title: const Text('Election Start'),
                                            subtitle: Text(fmt(startAt)),
                                            trailing: votingOpen || isPast(startAt) ? const Icon(Icons.check_circle, color: Colors.green) : null,
                                          ),
                                          ListTile(
                                            leading: const Icon(Icons.event_busy_outlined),
                                            title: const Text('Election End'),
                                            subtitle: Text(fmt(endAt)),
                                            trailing: isPast(endAt) ? const Icon(Icons.check_circle, color: Colors.green) : null,
                                          ),
                                          ListTile(
                                            leading: const Icon(Icons.emoji_events_outlined),
                                            title: const Text('Results Publish'),
                                            subtitle: Text(fmt(resultsAt)),
                                            trailing: resultsVisible ? const Icon(Icons.visibility, color: Colors.deepPurple) : null,
                                          ),
                                        ]
                                        else ...[
                                          const ListTile(
                                            leading: Icon(Icons.info_outline),
                                            title: Text('No announcements yet'),
                                            subtitle: Text('Election schedule will appear here once set.'),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
    // Mark notifications as seen using latest server timestamp
    if (_latestServerTs != null) {
      _lastSeenTs = _latestServerTs;
      _unreadCount.value = 0;
    }
    // Also mark user notifications as read on server
    final sid = UserSession.studentId ?? '';
    if (sid.isNotEmpty) {
      try {
        await http
            .post(Uri.parse('$apiBaseUrl/user_notifications_mark_read.php'), body: {'student_id': sid})
            .timeout(const Duration(seconds: 6));
      } catch (_) {}
    }
  }

  // Presents a dialog with a blurred background overlay.
  static Future<T?> _showBlurDialog<T>(BuildContext context, Widget child, {bool barrierDismissible = true}) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withOpacity(0.15),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (ctx, anim, secondaryAnim) {
        return Stack(
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(color: Colors.transparent),
              ),
            ),
            Center(child: child),
          ],
        );
      },
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        return FadeTransition(opacity: anim, child: child);
      },
    );
  }

  // Opens the most recent receipt. If not cached locally, tries to load it from the server.
  static Future<void> _openReceipt(BuildContext context) async {
    final sid = UserSession.studentId ?? '';
    // If no logged-in student, show message
    if (sid.isEmpty) {
      await _showBlurDialog(
        context,
        const AlertDialog(
          title: Text('No receipt available'),
          content: Text('Please login and complete a vote to generate a receipt.'),
        ),
        barrierDismissible: true,
      );
      return;
    }

    // Require that the user has already voted
    try {
      final already = await ElecomVotingService.checkAlreadyVotedDirect(sid);
      if (!already) {
        await _showBlurDialog(
          context,
          AlertDialog(
            title: const Text('No receipt yet'),
            content: const Text('You have not voted yet. Submit your vote to generate a receipt.'),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  openVoteFlow(context);
                },
                icon: const Icon(Icons.how_to_vote_outlined),
                label: const Text('Vote Now'),
              ),
            ],
          ),
          barrierDismissible: true,
        );
        return;
      }
    } catch (_) {
      // If status cannot be determined, continue but still enforce ownership checks below
    }

    // Validate cached receipt belongs to this student
    var id = (UserSession.lastReceiptStudentId == sid) ? UserSession.lastReceiptId : null;
    var selections = (UserSession.lastReceiptStudentId == sid) ? UserSession.lastReceiptSelections : null;

    if (id == null || id.isEmpty || selections == null || selections.isEmpty) {
      try {
        final r = await ElecomVotingService.getLatestReceipt(sid);
        id = r.$1;
        selections = r.$2;
        if (id != null && id.isNotEmpty && selections.isNotEmpty) {
          UserSession.setLastReceipt(receiptId: id, selections: selections);
        }
      } catch (_) {}
    }

    if (id != null && id.isNotEmpty && selections != null && selections.isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VotingReceiptScreen(
            receiptId: id!,
            selections: selections!,
          ),
        ),
      );
      return;
    }

    await _showBlurDialog(
      context,
      AlertDialog(
        title: const Text('No receipt available'),
        content: const Text('We could not find a receipt for your account. Please complete a vote to generate one.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              openVoteFlow(context);
            },
            icon: const Icon(Icons.how_to_vote_outlined),
            label: const Text('Vote Now'),
          ),
        ],
      ),
      barrierDismissible: true,
    );
  }
}

Future<void> _openWinnersSheet(BuildContext context) async {
    final currentIsDarkMode = themeNotifier.isDarkMode;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final sheetColor = currentIsDarkMode ? const Color(0xFF121212) : theme.scaffoldBackgroundColor;

        Future<Map<String, String>> loadSummary() async {
          final sid = UserSession.studentId ?? '';
          if (sid.isEmpty) return {'title': 'Winners', 'body': 'Login required.'};
          try {
            final res = await http
                .post(Uri.parse('$apiBaseUrl/user_results_summary.php'), body: {'student_id': sid})
                .timeout(const Duration(seconds: 10));
            final json = ElecomVotingService.decodeJson(res.body);
            if (json is Map && json['success'] == true) {
              final title = (json['title'] ?? 'Winners').toString();
              final body = (json['body'] ?? '').toString();
              return {'title': title, 'body': body};
            }
          } catch (_) {}
          return {'title': 'Winners', 'body': ''};
        }

        return Stack(
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(color: Colors.black.withOpacity(0.15)),
              ),
            ),
            DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.9,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              builder: (_, controller) {
                return Container(
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    color: sheetColor,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        child: FutureBuilder<Map<String, String>>(
                          future: loadSummary(),
                          builder: (context, snap) {
                            final loading = snap.connectionState != ConnectionState.done;
                            final title = snap.data?['title'] ?? 'Winners';
                            final body = snap.data?['body'] ?? '';
                            final lines = body
                                .replaceAll('\r', '')
                                .split('\n')
                                .map((s) => s.trim())
                                .where((s) => s.isNotEmpty)
                                .toList();

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.emoji_events_outlined, color: Colors.amber[700]),
                                    const SizedBox(width: 8),
                                    Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                                    const Spacer(),
                                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(ctx).pop()),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (loading) const Expanded(child: Center(child: CircularProgressIndicator()))
                                else Expanded(
                                  child: ListView.builder(
                                    controller: controller,
                                    itemCount: lines.length,
                                    itemBuilder: (_, i) {
                                      final text = lines[i];
                                      return ListTile(
                                        dense: true,
                                        leading: const Icon(Icons.check_circle_outline, color: Colors.green),
                                        title: Text(text, style: theme.textTheme.bodyLarge),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }


// Background utility: fetch unread notifications count based on vote window updates
Future<void> _refreshNotifications() async {
  try {
    // Load recent schedule windows
    final resWin = await http
        .get(Uri.parse('$apiBaseUrl/get_vote_windows.php?limit=10'))
        .timeout(const Duration(seconds: 8));
    final jsonWin = ElecomVotingService.decodeJson(resWin.body);
    final List<Map<String, dynamic>> windows = (jsonWin is Map && jsonWin['success'] == true && jsonWin['windows'] is List)
        ? List<Map<String, dynamic>>.from(jsonWin['windows'])
        : <Map<String, dynamic>>[];
    if (windows.isEmpty) {
      // Fallback single-window
      try {
        final res2 = await http.get(Uri.parse('$apiBaseUrl/get_vote_window.php')).timeout(const Duration(seconds: 6));
        final j2 = ElecomVotingService.decodeJson(res2.body);
        if (j2 is Map && j2['success'] == true && j2['window'] is Map) {
          windows.add(Map<String, dynamic>.from(j2['window'] as Map));
        }
      } catch (_) {}
    }

    // Load user notifications for this student
    final sid = UserSession.studentId ?? '';
    List<Map<String, dynamic>> userNotifs = const [];
    if (sid.isNotEmpty) {
      try {
        final resUser = await http
            .get(Uri.parse('$apiBaseUrl/user_notifications_get.php?student_id=${Uri.encodeComponent(sid)}&limit=50'))
            .timeout(const Duration(seconds: 8));
        final jn = ElecomVotingService.decodeJson(resUser.body);
        if (jn is Map && jn['success'] == true && jn['notifications'] is List) {
          userNotifs = List<Map<String, dynamic>>.from(jn['notifications'] as List);
        }
      } catch (_) {}
    }

    // Compute unread counts
    String? latestTs;
    int scheduleUnread = 0;
    for (final w in windows) {
      final ts = (w['updated_at']?.toString().isNotEmpty == true)
          ? w['updated_at'].toString()
          : (w['created_at']?.toString() ?? '');
      if (ts.isEmpty) continue;
      if (latestTs == null || ts.compareTo(latestTs) > 0) latestTs = ts;
      final lastSeen = StudentBottomNavBar._lastSeenTs;
      if (lastSeen != null && ts.compareTo(lastSeen) > 0) scheduleUnread++;
    }

    // Unread user notifications: read_at is null
    int userUnread = 0;
    for (final n in userNotifs) {
      final readAt = (n['read_at'] ?? '').toString();
      if (readAt.isEmpty) userUnread++;
      final ts = (n['created_at'] ?? '').toString();
      if (ts.isNotEmpty) {
        if (latestTs == null || ts.compareTo(latestTs) > 0) latestTs = ts;
      }
    }

    if (latestTs != null) StudentBottomNavBar._latestServerTs = latestTs;

    // If first time, show total available; otherwise show only new since lastSeen for schedule + unread for user notifs
    if (StudentBottomNavBar._lastSeenTs == null) {
      StudentBottomNavBar._unreadCount.value = windows.length + userUnread;
    } else {
      StudentBottomNavBar._unreadCount.value = scheduleUnread + userUnread;
    }
  } catch (_) {
    // ignore network errors
  }
}

class _ResultsChartsSheet extends StatefulWidget {
  final ScrollController controller;
  const _ResultsChartsSheet({required this.controller});
  @override
  State<_ResultsChartsSheet> createState() => _ResultsChartsSheetState();
}

class _ResultsChartsSheetState extends State<_ResultsChartsSheet> {
  bool _loading = true;
  String? _error;
  List<_ResultItem> _items = const [];
  String? _selectedOrg;
  String? _selectedPos;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _startAutoRefresh();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final studentId = UserSession.studentId ?? '';
      final elections = await ElecomVotingService.getElections(studentId);
      String? electionId = elections.isNotEmpty ? (elections.first['id']?.toString() ?? elections.first['election_id']?.toString()) : null;

      final results = await _fetchResults(electionId: electionId);
      if (!mounted) return;
      setState(() {
        _items = results;
        if (!silent) _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _error = 'Unable to load results at the moment.';
          _loading = false;
        });
      }
      // On silent refresh failure, keep current UI without changing state
    }
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<List<_ResultItem>> _fetchResults({String? electionId}) async {
    Future<List<_ResultItem>> tryUri(Uri uri) async {
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      final decoded = ElecomVotingService.decodeJson(res.body);
      final list = ElecomVotingService.extractList(decoded, keys: ['results', 'data', 'items']);
      final mapped = list.whereType<Map>().map((e) => e.cast<String, dynamic>()).map((m) {
        final name = (m['candidate'] ?? m['name'] ?? m['candidate_name'] ?? m['fullname'] ?? '').toString();
        final votesRaw = m['votes'] ?? m['vote_count'] ?? m['count'] ?? m['total_votes'] ?? 0;
        final votes = votesRaw is num ? votesRaw.toInt() : int.tryParse(votesRaw.toString()) ?? 0;
        final position = (m['position'] ?? m['position_name'] ?? m['pos'] ?? '').toString();
        final organization = (m['organization'] ?? m['org'] ?? m['organization_name'] ?? '').toString();
        final party = (m['party'] ?? m['party_name'] ?? m['organization_party'] ?? '').toString();
        final id = (m['student_id'] ?? m['studentId'] ?? m['candidate_id'] ?? m['candidateId'] ?? m['cid'] ?? m['id'] ?? '').toString();
        final photoUrl = (m['photo'] ?? m['photoUrl'] ?? m['image'] ?? m['img_url'] ?? '').toString();
        return _ResultItem(name: name, votes: votes, position: position, organization: organization, party: party, photoUrl: photoUrl, id: id);
      }).where((r) => r.name.isNotEmpty).toList();

      // Cross-reference full candidates list to strengthen id/photo mapping
      try {
        final allCandidates = await StudentDashboardService.loadCandidates();
        String norm(String s) => s.replaceAll('.', '').replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
        String npos(String s) => s.trim().toLowerCase();
        String norg(String s) => s.trim().toLowerCase();
        final items = mapped.map((r) {
          if (r.id.isNotEmpty && r.photoUrl.isNotEmpty) return r;
          final rn = norm(r.name);
          // Exact name matches first
          final matches = allCandidates.where((c) => norm((c['name'] ?? '').toString()) == rn).toList();
          Map<String, dynamic>? best;
          if (matches.length == 1) {
            best = matches.first;
          } else if (matches.isNotEmpty) {
            // Prefer same position and organization when available
            best = matches.firstWhere(
              (c) => npos((c['position'] ?? '').toString()) == npos(r.position) && norg((c['organization'] ?? '').toString()) == norg(r.organization),
              orElse: () => matches.first,
            );
          }
          if (best != null) {
            final nid = (best['id'] ?? '').toString();
            final nphoto = (best['photoUrl'] ?? '').toString();
            return _ResultItem(
              name: r.name,
              votes: r.votes,
              position: r.position,
              organization: r.organization,
              party: r.party,
              photoUrl: r.photoUrl.isNotEmpty ? r.photoUrl : nphoto,
              id: r.id.isNotEmpty ? r.id : nid,
            );
          }
          return r;
        }).toList();
        return items;
      } catch (_) {
        // If enrichment fails, return mapped as-is
        return mapped;
      }
    }

    try {
      // Try several common endpoints and pick the first non-empty result
      final List<Uri> candidates = [];
      if (electionId != null && electionId.isNotEmpty) {
        candidates.add(Uri.parse('$apiBaseUrl/get_election_results.php?election_id=${Uri.encodeComponent(electionId)}'));
        candidates.add(Uri.parse('$apiBaseUrl/get_results.php?election_id=${Uri.encodeComponent(electionId)}'));
        candidates.add(Uri.parse('$apiBaseUrl/get_vote_counts.php?election_id=${Uri.encodeComponent(electionId)}'));
      }
      candidates.add(Uri.parse('$apiBaseUrl/get_election_results.php'));
      candidates.add(Uri.parse('$apiBaseUrl/get_results.php'));
      candidates.add(Uri.parse('$apiBaseUrl/get_vote_counts.php'));

      for (final uri in candidates) {
        try {
          final mapped = await tryUri(uri);
          if (mapped.isNotEmpty) return mapped;
        } catch (_) {
          // continue to next endpoint
        }
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: ListView(
          controller: widget.controller,
          children: [
            Row(
              children: [
                Text('Election Partial Results', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
                  ),
                ),
              )
            else
              _buildResultsBody(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsBody(ThemeData theme) {
    // Normalize organization keys
    String orgKey(String s) {
      final u = s.toUpperCase();
      if (u.contains('USG')) return 'USG';
      if (u.contains('SITE')) return 'SITE';
      if (u.contains('PAFE')) return 'PAFE';
      if (u.contains('AFPR')) return 'AFPROTECHS';
      return s.isEmpty ? 'OTHER' : s;
    }

    // Orders
    const orgOrder = ['USG', 'SITE', 'PAFE', 'AFPROTECHS'];
    // Normalize positions (e.g., PIO variants)
    String posKey(String s) {
      final u = s.toUpperCase().trim();
      if (u == 'PIO' || u == 'P.I.O' || u.contains('PUBLIC INFORMATION')) {
        return 'Public Information Officer';
      }
      // Representatives FIRST to avoid matching 'PRES' inside 'REPRESENTATIVE'
      if (u.contains('REP') && u.contains('IT')) return 'BSIT Representative';
      if (u.contains('REP') && u.contains('BTLED')) return 'BTLED Representative';
      if (u.contains('REP') && u.contains('BFPT')) return 'BFPT Representative';
      if (u.contains('VICE') && u.contains('PRES')) return 'Vice President';
      if (u.contains('GENERAL') && u.contains('SEC')) return 'General Secretary';
      if (u.contains('ASSOC') && u.contains('SEC')) return 'Associate Secretary';
      // Stricter president check
      if (u.contains('PRESIDENT')) return 'President';
      if (u.contains('TREAS')) return 'Treasurer';
      if (u.contains('AUDIT')) return 'Auditor';
      return s.isEmpty ? '—' : s;
    }

    const commonPositions = [
      'President',
      'Vice President',
      'General Secretary',
      'Associate Secretary',
      'Treasurer',
      'Auditor',
      'Public Information Officer',
    ];
    const usgExtra = ['BSIT Representative', 'BTLED Representative', 'BFPT Representative'];

    // Group items by org->position
    final grouped = <String, Map<String, List<_ResultItem>>>{};
    for (final it in _items) {
      final ok = orgKey(it.organization);
      final pos = posKey(it.position);
      (grouped[ok] ??= <String, List<_ResultItem>>{});
      (grouped[ok]![pos] ??= <_ResultItem>[]).add(it);
    }

    // Build UI sections
    final sections = <Widget>[
      // Votes by Position chart at the top
      _VotesByPositionChart(items: _items),
      const SizedBox(height: 12),
    ];
    for (final o in orgOrder) {
      final map = grouped[o];
      if (map == null || map.isEmpty) continue;

      final posOrder = o == 'USG' ? [...commonPositions, ...usgExtra] : List<String>.from(commonPositions);

      sections.add(
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text(o, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ),
      );

      // Render positions in specified order first
      final rendered = <String>{};
      for (final pos in posOrder) {
        final items = List<_ResultItem>.from(map[pos] ?? const <_ResultItem>[]);
        items.sort((a, b) => b.votes.compareTo(a.votes));
        if (items.isEmpty) continue;
        final total = items.fold<int>(0, (s, e) => s + e.votes);
        sections.add(_ResultsSectionCard(
          title: pos,
          child: Column(
            children: items.map((it) {
              final percent = total == 0 ? 0.0 : (it.votes / total);
              final isWinner = identical(it, items.first);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CandidateCard(item: it, votes: it.votes, percent: percent, highlight: isWinner),
              );
            }).toList(),
          ),
        ));
        rendered.add(pos);
      }

      // Render any remaining positions not in the predefined order
      final remaining = map.keys.where((k) => !rendered.contains(k)).toList()..sort();
      for (final pos in remaining) {
        final items = List<_ResultItem>.from(map[pos] ?? const <_ResultItem>[]);
        items.sort((a, b) => b.votes.compareTo(a.votes));
        if (items.isEmpty) continue;
        final total = items.fold<int>(0, (s, e) => s + e.votes);
        sections.add(_ResultsSectionCard(
          title: pos,
          child: Column(
            children: items.map((it) {
              final percent = total == 0 ? 0.0 : (it.votes / total);
              final isWinner = identical(it, items.first);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CandidateCard(item: it, votes: it.votes, percent: percent, highlight: isWinner),
              );
            }).toList(),
          ),
        ));
      }
    }

    if (sections.isEmpty) {
      return Center(child: Text('No results available yet.', style: theme.textTheme.bodyMedium));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...sections,
      ],
    );
  }
}

class _ResultItem {
  final String name;
  final int votes;
  final String position;
  final String organization;
  final String party;
  final String photoUrl;
  final String id;
  const _ResultItem({
    required this.name,
    required this.votes,
    required this.position,
    required this.organization,
    this.party = '',
    this.photoUrl = '',
    this.id = '',
  });
}

class _ResultsSectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _ResultsSectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blue = const Color(0xFF3B82F6);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: blue.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: blue,
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _CandidateCard extends StatelessWidget {
  final _ResultItem item;
  final int votes;
  final double percent;
  final bool highlight;
  const _CandidateCard({required this.item, required this.votes, required this.percent, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = percent.clamp(0.0, 1.0);
    final hasVotes = pct > 0;
    final blue = const Color(0xFF3B82F6);
    final barColor = hasVotes ? blue : theme.colorScheme.onSurface.withOpacity(0.25);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4)),
        ],
        border: Border.all(color: theme.dividerColor.withOpacity(0.3)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: FutureBuilder<String?>(
                    future: _PhotoResolver.resolve(item.name, item.photoUrl, studentId: item.id),
                    builder: (context, snap) {
                      final url = snap.data;
                      if (url != null && url.isNotEmpty) {
                        return Image.network(
                          url,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(color: Colors.grey.shade200, child: const Icon(Icons.person, size: 24, color: Colors.grey)),
                        );
                      }
                      return Container(color: Colors.grey.shade200, child: const Icon(Icons.person, size: 24, color: Colors.grey));
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    if (item.party.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(item.party, style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Votes label like "3 votes (100.0%)"
          RichText(
            text: TextSpan(
              children: [
                TextSpan(text: '$votes votes', style: theme.textTheme.titleSmall?.copyWith(color: blue, fontWeight: FontWeight.w700)),
                TextSpan(text: '  (${(pct * 100).toStringAsFixed(1)}%)', style: theme.textTheme.bodySmall?.copyWith(color: Colors.black54)),
              ],
            ),
          ),
          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pct),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOut,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                backgroundColor: barColor.withOpacity(0.2),
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ),
          const SizedBox(height: 2),
          if (!hasVotes)
            Text('No votes yet', style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor)),
        ],
      ),
    );
  }

  String _initials(String name) {
    final parts = name.split(' ').where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

class _PhotoResolver {
  static Future<String?> resolve(String name, String photoUrl, {String? studentId}) async {
    // Prefer explicit URL if provided and valid
    final List<String> candidates = [];
    if (photoUrl.isNotEmpty) candidates.add(photoUrl);

    // Build name variants for backend resolver endpoint
    final trimmed = name.trim();
    final noDots = trimmed.replaceAll('.', '');
    final parts = trimmed.split(RegExp(r'\s+'));
    final noInitials = parts.where((p) => p.length > 2).join(' ');

    final base = apiBaseUrl.endsWith('/') ? apiBaseUrl.substring(0, apiBaseUrl.length - 1) : apiBaseUrl;
    String enc(String s) => Uri.encodeComponent(s);
    String encPlus(String s) => enc(s).replaceAll('%20', '+');
    final cb = DateTime.now().millisecondsSinceEpoch.toString();

    // If we have an exact student/candidate ID, prefer it
    final sid = (studentId ?? '').trim();
    if (sid.isNotEmpty) {
      candidates.add('$base/get_candidate_photo.php?student_id=${enc(sid)}&cb=$cb');
    }

    final paths = <String>[
      '$base/get_candidate_photo.php?name=${enc(trimmed)}&cb=$cb',
      '$base/get_candidate_photo.php?name=${encPlus(trimmed)}&cb=$cb',
      '$base/get_candidate_photo.php?name=${enc(noDots)}&cb=$cb',
      '$base/get_candidate_photo.php?name=${encPlus(noDots)}&cb=$cb',
      if (noInitials != trimmed) '$base/get_candidate_photo.php?name=${enc(noInitials)}&cb=$cb',
      if (noInitials != trimmed) '$base/get_candidate_photo.php?name=${encPlus(noInitials)}&cb=$cb',
    ];
    candidates.addAll(paths);

    for (final u in candidates) {
      try {
        final res = await http.head(Uri.parse(u)).timeout(const Duration(seconds: 5));
        if (res.statusCode >= 200 && res.statusCode < 300) return u;
      } catch (_) {
        // try next
      }
    }
    return null;
  }
}

class _VotesByPositionChart extends StatelessWidget {
  final List<_ResultItem> items;
  const _VotesByPositionChart({required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Normalize position keys similar to body ordering
    String posKey(String s) {
      final u = s.toUpperCase().trim();
      if (u == 'PIO' || u == 'P.I.O' || u.contains('PUBLIC INFORMATION')) return 'Public Information Officer';
      // Representatives FIRST to avoid matching 'PRES' inside 'REPRESENTATIVE'
      if (u.contains('REP') && u.contains('IT')) return 'BSIT Representative';
      if (u.contains('REP') && u.contains('BTLED')) return 'BTLED Representative';
      if (u.contains('REP') && u.contains('BFPT')) return 'BFPT Representative';
      if (u.contains('VICE') && u.contains('PRES')) return 'Vice President';
      if (u.contains('GENERAL') && u.contains('SEC')) return 'General Secretary';
      if (u.contains('ASSOC') && u.contains('SEC')) return 'Associate Secretary';
      // Stricter president check
      if (u.contains('PRESIDENT')) return 'President';
      if (u.contains('TREAS')) return 'Treasurer';
      if (u.contains('AUDIT')) return 'Auditor';
      return s.isEmpty ? '—' : s;
    }

    // Aggregate votes per position
    final Map<String, int> byPos = {};
    for (final r in items) {
      final k = posKey(r.position);
      byPos[k] = (byPos[k] ?? 0) + r.votes;
    }
    // Order by our canonical list first, then any remaining
    const ordered = [
      'President',
      'Vice President',
      'General Secretary',
      'Associate Secretary',
      'Treasurer',
      'Auditor',
      'Public Information Officer',
      'BSIT Representative',
      'BTLED Representative',
      'BFPT Representative',
    ];
    final remaining = byPos.keys.where((k) => !ordered.contains(k)).toList()..sort();
    final keys = [
      ...ordered.where(byPos.containsKey),
      ...remaining,
    ];
    if (keys.isEmpty) return const SizedBox.shrink();

    final maxVotes = keys.map((k) => byPos[k] ?? 0).fold<int>(0, (m, v) => v > m ? v : m);
    final blue = const Color(0xFF3B82F6);

    // Chart title + horizontally scrollable area that contains
    // (1) the rounded container with bars only
    // (2) the labels row rendered OUTSIDE the container to keep the bar baseline balanced
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Votes by Position', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bars inside a rounded container
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: SizedBox(
                  height: 170,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: keys.map((k) {
                      final v = byPos[k] ?? 0;
                      final ratio = maxVotes == 0 ? 0.0 : (v / maxVotes);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: SizedBox(
                          width: 64,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.easeOut,
                              width: 20,
                              height: (ratio.clamp(0.0, 1.0)) * 150,
                              decoration: BoxDecoration(
                                color: blue,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // Labels outside the container but aligned with bars
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: keys.map((k) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: SizedBox(
                      width: 64,
                      child: Tooltip(
                        message: k,
                        child: Text(
                          k,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GuideList extends StatelessWidget {
  final String title;
  final List<String> items;
  const _GuideList({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          ...items.map((e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• '),
                    Expanded(child: Text(e, style: theme.textTheme.bodySmall)),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}

class _ResultsCharts extends StatelessWidget {
  final List<_ResultItem> items;
  const _ResultsCharts({required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Aggregate by candidate across positions (or you could filter by position)
    final totals = <String, int>{};
    for (final r in items) {
      totals[r.name] = (totals[r.name] ?? 0) + r.votes;
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final totalVotes = entries.fold<int>(0, (s, e) => s + e.value);

    if (entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('No results available yet.', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _BarChart(entries: const [], totalVotes: 0),
            ),
            const SizedBox(height: 16),
            SizedBox(height: 220, width: 220, child: _PieChart(entries: const [], totalVotes: 0)),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Bar Chart', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          _BarChart(entries: entries, totalVotes: totalVotes),
          const SizedBox(height: 16),
          Text('Pie Chart', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              height: 220,
              width: 220,
              child: _PieChart(entries: entries, totalVotes: totalVotes),
            ),
          ),
          const SizedBox(height: 12),
          ...entries.map((e) {
            final pct = totalVotes == 0 ? 0.0 : (e.value / totalVotes) * 100.0;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('${e.key}: ${e.value} votes (${pct.toStringAsFixed(1)}%)'),
            );
          }),
        ],
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  final List<MapEntry<String, int>> entries;
  final int totalVotes;
  const _BarChart({required this.entries, required this.totalVotes});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxVotes = entries.isEmpty ? 1 : (entries.first.value);
    return Column(
      children: entries.map((e) {
        final pct = maxVotes == 0 ? 0.0 : e.value / maxVotes;
        final percentLabel = totalVotes == 0 ? '0.0%' : '${((e.value / totalVotes) * 100).toStringAsFixed(1)}%';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Container(
                      height: 18,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: pct.clamp(0.0, 1.0),
                      child: Container(
                        height: 18,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 48,
                child: Text(percentLabel, textAlign: TextAlign.right, style: theme.textTheme.labelMedium),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _PieChart extends StatelessWidget {
  final List<MapEntry<String, int>> entries;
  final int totalVotes;
  const _PieChart({required this.entries, required this.totalVotes});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PieChartPainter(entries: entries, totalVotes: totalVotes),
    );
  }
}

class _PieChartPainter extends CustomPainter {
  final List<MapEntry<String, int>> entries;
  final int totalVotes;
  _PieChartPainter({required this.entries, required this.totalVotes});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = math.min(size.width, size.height) / 2;
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = radius;
    double start = -math.pi / 2;
    final palette = [
      const Color(0xFF7C4DFF),
      const Color(0xFF03A9F4),
      const Color(0xFFFFC107),
      const Color(0xFF4CAF50),
      const Color(0xFFFF5722),
      const Color(0xFFE91E63),
      const Color(0xFF009688),
      const Color(0xFF9C27B0),
    ];

    final tv = totalVotes == 0 ? 1 : totalVotes;
    for (var i = 0; i < entries.length; i++) {
      final value = entries[i].value.toDouble();
      final sweep = (value / tv) * 2 * math.pi;
      paint.color = palette[i % palette.length];
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius / 2), start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
  // Public helper to open the election/voting flow from anywhere in the Elecom student UI
  Future<void> openVoteFlow(BuildContext context) async {
    final sid = UserSession.studentId ?? '';
    if (sid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to vote.')),
      );
      return;
    }
    // Enforce voting window
    final allowed = await _ensureVotingWindowOpen(context);
    if (!allowed) return;
    // Prevent navigating if already voted (server-side check)
    final already = await ElecomVotingService.checkAlreadyVotedDirect(sid);
    if (already) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You have already cast your vote.')),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const VotingScreen()),
    );
  }

  // Validates the current voting window against backend schedule
  Future<bool> _ensureVotingWindowOpen(BuildContext context) async {
    try {
      final res = await http
          .get(Uri.parse('$apiBaseUrl/get_vote_window.php'))
          .timeout(const Duration(seconds: 10));
      final json = ElecomVotingService.decodeJson(res.body);
      if (json is Map && json['success'] == true && json['window'] is Map) {
        final w = Map<String, dynamic>.from(json['window'] as Map);
        DateTime? s;
        DateTime? e;
        try {
          final v = (w['start_at'] ?? '').toString();
          if (v.isNotEmpty) s = DateTime.parse(v);
        } catch (_) {}
        try {
          final v = (w['end_at'] ?? '').toString();
          if (v.isNotEmpty) e = DateTime.parse(v);
        } catch (_) {}
        final now = DateTime.now();
        if (s != null && now.isBefore(s)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Voting has not started yet.')),
          );
          return false;
        }
        if (e != null && now.isAfter(e)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Voting has ended.')),
          );
          return false;
        }
      }
    } catch (_) {}
    return true;
  }

  // ===== Helpers for modal flows =====
  Future<void> _openDirectVoting(BuildContext context) async {
    final sid = UserSession.studentId ?? '';
    if (sid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to vote.')),
      );
      return;
    }
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.9,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, controller) {
            return FutureBuilder<List<Map<String, dynamic>>>(
              future: StudentDashboardService.loadCandidates(),
              builder: (context, snap) {
                final body = Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E1E) : theme.scaffoldBackgroundColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    child: snap.connectionState != ConnectionState.done
                        ? const Center(child: CircularProgressIndicator())
                        : _DirectVoteContent(
                            controller: controller,
                            candidates: snap.data ?? const [],
                          ),
                  ),
                );
                return body;
              },
            );
          },
        );
      },
    );
  }

  Future<void> _openElectionList(BuildContext context) async {
    final sid = UserSession.studentId ?? '';
    if (sid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to view elections.')),
      );
      return;
    }
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, controller) {
            return FutureBuilder<List<Map<String, dynamic>>>(
              future: ElecomVotingService.getElections(sid),
              builder: (context, snap) {
                final body = Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E1E) : theme.scaffoldBackgroundColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Elections', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
                        const SizedBox(height: 8),
                        Expanded(
                          child: snap.connectionState != ConnectionState.done
                              ? const Center(child: CircularProgressIndicator())
                              : (snap.data == null || snap.data!.isEmpty)
                                  ? Center(child: Text('No elections available', style: theme.textTheme.bodyMedium?.copyWith(color: isDark ? Colors.white70 : null)))
                                  : ListView.builder(
                                      controller: controller,
                                      itemCount: snap.data!.length,
                                      itemBuilder: (c, i) {
                                        final e = snap.data![i];
                                        final title = (e['title'] ?? e['name'] ?? 'Election').toString();
                                        final desc = (e['description'] ?? e['desc'] ?? '').toString();
                                        final start = (e['start'] ?? e['start_date'] ?? e['from'] ?? '').toString();
                                        final end = (e['end'] ?? e['end_date'] ?? e['to'] ?? '').toString();
                                        final votedRaw = e['already_voted'] ?? e['voted'] ?? 0;
                                        final alreadyVoted = votedRaw is bool ? votedRaw : (votedRaw.toString() == '1');
                                        final eid = (e['id'] ?? e['election_id'] ?? '').toString();
                                        return Container(
                                          margin: const EdgeInsets.only(bottom: 12),
                                          decoration: BoxDecoration(
                                            color: isDark ? theme.cardColor : const Color(0xFFF1EEF8),
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                          padding: const EdgeInsets.all(16),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
                                              if (desc.isNotEmpty) ...[
                                                const SizedBox(height: 6),
                                                Text(desc, style: theme.textTheme.bodySmall?.copyWith(color: isDark ? Colors.white70 : Colors.black87)),
                                              ],
                                              const SizedBox(height: 8),
                                              Text('$start – $end', style: theme.textTheme.labelMedium?.copyWith(color: isDark ? Colors.white70 : Colors.black54)),
                                              const SizedBox(height: 12),
                                              Align(
                                                alignment: Alignment.centerRight,
                                                child: ElevatedButton(
                                                  onPressed: alreadyVoted
                                                      ? null
                                                      : () async {
                                                          final proceed = await _confirmProceed(context);
                                                          if (proceed != true) return;
                                                          final ok = await _openElectionSelection(context, eid);
                                                          if (ok == true && context.mounted) {
                                                            Navigator.of(context).pop();
                                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vote submitted successfully.')));
                                                          }
                                                        },
                                                  child: Text(alreadyVoted ? 'Already Voted' : 'Vote Now'),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                        ),
                      ],
                    ),
                  ),
                );
                return body;
              },
            );
          },
        );
      },
    );
  }

  Future<bool?> _openElectionSelection(BuildContext context, String electionId) async {
    final sid = UserSession.studentId ?? '';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final alreadyVoted = await ElecomVotingService.checkAlreadyVoted(electionId, sid);
    if (alreadyVoted) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Already Voted'),
          content: const Text('You have already voted in this election.'),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
        ),
      );
      return false;
    }
    final data = await ElecomVotingService.getPositionsAndCandidates(electionId);
    final positions = data.$1;
    final candidates = data.$2;
    final Map<String, String> selections = {};
    bool submitting = false;
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.9,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, controller) {
            return StatefulBuilder(
              builder: (ctx, setStateSB) {
                return Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E1E) : theme.scaffoldBackgroundColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Select Candidates', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView(
                            controller: controller,
                            children: positions.map((p) {
                              final opts = candidates.where((c) => c['position_id'] == p['id']).toList();
                              final selected = selections[p['id']];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: isDark ? theme.cardColor : const Color(0xFFF1EEF8),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p['name'] ?? '', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
                                    const SizedBox(height: 8),
                                    ...opts.map((c) {
                                      final id = c['id'] ?? '';
                                      final isSel = id == selected;
                                      return ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: CircleAvatar(
                                          backgroundColor: isDark ? Colors.grey[800] : const Color(0xFFEAEAEA),
                                          foregroundColor: isDark ? Colors.white70 : Colors.grey,
                                          backgroundImage: (c['photoUrl'] as String).isNotEmpty ? NetworkImage(c['photoUrl'] as String) : null,
                                          child: ((c['photoUrl'] as String).isEmpty) ? const Icon(Icons.person) : null,
                                        ),
                                        title: Text(c['name'] ?? ''),
                                        subtitle: (c['party'] as String).isNotEmpty ? Text(c['party'] as String) : null,
                                        trailing: Icon(
                                          isSel ? Icons.radio_button_checked : Icons.radio_button_off,
                                          color: isSel ? (isDark ? Colors.white : Colors.black) : null,
                                        ),
                                        onTap: () => setStateSB(() { selections[p['id']!] = id; }),
                                      );
                                    }),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: VotingActionButton(
                            onPressed: (selections.isEmpty || submitting) ? null : () async {
                              // Show confirm dialog directly without intermediate loading
                              final proceed = await showDialog<bool>(
                                context: context,
                                barrierDismissible: true,
                                builder: (ctx) {
                                  final isDarkLocal = Theme.of(ctx).brightness == Brightness.dark;
                                  return AlertDialog(
                                    title: const Text('Confirm your vote'),
                                    content: SizedBox(
                                      width: double.maxFinite,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Please review your selections:'),
                                          const SizedBox(height: 8),
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(maxHeight: 420),
                                            child: ListView(
                                              shrinkWrap: true,
                                              children: positions.map((p) {
                                                final selId = selections[p['id']];
                                                final cand = candidates.firstWhere(
                                                  (c) => c['id'] == selId,
                                                  orElse: () => {'name': '—', 'photoUrl': ''},
                                                );
                                                return ListTile(
                                                  dense: true,
                                                  contentPadding: EdgeInsets.zero,
                                                  title: Text(p['name'] ?? ''),
                                                  subtitle: Text((cand['name'] ?? '').toString()),
                                                );
                                              }).toList(),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.of(ctx).pop(false),
                                        style: TextButton.styleFrom(
                                          foregroundColor: isDarkLocal ? Colors.white : Colors.black,
                                        ),
                                        child: const Text('Cancel'),
                                      ),
                                      VotingActionButton(
                                        onPressed: () => Navigator.of(ctx).pop(true),
                                        label: 'Submit',
                                        compact: true,
                                        fullWidth: false,
                                      ),
                                    ],
                                  );
                                },
                              );
                              if (proceed != true) return;
                              setStateSB(() { submitting = true; });
                              final sid = UserSession.studentId ?? '';
                              if (sid.isEmpty) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please login to vote.')));
                                }
                                setStateSB(() { submitting = false; });
                                return;
                              }
                              final (ok, msg) = await ElecomVotingService.submitFinalVote(
                                electionId,
                                sid,
                                selections,
                              );
                              if (ok && context.mounted) {
                                // Attempt to get official receipt; if unavailable, build local snapshot
                                String receiptId = '-';
                                Map<String, String> receiptSelections = const {};
                                try {
                                  final r = await ElecomVotingService.getLatestReceipt(sid);
                                  if ((r.$1 != null && r.$1!.isNotEmpty) || r.$2.isNotEmpty) {
                                    receiptId = r.$1 ?? '-';
                                    receiptSelections = r.$2;
                                  }
                                } catch (_) {}
                                if (receiptSelections.isEmpty) {
                                  // Build a simple local snapshot using position names
                                  final snap = <String, String>{};
                                  for (final p in positions) {
                                    final pid = p['id'];
                                    if (pid != null && pid.isNotEmpty) {
                                      final sel = selections[pid];
                                      if (sel != null && sel.isNotEmpty) {
                                        snap[p['name'] ?? pid] = sel;
                                      }
                                    }
                                  }
                                  receiptSelections = snap;
                                }
                                // Show receipt screen directly, replacing the sheet
                                await Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => VotingReceiptScreen(
                                      receiptId: receiptId,
                                      selections: receiptSelections,
                                      showThanksOnBack: true,
                                    ),
                                  ),
                                );
                              } else if (context.mounted) {
                                final text = (msg.isNotEmpty) ? 'Failed to submit vote: $msg' : 'Failed to submit vote.';
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
                                setStateSB(() { submitting = false; });
                              }
                            },
                            icon: const Icon(Icons.fact_check_outlined),
                            label: 'Review & Submit',
                          ),
                        )
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<bool?> _openReviewSheet(
    BuildContext context,
    String electionId,
    List<Map<String, String>> positions,
    List<Map<String, String>> candidates,
    Map<String, String> selections,
  ) async {
    final sid = UserSession.studentId ?? '';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, controller) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : theme.scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Review Your Vote', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView(
                        controller: controller,
                        children: positions.map((p) {
                          final selId = selections[p['id']];
                          final cand = candidates.firstWhere(
                            (c) => c['id'] == selId,
                            orElse: () => {'name': '—', 'photoUrl': ''},
                          );
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: isDark ? theme.cardColor : const Color(0xFFF1EEF8),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: isDark ? Colors.grey[800] : const Color(0xFFEAEAEA),
                                  foregroundColor: isDark ? Colors.white70 : Colors.grey,
                                  backgroundImage: (cand['photoUrl'] as String).isNotEmpty ? NetworkImage(cand['photoUrl'] as String) : null,
                                  child: ((cand['photoUrl'] as String).isEmpty) ? const Icon(Icons.person) : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p['name'] ?? '', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
                                      const SizedBox(height: 4),
                                      Text((cand['name'] ?? '').toString(), style: theme.textTheme.bodyMedium),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).pop(false),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Back to Edit'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () async {
                              final (ok, msg) = await ElecomVotingService.submitFinalVote(
                                electionId,
                                sid,
                                selections,
                              );
                              if (ok && context.mounted) {
                                Navigator.of(context).pop(true);
                              } else if (context.mounted) {
                                final text = (msg.isNotEmpty) ? 'Failed to submit vote: $msg' : 'Failed to submit vote.';
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
                              }
                            },
                            icon: const Icon(Icons.how_to_vote_outlined),
                            label: const Text('Submit Final Vote'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openStatusSheet(BuildContext context) async {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sid = UserSession.studentId ?? '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          builder: (_, controller) {
            return FutureBuilder<List<Map<String, dynamic>>>(
              future: ElecomVotingService.getVotingStatus(sid),
              builder: (context, snap) {
                final body = Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E1E) : theme.scaffoldBackgroundColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Voting Status', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
                        const SizedBox(height: 8),
                        Expanded(
                          child: snap.connectionState != ConnectionState.done
                              ? const Center(child: CircularProgressIndicator())
                              : (snap.data == null || snap.data!.isEmpty)
                                  ? Center(child: Text('No data', style: theme.textTheme.bodyMedium?.copyWith(color: isDark ? Colors.white70 : null)))
                                  : ListView.builder(
                                      controller: controller,
                                      itemCount: snap.data!.length,
                                      itemBuilder: (c, i) {
                                        final m = snap.data![i];
                                        final name = (m['election'] ?? m['name'] ?? m['title'] ?? 'Election').toString();
                                        final votedRaw = m['voted'] ?? m['already_voted'] ?? 0;
                                        final voted = votedRaw is bool ? votedRaw : (votedRaw.toString() == '1' || votedRaw.toString().toLowerCase() == 'true');
                                        return Container(
                                          margin: const EdgeInsets.only(bottom: 12),
                                          decoration: BoxDecoration(
                                            color: isDark ? theme.cardColor : const Color(0xFFF1EEF8),
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                          padding: const EdgeInsets.all(12),
                                          child: Row(
                                            children: [
                                              Icon(
                                                voted ? Icons.check_circle : Icons.cancel,
                                                color: voted ? Colors.green : Colors.red,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Text(
                                                  name,
                                                  style: theme.textTheme.bodyLarge?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                    color: isDark ? Colors.white : null,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: (voted ? Colors.green : Colors.red).withOpacity(0.15),
                                                  borderRadius: BorderRadius.circular(999),
                                                ),
                                                child: Text(
                                                  voted ? 'Voted' : 'Not Yet',
                                                  style: theme.textTheme.labelSmall?.copyWith(
                                                    color: voted ? Colors.green : Colors.red,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                        ),
                      ],
                    ),
                  ),
                );
                return body;
              },
            );
          },
        );
      },
    );
  }

  Future<bool?> _confirmProceed(BuildContext context) async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Confirm Vote'),
          content: const Text('Proceed to vote?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Confirm')),
          ],
        );
      },
    );
  }


class _DirectVoteContent extends StatefulWidget {
  final ScrollController controller;
  final List<Map<String, dynamic>> candidates;
  const _DirectVoteContent({required this.controller, required this.candidates});

  @override
  State<_DirectVoteContent> createState() => _DirectVoteContentState();
}

class _DirectVoteContentState extends State<_DirectVoteContent> {
  final Map<String, String> selections = {};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final positions = widget.candidates
        .map((e) => (e['position'] ?? '').toString())
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Select Candidates', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            controller: widget.controller,
            children: positions.map((pos) {
              final opts = widget.candidates.where((c) => (c['position'] ?? '').toString() == pos).toList();
              final selected = selections[pos];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isDark ? theme.cardColor : const Color(0xFFF1EEF8),
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pos, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : null)),
                    const SizedBox(height: 8),
                    ...opts.map((c) {
                      final id = (c['id'] ?? '').toString();
                      final isSel = id.isNotEmpty && id == selected;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: isDark ? Colors.grey[800] : const Color(0xFFEAEAEA),
                          foregroundColor: isDark ? Colors.white70 : Colors.grey,
                          backgroundImage: ((c['photoUrl'] ?? '') as String).isNotEmpty ? NetworkImage(c['photoUrl'] as String) : null,
                          child: (((c['photoUrl'] ?? '') as String).isEmpty) ? const Icon(Icons.person) : null,
                        ),
                        title: Text((c['name'] ?? '').toString()),
                        subtitle: ((c['party'] ?? '') as String).isNotEmpty ? Text((c['party'] ?? '').toString()) : null,
                        trailing: isSel ? const Icon(Icons.radio_button_checked, color: Color(0xFF6E63F6)) : const Icon(Icons.radio_button_off),
                        onTap: () => setState(() { selections[pos] = id; }),
                      );
                    }),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: selections.isEmpty ? null : () async {
              final sid = UserSession.studentId ?? '';
              if (sid.isEmpty) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please login to vote.')));
                return;
              }
              var (ok, msg, _) = await ElecomVotingService.submitDirectVote(sid, selections);
              if (!ok) {
                final lower = msg.toLowerCase();
                if (lower.contains('already')) {
                  ok = true;
                } else {
                  try {
                    final already = await ElecomVotingService.checkAlreadyVotedDirect(sid);
                    if (already) ok = true;
                  } catch (_) {}
                }
              }
              if (ok && mounted) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vote submitted successfully.')));
                // Pull in the new server-side notification immediately
                _refreshNotifications();
              } else if (mounted) {
                final isAlready = msg.toLowerCase().contains('already');
                if (isAlready) {
                  // Close the current sheet/dialog if it's open, then open the receipt
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                  await Future.delayed(const Duration(milliseconds: 200));
                  if (mounted) await StudentBottomNavBar._openReceipt(context);
                } else {
                  final text = (msg.isNotEmpty) ? 'Failed to submit vote: $msg' : 'Failed to submit vote.';
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
                }
              }
            },
            icon: const Icon(Icons.how_to_vote_outlined),
            label: const Text('Submit Vote'),
          ),
        )
      ],
    );
  }
}
