import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../controllers/notification_controller.dart';
import '../providers/language_provider.dart';
import '../core/routes/route_constants.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../utils/modal_history_helper.dart';

/// Unified modal displaying hospital & clinical notifications across all roles.
class NotificationsDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<Map<String, dynamic>>? initialNotifications;
  final ValueChanged<List<Map<String, dynamic>>>? onNotificationsUpdated;
  final ValueChanged<Map<String, dynamic>>? onNotificationTap;
  final Widget? noticeBanner;

  const NotificationsDialog({
    super.key,
    this.title = 'Notifications & Alerts',
    this.subtitle = 'Hospital updates, clinical alerts & system logs',
    this.initialNotifications,
    this.onNotificationsUpdated,
    this.onNotificationTap,
    this.noticeBanner,
  });

  static Future<void> show(
    BuildContext context, {
    String title = 'Notifications & Alerts',
    String subtitle = 'Hospital updates, clinical alerts & system logs',
    List<Map<String, dynamic>>? initialNotifications,
    ValueChanged<List<Map<String, dynamic>>>? onNotificationsUpdated,
    ValueChanged<Map<String, dynamic>>? onNotificationTap,
    Widget? noticeBanner,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => NotificationsDialog(
        title: title,
        subtitle: subtitle,
        initialNotifications: initialNotifications,
        onNotificationsUpdated: onNotificationsUpdated,
        onNotificationTap: onNotificationTap,
        noticeBanner: noticeBanner,
      ),
    );
  }

  @override
  State<NotificationsDialog> createState() => _NotificationsDialogState();
}

class _NotificationsDialogState extends State<NotificationsDialog> {
  final NotificationController _controller = NotificationController();
  late List<Map<String, dynamic>> _items;
  bool _isLoading = false;
  bool _isMutating = false;

  @override
  void initState() {
    super.initState();
    _items = List<Map<String, dynamic>>.from(widget.initialNotifications ?? []);
    _refresh();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final list = await _controller.fetchNotifications();
      if (!mounted) return;
      setState(() {
        _items = list;
        _isLoading = false;
      });
      widget.onNotificationsUpdated?.call(list);
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _markOneAsRead(dynamic rawId) async {
    final int? id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    if (id == null || _isMutating) return;
    setState(() => _isMutating = true);
    try {
      await _controller.markAsRead(id);
      await _refresh();
    } catch (e) {
      _showError('Failed to update notification: $e');
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _markAllAsRead() async {
    if (_isMutating) return;
    setState(() => _isMutating = true);
    try {
      await _controller.markAllAsRead();
      await _refresh();
    } catch (e) {
      _showError('Failed to mark all as read: $e');
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _clearAll() async {
    if (_isMutating) return;
    setState(() => _isMutating = true);
    try {
      await _controller.clearAllNotifications();
      if (!mounted) return;
      setState(() => _items = []);
      widget.onNotificationsUpdated?.call(const []);
    } catch (e) {
      _showError('Failed to clear notifications: $e');
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppTheme.dangerColor),
    );
  }

  void _close() {
    ModalHistoryHelper.skipNextHistoryBack();
    Navigator.of(context).pop();
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
    } catch (_) {
      return raw;
    }
  }

  String _t(bool isTamil, String en, String ta) => isTamil ? ta : en;

  String _translateNotificationText(String raw, bool isTamil) {
    if (!isTamil || raw.trim().isEmpty) return raw;
    String out = raw;
    const replacements = <List<String>>[
      ['Notifications & Alerts', 'அறிவிப்புகள் மற்றும் எச்சரிக்கைகள்'],
      ['Hospital updates, clinical alerts & system logs', 'மருத்துவமனை அறிவிப்புகள், மருத்துவ எச்சரிக்கைகள் & பதிவுகள்'],
      ['New Home Visit Assigned', 'புதிய வீட்டு வருகை ஒதுக்கப்பட்டது'],
      ['Home Visit Assigned', 'வீட்டு வருகை ஒதுக்கப்பட்டது'],
      ['Home Visit Scheduled', 'வீட்டு வருகை திட்டமிடப்பட்டது'],
      ['Home Visit Completed', 'வீட்டு வருகை முடிந்தது'],
      ['Home Visit Cancelled', 'வீட்டு வருகை ரத்து செய்யப்பட்டது'],
      ['Home Visit Discontinued', 'வீட்டு வருகை நிறுத்தப்பட்டது'],
      ['Home Visit Started', 'வீட்டு வருகை தொடங்கப்பட்டது'],
      ['Home Visit Care', 'வீட்டுப் பராமரிப்பு வருகை'],
      ['Home Visit', 'வீட்டு வருகை'],
      ['Shift Handover', 'ஷிப்ட் ஒப்படைப்பு'],
      ['Vitals Alert', 'உயிர் அறிகுறி எச்சரிக்கை'],
      ['Medication Reminder', 'மருந்து நினைவூட்டல்'],
      ['Invoice Generated', 'கட்டண ரசீது உருவாக்கப்பட்டது'],
      ['Payment Received', 'கட்டணம் பெறப்பட்டது'],
      ['Hospital Notification', 'மருத்துவமனை அறிவிப்பு'],
      ['has been assigned to you', 'உங்களுக்கு ஒதுக்கப்பட்டுள்ளது'],
      ['is scheduled for', 'திட்டமிடப்பட்டுள்ளது:'],
      ['has been completed', 'முடிக்கப்பட்டது'],
      ['has been cancelled', 'ரத்து செய்யப்பட்டது'],
      ['Morning Shift', 'காலை ஷிப்ட்'],
      ['Night Shift', 'இரவு ஷிப்ட்'],
      ['Patient:', 'நோயாளி:'],
      ['Patient ', 'நோயாளி '],
    ];
    for (final pair in replacements) {
      out = out.replaceAll(pair[0], pair[1]);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final bool isTamil = Provider.of<LanguageProvider>(context).isTamil;
    final unread = _items.where((n) => n['is_read'] != true).toList();
    final read = _items.where((n) => n['is_read'] == true).toList();
    final bool isMobile = MediaQuery.of(context).size.width < 600;
    final String displayTitle =
        widget.title == 'Notifications & Alerts'
            ? _t(isTamil, 'Notifications & Alerts', 'அறிவிப்புகள் மற்றும் எச்சரிக்கைகள்')
            : _translateNotificationText(widget.title, isTamil);
    final String displaySubtitle =
        widget.subtitle == 'Hospital updates, clinical alerts & system logs'
            ? _t(
                isTamil,
                'Hospital updates, clinical alerts & system logs',
                'மருத்துவமனை அறிவிப்புகள், மருத்துவ எச்சரிக்கைகள் & பதிவுகள்',
              )
            : _translateNotificationText(widget.subtitle, isTamil);

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 32,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: isMobile ? double.maxFinite : 520,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        padding: EdgeInsets.all(isMobile ? 16 : 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.notifications_active_outlined,
                    color: AppTheme.primaryColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayTitle,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        displaySubtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: _close,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  tooltip: _t(isTamil, 'Close', 'வெளியேறு'),
                ),
              ],
            ),

            if (unread.isNotEmpty || _items.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                children: [
                  if (unread.isNotEmpty)
                    TextButton.icon(
                      onPressed: _isMutating ? null : _markAllAsRead,
                      icon: const Icon(Icons.done_all, size: 15, color: AppTheme.primaryColor),
                      label: Text(
                        _t(isTamil, 'Mark all as read', 'அனைத்தையும் படித்ததாகக் குறி'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  if (_items.isNotEmpty)
                    TextButton.icon(
                      onPressed: _isMutating ? null : _clearAll,
                      icon: const Icon(Icons.delete_sweep_outlined, size: 16, color: AppTheme.logoRed),
                      label: Text(
                        _t(isTamil, 'Clear All', 'அனைத்தையும் அழி'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.logoRed,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ],

            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 10),

            if (widget.noticeBanner != null) ...[
              widget.noticeBanner!,
              const SizedBox(height: 10),
            ],

            // Notification list / Empty / Loading
            Expanded(
              child: _isLoading && _items.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.notifications_off_outlined,
                                size: 54,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _t(isTamil, 'No Notifications Right Now', 'தற்போது அறிவிப்புகள் இல்லை'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _t(
                                  isTamil,
                                  "You're all caught up! New updates, alerts,\nand system notices will appear here.",
                                  'புதிய அறிவிப்புகள், எச்சரிக்கைகள் மற்றும்\nகணினிச் செய்திகள் இங்கே தோன்றும்.',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryColor,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : ListView(
                          children: [
                            if (unread.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6.0),
                                child: Row(
                                  children: [
                                    Text(
                                      _t(isTamil, 'NEW ALERTS', 'புதிய எச்சரிக்கைகள்'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                        color: AppTheme.dangerColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: AppTheme.dangerBg,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '${unread.length}',
                                        style: const TextStyle(
                                          color: AppTheme.dangerColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ...unread.map((n) => _buildNotificationCard(n, isTamil)),
                            ],
                            if (read.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6.0),
                                child: Text(
                                  _t(isTamil, 'EARLIER', 'முந்தையவை'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                ),
                              ),
                              ...read.map((n) => _buildNotificationCard(n, isTamil)),
                            ],
                          ],
                        ),
            ),

            const Divider(height: 1),
            const SizedBox(height: 12),

            // Footer
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _isLoading ? null : _refresh,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(
                    _t(isTamil, 'Refresh', 'புதுப்பி'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                OutlinedButton(
                  onPressed: _close,
                  style: AppTheme.cancelButton,
                  child: Text(_t(isTamil, 'Close', 'வெளியேறு')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(Map<String, dynamic> n, bool isTamil) {
    final bool isUnread = n['is_read'] != true;
    final String rawTitle = n['title']?.toString() ?? 'Hospital Notification';
    final String rawMessage = n['message']?.toString() ?? '';
    final String title = _translateNotificationText(rawTitle, isTamil);
    final String message = _translateNotificationText(rawMessage, isTamil);
    final String formattedDate = _formatDate(n['created_at']?.toString());
    final String rawType = (n['type'] ?? '').toString().toUpperCase();
    final meta = n['metadata'] is Map ? n['metadata'] as Map : const {};
    final String category = (meta['category'] ?? '').toString().isNotEmpty
        ? meta['category'].toString()
        : (rawType.startsWith('LAB_')
            ? 'Laboratory'
            : (rawType.startsWith('APPOINTMENT') ||
                    rawType.startsWith('CONSULTATION') ||
                    rawType == 'DOCTOR_CALLED' ||
                    rawType == 'PRESCRIPTION_GENERATED'
                ? 'Consultation'
                : (rawType == 'WALLET_REWARD' ? 'Rewards' : 'General')));
    final Color catColor = category == 'Laboratory'
        ? Colors.purple.shade700
        : (category == 'Consultation'
            ? Colors.blue.shade700
            : (category == 'Rewards' ? Colors.green.shade700 : Colors.grey.shade700));

    final cardContent = Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isUnread
            ? AppTheme.primaryColor.withValues(alpha: 0.05)
            : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isUnread
              ? AppTheme.primaryColor.withValues(alpha: 0.25)
              : Colors.grey.shade200,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isUnread ? AppTheme.dangerBg : Colors.grey.shade200,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isUnread ? Icons.notifications_active : Icons.notifications_none,
              color: isUnread ? AppTheme.dangerColor : AppTheme.textSecondaryColor,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                ],
                const SizedBox(height: 5),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: catColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        category,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: catColor,
                        ),
                      ),
                    ),
                    Text(
                      formattedDate,
                      style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (isUnread) ...[
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(
                Icons.check_circle_outline,
                size: 18,
                color: AppTheme.primaryColor,
              ),
              tooltip: _t(isTamil, 'Mark as read', 'படித்ததாகக் குறி'),
              onPressed: _isMutating ? null : () => _markOneAsRead(n['id']),
            ),
          ],
        ],
      ),
    );

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        _close();
        if (isUnread && n['id'] != null) {
          final id = n['id'] is int ? n['id'] as int : int.tryParse(n['id'].toString()) ?? 0;
          _controller.markAsRead(id).then((_) async {
            final updated = await _controller.fetchNotifications();
            widget.onNotificationsUpdated?.call(updated);
          });
        }
        if (widget.onNotificationTap != null) {
          widget.onNotificationTap!(n);
          return;
        }
        _navigateByNotification(n);
      },
      child: cardContent,
    );
  }

  void _navigateByNotification(Map<String, dynamic> n) {
    if (!mounted) return;
    final type = (n['type'] ?? '').toString().toUpperCase();
    final title = (n['title'] ?? '').toString().toLowerCase();
    final message = (n['message'] ?? '').toString().toLowerCase();
    final isAppointment =
        type.startsWith('APPOINTMENT') ||
        title.contains('appointment') ||
        title.contains('consultation') ||
        title.contains('alternative slot') ||
        message.contains('appointment') ||
        message.contains('consultation');
    if (!isAppointment) return;

    final role =
        (Provider.of<AuthProvider>(context, listen: false).user?.role ?? '')
            .trim()
            .toLowerCase();
    if (role == 'nurse') {
      context.go(AppRoutes.nurseAppointments);
    } else if (role == 'doctor') {
      context.go(AppRoutes.doctorAppointments);
    } else if (role == 'admin' || role == 'super admin') {
      context.go(AppRoutes.adminAppointments);
    } else if (role == 'patient') {
      context.go(AppRoutes.patientAppointments);
    } else if (role == 'receptionist' || role == 'front desk') {
      context.go(AppRoutes.receptionAppointments);
    }
  }
}

/// Consistent top-bar notification bell with live unread badge opening [NotificationsDialog].
class NotificationBellButton extends StatefulWidget {
  final List<Map<String, dynamic>>? notifications;
  final ValueChanged<List<Map<String, dynamic>>>? onNotificationsUpdated;
  final ValueChanged<Map<String, dynamic>>? onNotificationTap;
  final String subtitle;

  const NotificationBellButton({
    super.key,
    this.notifications,
    this.onNotificationsUpdated,
    this.onNotificationTap,
    this.subtitle = 'Hospital updates, clinical alerts & system logs',
  });

  @override
  State<NotificationBellButton> createState() => _NotificationBellButtonState();
}

class _NotificationBellButtonState extends State<NotificationBellButton> {
  final NotificationController _controller = NotificationController();
  List<Map<String, dynamic>> _localNotifications = [];
  static final Set<String> _shownPopupIds = {};
  final Set<String> _knownIds = {};
  bool _hasInitialLoad = false;
  Timer? _pollTimer;
  OverlayEntry? _activePopupEntry;
  Timer? _popupDismissTimer;

  @override
  void initState() {
    super.initState();
    if (widget.notifications == null) {
      _loadNotifications(isPoll: false);
      _pollTimer = Timer.periodic(
        const Duration(seconds: 8),
        (_) => _loadNotifications(isPoll: true),
      );
    } else {
      for (final n in widget.notifications!) {
        final idStr = (n['id'] ?? '').toString();
        if (idStr.isNotEmpty) _knownIds.add(idStr);
      }
      _hasInitialLoad = true;
    }
  }

  @override
  void didUpdateWidget(covariant NotificationBellButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.notifications != null) {
      final newlyArrived = <Map<String, dynamic>>[];
      for (final n in widget.notifications!) {
        final idStr = (n['id'] ?? '').toString();
        if (idStr.isEmpty) continue;
        if (_hasInitialLoad &&
            !_knownIds.contains(idStr) &&
            !_shownPopupIds.contains(idStr) &&
            n['is_read'] != true) {
          newlyArrived.add(n);
        }
        _knownIds.add(idStr);
      }
      _hasInitialLoad = true;
      if (newlyArrived.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showNotificationPopup(newlyArrived);
        });
      }
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _dismissPopup();
    super.dispose();
  }

  void _dismissPopup() {
    _popupDismissTimer?.cancel();
    _popupDismissTimer = null;
    _activePopupEntry?.remove();
    _activePopupEntry = null;
  }

  String _formatReceivedTime(Map<String, dynamic> n) {
    final raw = (n['created_at'] ?? n['timestamp'] ?? '').toString().trim();
    if (raw.isEmpty) return DateFormat('hh:mm a').format(DateTime.now());
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    return DateFormat('hh:mm a').format(dt.toLocal());
  }

  Future<void> _loadNotifications({bool isPoll = false}) async {
    try {
      final list = await _controller.fetchNotifications();
      if (!mounted) return;

      final List<Map<String, dynamic>> newlyArrived = [];
      for (final n in list) {
        final idStr = (n['id'] ?? '').toString();
        if (idStr.isEmpty) continue;
        if (_hasInitialLoad &&
            isPoll &&
            !_knownIds.contains(idStr) &&
            !_shownPopupIds.contains(idStr) &&
            n['is_read'] != true) {
          newlyArrived.add(n);
        }
        _knownIds.add(idStr);
      }
      _hasInitialLoad = true;

      setState(() => _localNotifications = list);

      if (newlyArrived.isNotEmpty && mounted) {
        _showNotificationPopup(newlyArrived);
      }
    } catch (_) {
      // Keep polling active across temporary network interruptions
    }
  }

  void _showNotificationPopup(List<Map<String, dynamic>> newlyArrived) {
    if (!mounted || newlyArrived.isEmpty) return;
    for (final n in newlyArrived) {
      final idStr = (n['id'] ?? '').toString();
      if (idStr.isNotEmpty) _shownPopupIds.add(idStr);
    }

    final latest = newlyArrived.first;
    final title = (latest['title'] ?? 'New Notification').toString();
    final msg = (latest['message'] ?? latest['body'] ?? '').toString();
    final receivedTime = _formatReceivedTime(latest);
    final extraCount = newlyArrived.length - 1;

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _dismissPopup();

    _activePopupEntry = OverlayEntry(
      builder: (overlayCtx) {
        final isMobile = MediaQuery.sizeOf(overlayCtx).width < 600;
        return Positioned(
          top: isMobile ? 16 : 68,
          right: isMobile ? 12 : 20,
          left: isMobile ? 12 : null,
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isMobile ? double.infinity : 380),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF334155)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.notifications_active,
                          color: Color(0xFF38BDF8),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            extraCount > 0
                                ? 'New Notification (+$extraCount more)'
                                : 'New Notification',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF38BDF8),
                            ),
                          ),
                        ),
                        if (receivedTime.isNotEmpty)
                          Text(
                            receivedTime,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: _dismissPopup,
                          borderRadius: BorderRadius.circular(6),
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(
                              Icons.close,
                              size: 16,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: Colors.white,
                      ),
                    ),
                    if (msg.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        msg,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFFE2E8F0),
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: _dismissPopup,
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF94A3B8),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Dismiss', style: TextStyle(fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            _dismissPopup();
                            if (!mounted) return;
                            final currentList = widget.notifications ?? _localNotifications;
                            NotificationsDialog.show(
                              context,
                              subtitle: widget.subtitle,
                              initialNotifications: currentList,
                              onNotificationTap: widget.onNotificationTap,
                              onNotificationsUpdated: (updated) {
                                if (widget.onNotificationsUpdated != null) {
                                  widget.onNotificationsUpdated!(updated);
                                } else if (mounted) {
                                  setState(() => _localNotifications = updated);
                                }
                              },
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          ),
                          child: const Text('View', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    overlay.insert(_activePopupEntry!);
    _popupDismissTimer = Timer(const Duration(seconds: 7), () {
      if (mounted) {
        _dismissPopup();
      } else {
        _activePopupEntry?.remove();
        _activePopupEntry = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.notifications ?? _localNotifications;
    final unreadCount = list.where((n) => n['is_read'] != true).length;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          icon: Icon(
            unreadCount > 0
                ? Icons.notifications_active_outlined
                : Icons.notifications_none_outlined,
            color: unreadCount > 0
                ? AppTheme.logoRed
                : AppTheme.getTextSecondaryColor(context),
          ),
          tooltip: Provider.of<LanguageProvider>(context).isTamil
              ? 'அறிவிப்புகள்'
              : 'Notifications',
          onPressed: () {
            NotificationsDialog.show(
              context,
              subtitle: widget.subtitle,
              initialNotifications: list,
              onNotificationTap: widget.onNotificationTap,
              onNotificationsUpdated: (updated) {
                if (widget.onNotificationsUpdated != null) {
                  widget.onNotificationsUpdated!(updated);
                } else if (mounted) {
                  setState(() => _localNotifications = updated);
                }
              },
            );
          },
        ),
        if (unreadCount > 0)
          Positioned(
            right: 4,
            top: 4,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.dangerColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                child: Center(
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
