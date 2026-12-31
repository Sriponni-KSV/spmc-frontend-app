import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../config/api_config.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../widgets/custom_dropdown_search.dart';

class ConsultationQueueView extends StatefulWidget {
  final bool isMobile;

  const ConsultationQueueView({super.key, this.isMobile = false});

  @override
  State<ConsultationQueueView> createState() => _ConsultationQueueViewState();
}

class _ConsultationQueueViewState extends State<ConsultationQueueView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Timer? _autoRefreshTimer;

  bool _isLoadingQueue = true;
  bool _isLoadingComms = false;
  bool _isLoadingReports = false;
  bool _isLoadingSettings = false;
  bool _isSavingSettings = false;

  List<Map<String, dynamic>> _entries = [];
  Map<String, dynamic> _kpis = {};
  List<String> _stages = [];
  List<Map<String, dynamic>> _commLogs = [];
  Map<String, dynamic> _reports = {};
  Map<String, dynamic> _settings = {};
  List<Map<String, dynamic>> _templates = [];
  Map<String, dynamic> _gatewayStatus = {};
  bool _isSendingTestSms = false;
  Map<String, dynamic>? _testSmsResult;
  String _testSmsLang = 'English';
  String _testChannel = 'SMS';
  final TextEditingController _testSmsPhoneCtrl = TextEditingController();
  final TextEditingController _testSmsMsgCtrl = TextEditingController();

  String _stageFilter = 'All';
  String _searchQuery = '';
  String _commChannelFilter = 'All';
  String _commStatusFilter = 'All';
  String _reportRange = 'daily';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final role = (Provider.of<AuthProvider>(context, listen: false).user?.role ?? '').trim();
    final isAdmin = role == 'Admin' || role == 'Super Admin';
    _tabController = TabController(length: isAdmin ? 3 : 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        if (_tabController.index == 1) _fetchCommLogs();
        if (isAdmin && _tabController.index == 2) _fetchSettings();
      }
    });
    _fetchQueue();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _fetchQueue(silent: true),
    );
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _tabController.dispose();
    _searchCtrl.dispose();
    _testSmsPhoneCtrl.dispose();
    _testSmsMsgCtrl.dispose();
    super.dispose();
  }

  String get _baseUrl => ApiEndpoints.baseUrl;

  Future<void> _fetchQueue({bool silent = false}) async {
    if (!silent && mounted) setState(() => _isLoadingQueue = true);
    try {
      final params = <String>[
        if (_stageFilter != 'All') 'stage=${Uri.encodeComponent(_stageFilter)}',
        if (_searchQuery.isNotEmpty)
          'search=${Uri.encodeComponent(_searchQuery)}',
      ];
      final qs = params.isNotEmpty ? '?${params.join('&')}' : '';
      final res = await ApiService.get(
        '$_baseUrl/consultation-queue/dashboard$qs',
      );
      final body = ApiService.decodeJsonResponse(res);
      if (mounted && res.statusCode == 200 && body['success'] == true) {
        setState(() {
          _entries = List<Map<String, dynamic>>.from(body['data'] ?? []);
          _kpis = Map<String, dynamic>.from(body['kpis'] ?? {});
          _stages = List<String>.from(body['stages'] ?? []);
          _isLoadingQueue = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingQueue = false);
    }
  }

  Future<void> _fetchCommLogs() async {
    setState(() => _isLoadingComms = true);
    try {
      final res = await ApiService.get(
        '$_baseUrl/consultation-queue/communications?channel=${Uri.encodeComponent(_commChannelFilter)}&status=${Uri.encodeComponent(_commStatusFilter)}',
      );
      final body = ApiService.decodeJsonResponse(res);
      if (mounted && res.statusCode == 200 && body['success'] == true) {
        setState(() {
          _commLogs = List<Map<String, dynamic>>.from(body['data'] ?? []);
          _isLoadingComms = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingComms = false);
    }
  }

  Future<void> _fetchReports() async {
    setState(() => _isLoadingReports = true);
    try {
      final res = await ApiService.get(
        '$_baseUrl/consultation-queue/reports?range=$_reportRange',
      );
      final body = ApiService.decodeJsonResponse(res);
      if (mounted && res.statusCode == 200 && body['success'] == true) {
        setState(() {
          _reports = Map<String, dynamic>.from(body);
          _isLoadingReports = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingReports = false);
    }
  }

  Future<void> _fetchSettings() async {
    setState(() => _isLoadingSettings = true);
    try {
      final res = await ApiService.get('$_baseUrl/consultation-queue/settings');
      final body = ApiService.decodeJsonResponse(res);
      Map<String, dynamic> gw = {};
      try {
        final gwRes = await ApiService.get(
          '$_baseUrl/notifications/sms/gateway-status',
        );
        final gwBody = ApiService.decodeJsonResponse(gwRes);
        if (gwRes.statusCode == 200 && gwBody['data'] is Map) {
          gw = Map<String, dynamic>.from(gwBody['data']);
        }
      } catch (_) {}
      if (mounted && res.statusCode == 200 && body['success'] == true) {
        setState(() {
          _settings = Map<String, dynamic>.from(body['settings'] ?? {});
          _templates = List<Map<String, dynamic>>.from(body['templates'] ?? []);
          _gatewayStatus = gw;
          _isLoadingSettings = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingSettings = false);
    }
  }

  Future<void> _sendTestSms() async {
    final phone = _testSmsPhoneCtrl.text.trim();
    if (phone.isEmpty) {
      setState(() {
        _testSmsResult = {
          'success': false,
          'status': 'Failed',
          'message': 'Please enter a 10-digit Indian mobile number.',
        };
      });
      return;
    }
    setState(() {
      _isSendingTestSms = true;
      _testSmsResult = null;
    });
    try {
      final endpoint = _testChannel == 'Voice'
          ? '$_baseUrl/notifications/voice/test'
          : '$_baseUrl/notifications/sms/test';
      final res = await ApiService.post(endpoint, {
        'phone': phone,
        'language': _testSmsLang,
        if (_testSmsMsgCtrl.text.trim().isNotEmpty)
          'message': _testSmsMsgCtrl.text.trim(),
      });
      final body = ApiService.decodeJsonResponse(res);
      if (!mounted) return;
      setState(() {
        _isSendingTestSms = false;
        _testSmsResult = {
          'success': body['success'] == true,
          'status':
              body['status'] ?? (res.statusCode == 200 ? 'Accepted' : 'Failed'),
          'request_status':
              body['request_status'] ?? body['status'] ?? 'Unknown',
          'delivery_status': body['delivery_status'] ?? 'Pending',
          'provider_request_id': body['provider_request_id'],
          'log_id': body['data'] is Map ? body['data']['id'] : null,
          'message':
              body['provider_response'] ??
              body['message'] ??
              'HTTP ${res.statusCode}',
        };
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSendingTestSms = false;
        _testSmsResult = {
          'success': false,
          'status': 'Failed',
          'request_status': 'Failed',
          'delivery_status': 'Failed',
          'message': 'Error: $e',
        };
      });
    }
  }

  Future<void> _checkDeliveryStatus(
    int logId, {
    bool updateTestCard = false,
  }) async {
    try {
      final res = await ApiService.get(
        '$_baseUrl/notifications/sms/check-status/$logId',
      );
      final body = ApiService.decodeJsonResponse(res);
      if (!mounted) return;
      if (res.statusCode == 200 && body['success'] == true) {
        final dStatus = (body['delivery_status'] ?? 'Pending').toString();
        final reason = (body['failure_reason'] ?? '').toString();
        if (updateTestCard && _testSmsResult != null) {
          setState(() {
            _testSmsResult = {
              ..._testSmsResult!,
              'delivery_status': dStatus,
              'message': reason.isNotEmpty
                  ? '${body['provider_response'] ?? ''} | $reason'
                  : (body['provider_response'] ?? _testSmsResult!['message']),
            };
          });
        } else {
          _fetchCommLogs();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Delivery Status: $dStatus${reason.isNotEmpty ? ' — $reason' : ''}',
            ),
            backgroundColor: dStatus == 'Delivered'
                ? Colors.green
                : (dStatus == 'Failed' ? Colors.red : Colors.blue),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Status check failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _markNotificationRead(int logId) async {
    try {
      final res = await ApiService.put(
        '$_baseUrl/consultation-queue/communications/$logId/read',
        {},
      );
      if (mounted && res.statusCode == 200) {
        _fetchCommLogs();
      }
    } catch (_) {}
  }

  Future<void> _updateStage(
    int entryId,
    String nextStage, {
    String? notes,
    bool doctorReadyForNext = false,
  }) async {
    try {
      final res =
          await ApiService.put('$_baseUrl/consultation-queue/$entryId/stage', {
            'stage': nextStage,
            if (notes != null) 'notes': notes,
            if (doctorReadyForNext) 'doctor_ready_for_next': true,
          });
      final body = ApiService.decodeJsonResponse(res);
      if (!mounted) return;
      if (res.statusCode == 200 && body['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Updated stage to $nextStage'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchQueue();
      } else {
        throw Exception(body['message'] ?? 'Failed to update stage');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _sendNotification(
    Map<String, dynamic> entry,
    String channel, {
    String? eventType,
  }) async {
    final stage = (entry['current_stage'] ?? '').toString();
    final autoEvent =
        eventType ??
        (stage == 'Waiting Outside Hospital' || stage == 'Return Reminder Sent'
            ? 'RETURN_REMINDER'
            : stage == 'Ready for Doctor'
            ? 'DOCTOR_READY'
            : 'CONSULTATION_DELAY');
    try {
      final res = await ApiService.post(
        '$_baseUrl/consultation-queue/${entry['id']}/notify',
        {'channel': channel, 'event_type': autoEvent},
      );
      final body = ApiService.decodeJsonResponse(res);
      if (!mounted) return;
      if (res.statusCode == 200 && body['success'] == true) {
        final st = body['data']?['status'] ?? 'Sent';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$channel notification: $st (${entry['preferred_language'] ?? 'English'})',
            ),
            backgroundColor: st == 'Failed' ? Colors.orange : Colors.green,
          ),
        );
        _fetchQueue(silent: true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error sending $channel: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _retryComm(int logId) async {
    try {
      final res = await ApiService.post(
        '$_baseUrl/consultation-queue/communications/$logId/retry',
        {},
      );
      final body = ApiService.decodeJsonResponse(res);
      if (!mounted) return;
      if (res.statusCode == 200 && body['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notification retried'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchCommLogs();
      } else {
        throw Exception(body['message'] ?? 'Retry failed');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showCheckInDialog() async {
    List<Map<String, dynamic>> patients = [];
    List<Map<String, dynamic>> doctors = [];
    try {
      final pRes = await ApiService.get('$_baseUrl/patients');
      final pBody = ApiService.decodeJsonResponse(pRes);
      if (pBody['data'] is List) {
        patients = List<Map<String, dynamic>>.from(pBody['data']);
      }
      final dRes = await ApiService.get('$_baseUrl/doctor');
      final dBody = ApiService.decodeJsonResponse(dRes);
      if (dBody['data'] is List) {
        doctors = List<Map<String, dynamic>>.from(dBody['data']);
      }
    } catch (_) {}

    if (!mounted) return;
    String? selectedPatientLabel;
    String? selectedDoctorName;
    String prefLang = 'Tamil';
    String voiceLang = 'Tamil';
    bool isEmergency = false;
    final tokenCtrl = TextEditingController();

    final patientLabels = patients
        .map((p) => '${p['name']} (${p['patient_id'] ?? p['id']})')
        .toList();
    final doctorNames = doctors
        .map((d) => (d['fullname'] ?? d['name'] ?? '').toString())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: const Text('Patient Check-In & Queue Registration'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomDropdownSearch(
                    label: 'Patient',
                    hint: 'Select patient',
                    fillColor: Colors.white,
                    popupBgColor: Colors.white,
                    dropdownItems: patientLabels,
                    value: selectedPatientLabel,
                    requiredMark: true,
                    onChanged: (v) => setDlg(() => selectedPatientLabel = v),
                  ),
                  const SizedBox(height: 12),
                  CustomDropdownSearch(
                    label: 'Consulting Doctor',
                    hint: 'Select doctor',
                    fillColor: Colors.white,
                    popupBgColor: Colors.white,
                    dropdownItems: doctorNames,
                    value: selectedDoctorName,
                    requiredMark: true,
                    onChanged: (v) => setDlg(() => selectedDoctorName = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tokenCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Token Number (Optional)',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  CustomDropdownSearch(
                    label: 'Preferred SMS Language',
                    hint: 'Select language',
                    fillColor: Colors.white,
                    popupBgColor: Colors.white,
                    dropdownItems: const ['Tamil', 'English', 'Both'],
                    value: prefLang,
                    onChanged: (v) {
                      if (v != null) setDlg(() => prefLang = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  CustomDropdownSearch(
                    label: 'Voice Call Language',
                    hint: 'Select voice language',
                    fillColor: Colors.white,
                    popupBgColor: Colors.white,
                    dropdownItems: const ['Tamil', 'English', 'Bilingual'],
                    value: voiceLang,
                    onChanged: (v) {
                      if (v != null) setDlg(() => voiceLang = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isEmergency,
                    title: const Text('Emergency Priority'),
                    onChanged: (v) => setDlg(() => isEmergency = v ?? false),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (selectedPatientLabel == null || selectedDoctorName == null)
                  return;
                final idx = patientLabels.indexOf(selectedPatientLabel!);
                if (idx < 0) return;
                final pt = patients[idx];
                final res = await ApiService.post(
                  '$_baseUrl/consultation-queue/check-in',
                  {
                    'patient_id': pt['id'],
                    'doctor_name': selectedDoctorName,
                    'token_number': tokenCtrl.text.trim().isEmpty
                        ? null
                        : tokenCtrl.text.trim(),
                    'preferred_language': prefLang,
                    'voice_call_language': voiceLang,
                    'is_emergency': isEmergency,
                  },
                );
                final body = ApiService.decodeJsonResponse(res);
                if (!ctx.mounted) return;
                if (res.statusCode == 201 || res.statusCode == 200) {
                  Navigator.pop(ctx);
                  _fetchQueue();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(body['message'] ?? 'Check-in failed'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Check In & Queue'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAdjustWaitDialog(Map<String, dynamic> entry) {
    final minsCtrl = TextEditingController(
      text: (entry['estimated_wait_minutes'] ?? 15).toString(),
    );
    final reasonCtrl = TextEditingController(
      text: (entry['manual_override_reason'] ?? '').toString(),
    );
    String? inlineError;
    bool isSaving = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: Text('Adjust Wait Time — ${entry['patient_name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: minsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Estimated Wait (Minutes)',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Audit Reason (Required)',
                  hintText: 'e.g., Doctor in emergency / Patient request',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              if (inlineError != null) ...[
                const SizedBox(height: 8),
                Text(
                  inlineError!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final mins = int.tryParse(minsCtrl.text.trim());
                      final reason = reasonCtrl.text.trim();
                      if (mins == null || mins < 0) {
                        setDialogState(
                          () => inlineError =
                              'Enter a valid non-negative number of minutes.',
                        );
                        return;
                      }
                      if (reason.isEmpty) {
                        setDialogState(
                          () => inlineError = 'Audit reason is required.',
                        );
                        return;
                      }
                      setDialogState(() {
                        inlineError = null;
                        isSaving = true;
                      });
                      try {
                        final res = await ApiService.put(
                          '$_baseUrl/consultation-queue/${entry['id']}/adjust-wait',
                          {'wait_minutes': mins, 'reason': reason},
                        );
                        final body = ApiService.decodeJsonResponse(res);
                        if (!ctx.mounted) return;
                        if (res.statusCode == 200 && body['success'] == true) {
                          Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Wait time overridden to $mins min',
                                ),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                          _fetchQueue();
                        } else {
                          setDialogState(() {
                            isSaving = false;
                            inlineError =
                                (body['message'] ??
                                        'Failed to save override (${res.statusCode})')
                                    .toString();
                          });
                        }
                      } catch (e) {
                        if (!ctx.mounted) return;
                        setDialogState(() {
                          isSaving = false;
                          inlineError = 'Error saving override: $e';
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save Override'),
            ),
          ],
        ),
      ),
    );
  }

  void _showTimelineDialog(Map<String, dynamic> entry) async {
    List<Map<String, dynamic>> logs = [];
    try {
      final res = await ApiService.get(
        '$_baseUrl/consultation-queue/${entry['id']}/timeline',
      );
      final body = ApiService.decodeJsonResponse(res);
      if (body['data'] is List)
        logs = List<Map<String, dynamic>>.from(body['data']);
    } catch (_) {}
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text('Stage Timeline — ${entry['patient_name']}'),
        content: SizedBox(
          width: 480,
          child: logs.isEmpty
              ? const Text('No stage logs recorded yet.')
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: logs.map((l) {
                      final started = l['started_at'] != null
                          ? DateFormat(
                              'hh:mm a',
                            ).format(DateTime.parse(l['started_at']).toLocal())
                          : '--';
                      final ended = l['ended_at'] != null
                          ? DateFormat(
                              'hh:mm a',
                            ).format(DateTime.parse(l['ended_at']).toLocal())
                          : 'Active';
                      final secs = l['duration_seconds'] ?? 0;
                      final mins = (secs / 60).toStringAsFixed(1);
                      return ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.timeline,
                          color: AppTheme.primaryColor,
                        ),
                        title: Text(
                          l['stage_name'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '$started → $ended ($mins min) • ${l['changed_by_name'] ?? 'System'}',
                        ),
                      );
                    }).toList(),
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Color _stageColor(String stage) {
    if (stage == 'Consultation Completed' ||
        stage == 'Billing / Pharmacy / Laboratory') {
      return const Color(0xFF16A34A);
    }
    if (stage == 'Doctor Consultation in Progress')
      return const Color(0xFF7C3AED);
    if (stage == 'Ready for Doctor' || stage == 'Patient Returned to Hospital')
      return const Color(0xFF0284C7);
    if (stage == 'Waiting Outside Hospital' || stage == 'Return Reminder Sent')
      return const Color(0xFFD97706);
    return AppTheme.primaryColor;
  }

  @override
  Widget build(BuildContext context) {
    final role = (Provider.of<AuthProvider>(context).user?.role ?? '').trim();
    final isAdmin = role == 'Admin' || role == 'Super Admin';
    final isMobile = widget.isMobile || MediaQuery.of(context).size.width < 900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 14 : 24,
            18,
            isMobile ? 14 : 24,
            8,
          ),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Smart Consultation Queue',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Real-time waiting-time tracking, outside-hospital reminders & Tamil/English SMS/Voice alerts',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (role != 'Doctor' && !isAdmin)
                ElevatedButton.icon(
                  onPressed: _showCheckInDialog,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                  label: const Text('Check In'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
            ],
          ),
        ),
        TabBar(
          controller: _tabController,
          isScrollable: isMobile,
          labelColor: AppTheme.primaryColor,
          indicatorColor: AppTheme.primaryColor,
          tabs: [
            const Tab(text: 'Live Queue'),
            const Tab(text: 'SMS & Voice Logs'),
            if (isAdmin) const Tab(text: 'Settings & Templates'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildLiveQueueTab(isMobile, role),
              _buildCommLogsTab(),
              if (isAdmin) _buildSettingsTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveQueueTab(bool isMobile, String role) {
    final kpiItems = [
      (
        'Checked In',
        '${_kpis['total_checked_in'] ?? 0}',
        AppTheme.primaryColor,
      ),
      (
        'Nurse Assess',
        '${_kpis['nurse_assessment_in_progress'] ?? 0}',
        const Color(0xFF0D9488),
      ),
      (
        'Wait Doctor',
        '${_kpis['waiting_for_doctor'] ?? 0}',
        const Color(0xFF4F46E5),
      ),
      (
        'Consulting',
        '${_kpis['consulting_now'] ?? 0}',
        const Color(0xFF7C3AED),
      ),
      ('Completed', '${_kpis['completed'] ?? 0}', const Color(0xFF16A34A)),
    ];

    return RefreshIndicator(
      onRefresh: () => _fetchQueue(),
      child: ListView(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: kpiItems
                .map(
                  (k) => Container(
                    width: isMobile ? 150 : 165,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          k.$2,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: k.$3,
                          ),
                        ),
                        Text(
                          k.$1,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) {
                    _searchQuery = v.trim();
                    _fetchQueue(silent: true);
                  },
                  decoration: InputDecoration(
                    hintText: 'Search patient, ID, doctor, token...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                onPressed: () => _fetchQueue(),
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: const [
                ('All', 'All'),
                ('Appointment Booked', 'Appointment Booked'),
                ('Waiting Doctor', 'Waiting for Doctor'),
                ('In Consulting', 'Doctor Consultation in Progress'),
                ('Completed', 'Consultation Completed'),
              ].map((item) {
                final label = item.$1;
                final value = item.$2;
                final sel = _stageFilter == value;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(label, style: const TextStyle(fontSize: 11.5)),
                    selected: sel,
                    onSelected: (_) {
                      setState(() => _stageFilter = value);
                      _fetchQueue();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          if (_isLoadingQueue && _entries.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_entries.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Text(
                  'No patients in consultation queue for the selected filter.',
                ),
              ),
            )
          else
            ..._entries.map((e) => _buildQueueCard(e, role)),
        ],
      ),
    );
  }

  Widget _buildQueueCard(Map<String, dynamic> e, String role) {
    final stage = (e['current_stage'] ?? 'Waiting for Nurse').toString();
    final col = _stageColor(stage);
    final isDelayed = e['is_delayed'] == true;
    final arrivalStr = e['arrival_at'] != null
        ? DateFormat(
            'hh:mm a',
          ).format(DateTime.parse(e['arrival_at']).toLocal())
        : '--';
    final waitMins = e['estimated_wait_minutes'] ?? 0;
    final minsInStage = e['minutes_in_stage'] ?? 0;

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isDelayed ? Colors.red.shade300 : AppTheme.borderColor,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${e['patient_name'] ?? 'Patient'} (${e['patient_display_id'] ?? '--'})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Dr. ${e['doctor_name'] ?? '--'} • Token: ${e['token_number'] ?? '--'} • Arrived: $arrivalStr',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isDelayed)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Delayed +${e['delay_minutes'] ?? 0}m',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: col.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    stage,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: col,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                if (e['queue_position'] != null)
                  _metaChip('Queue #${e['queue_position']}'),
                _metaChip('Est. Wait: ~$waitMins mins'),
                _metaChip(
                  'In Stage: ${minsInStage}m • Total Wait: ${e['total_waiting_mins'] ?? minsInStage}m',
                ),
                if (e['consultation_started_at'] != null)
                  _metaChip(
                    'Started: ${DateFormat('hh:mm a').format(DateTime.tryParse(e['consultation_started_at'].toString())?.toLocal() ?? DateTime.now())}',
                  ),
                if (e['completed_at'] != null)
                  _metaChip(
                    'Completed: ${DateFormat('hh:mm a').format(DateTime.tryParse(e['completed_at'].toString())?.toLocal() ?? DateTime.now())}',
                  ),
                _metaChip('Lang: ${e['preferred_language'] ?? 'English'}'),
                _metaChip('SMS: ${e['last_sms_status'] ?? 'None'}'),
                _metaChip('Voice: ${e['last_voice_status'] ?? 'None'}'),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                TextButton.icon(
                  onPressed: () => _showTimelineDialog(e),
                  icon: const Icon(Icons.history, size: 15),
                  label: const Text(
                    'Timeline',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _actionBtn(String label, VoidCallback onPressed) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildCommLogsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 180,
                child: CustomDropdownSearch(
                  label: 'Channel',
                  height: 44,
                  fillColor: Colors.white,
                  popupBgColor: Colors.white,
                  dropdownMap: const {
                    'All': 'All Channels',
                    'SMS': 'SMS',
                    'Voice': 'Voice Call',
                  },
                  value: _commChannelFilter,
                  onChanged: (v) {
                    if (v != null && v.isNotEmpty) {
                      setState(() => _commChannelFilter = v);
                      _fetchCommLogs();
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 240,
                child: CustomDropdownSearch(
                  label: 'Status',
                  height: 44,
                  fillColor: Colors.white,
                  popupBgColor: Colors.white,
                  dropdownMap: const {
                    'All': 'All Statuses',
                    'Accepted': 'SMS Submitted',
                    'Delivered': 'Delivered',
                    'Pending': 'Pending',
                    'Failed': 'Failed',
                    'Unknown': 'Status Awaiting Confirmation',
                    'Skipped': 'Skipped',
                  },
                  value: _commStatusFilter,
                  onChanged: (v) {
                    if (v != null && v.isNotEmpty) {
                      setState(() => _commStatusFilter = v);
                      _fetchCommLogs();
                    }
                  },
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: _fetchCommLogs,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.blue.shade200),
          ),
          child: const Text(
            'Exotel SMS Notifications — Tracked with Exotel Message SID and delivery callbacks.',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E3A8A),
            ),
          ),
        ),
        Expanded(
          child: _isLoadingComms
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: _commLogs.length,
                  itemBuilder: (ctx, i) {
                    final log = _commLogs[i];
                    final statusRaw = (log['status'] ?? '')
                        .toString()
                        .trim()
                        .toLowerCase();
                    final reqRaw = (log['request_status'] ?? '')
                        .toString()
                        .trim()
                        .toLowerCase();
                    final delRaw = (log['delivery_status'] ?? '')
                        .toString()
                        .trim()
                        .toLowerCase();
                    final msgId = (log['provider_message_id'] ?? '').toString();
                    final failReason = (log['failure_reason'] ?? '').toString();
                    final eventType = (log['event_type'] ?? '--').toString();
                    String sentAt = '--';
                    if (log['created_at'] != null) {
                      final dt = DateTime.tryParse(
                        log['created_at'].toString(),
                      )?.toLocal();
                      if (dt != null)
                        sentAt = DateFormat('dd MMM yyyy, hh:mm a').format(dt);
                    }

                    final bool isDelivered =
                        delRaw == 'delivered' || statusRaw == 'delivered';
                    final bool isFailed =
                        delRaw == 'failed' ||
                        statusRaw == 'failed' ||
                        (reqRaw == 'failed' && !isDelivered);
                    final bool isSubmitted =
                        !isDelivered &&
                        !isFailed &&
                        (statusRaw == 'accepted' ||
                            statusRaw == 'submitted' ||
                            statusRaw == 'sent' ||
                            reqRaw == 'accepted' ||
                            reqRaw == 'submitted' ||
                            reqRaw == 'sent');
                    final bool isPending =
                        !isDelivered &&
                        !isFailed &&
                        !isSubmitted &&
                        (statusRaw == 'pending' ||
                            statusRaw == 'queued' ||
                            delRaw == 'pending');
                    final bool isRead = statusRaw == 'read';
                    final bool isGenerated = statusRaw == 'generated';

                    final String displayStatus = isDelivered
                        ? 'Delivered'
                        : isFailed
                        ? 'Failed'
                        : isRead
                        ? 'Read'
                        : isGenerated
                        ? 'Generated'
                        : isSubmitted
                        ? 'SMS Submitted'
                        : isPending
                        ? 'Pending'
                        : 'Status Awaiting Confirmation';

                    final Color statusColor = isFailed
                        ? Colors.red
                        : (isDelivered || isRead)
                        ? Colors.green
                        : isPending
                        ? Colors.orange
                        : isSubmitted
                        ? Colors.blue
                        : Colors.blueGrey;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.sms, color: statusColor, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${log['patient_name'] ?? 'Patient'} (${log['recipient_phone'] ?? '--'}) • $eventType • ${log['language'] ?? 'English'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    displayStatus,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Text(
                                '${log['message_text'] ?? ''}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Sent: $sentAt${msgId.isNotEmpty ? ' • Ref: $msgId' : ''}${failReason.isNotEmpty ? ' • Error: $failReason' : ''}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                                if (isGenerated)
                                  OutlinedButton(
                                    onPressed: () =>
                                        _markNotificationRead(log['id'] as int),
                                    child: const Text('Mark Read'),
                                  ),
                                if (isFailed)
                                  ElevatedButton(
                                    onPressed: () => _retryComm(log['id']),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.orange,
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('Retry'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildReportsTab() {
    if (_isLoadingReports)
      return const Center(child: CircularProgressIndicator());
    final summary = _reports['summary'] is Map
        ? _reports['summary'] as Map
        : {};
    final stageAvg = _reports['stage_averages'] is List
        ? _reports['stage_averages'] as List
        : [];
    final doctorStats = _reports['doctor_stats'] is List
        ? _reports['doctor_stats'] as List
        : [];
    final nurseStats = _reports['nurse_stats'] is List
        ? _reports['nurse_stats'] as List
        : [];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Text(
              'Report Period:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'daily', label: Text('Daily')),
                ButtonSegment(value: 'weekly', label: Text('Weekly')),
                ButtonSegment(value: 'monthly', label: Text('Monthly')),
              ],
              selected: {_reportRange},
              onSelectionChanged: (v) {
                setState(() => _reportRange = v.first);
                _fetchReports();
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _metaChip('Total Visits: ${summary['total_visits'] ?? 0}'),
            _metaChip('Delayed Patients: ${summary['delayed_count'] ?? 0}'),
            _metaChip(
              'Avg Visit Duration: ${summary['avg_total_visit_minutes'] ?? 0} mins',
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'Average Time by Stage',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...stageAvg.map(
          (s) => ListTile(
            dense: true,
            title: Text(s['stage_name']?.toString() ?? ''),
            trailing: Text(
              '${s['avg_minutes'] ?? 0} mins (${s['stage_count'] ?? 0})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const Divider(),
        const Text(
          'Doctor-wise Patient Handling',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        ...doctorStats.map(
          (d) => ListTile(
            dense: true,
            title: Text('Dr. ${d['doctor_name']}'),
            subtitle: Text(
              'Completed: ${d['completed_patients']} • Delayed: ${d['delayed_patients']}',
            ),
            trailing: Text(
              '${d['total_patients']} pts (Avg wait ${d['avg_wait_minutes'] ?? 0}m)',
            ),
          ),
        ),
        const Divider(),
        const Text(
          'Nurse-wise Processing',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        ...nurseStats.map(
          (n) => ListTile(
            dense: true,
            title: Text(n['nurse_name']?.toString() ?? 'Nurse'),
            trailing: Text(
              '${n['assessments_handled']} assessments (Avg ${n['avg_assessment_minutes'] ?? 0}m)',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsTab() {
    if (_isLoadingSettings)
      return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Waiting-Time & Delay Thresholds (Minutes)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _settingNumField(
              'Registration Threshold',
              'registration_threshold_mins',
            ),
            _settingNumField(
              'Nurse Assessment Threshold',
              'nurse_assessment_threshold_mins',
            ),
            _settingNumField(
              'Waiting for Doctor Threshold',
              'waiting_for_doctor_threshold_mins',
            ),
            _settingNumField(
              'Avg Doctor Consultation',
              'doctor_consultation_avg_mins',
            ),
            _settingNumField(
              'Long Wait Outside Option',
              'long_wait_outside_threshold_mins',
            ),
            _settingNumField(
              'Return Reminder Before',
              'return_reminder_before_mins',
            ),
            _settingNumField('Return Grace Period', 'return_grace_period_mins'),
          ],
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text(
            'Enable Bilingual (Tamil / English) SMS Notifications (Twilio)',
          ),
          value: _settings['sms_enabled'] == true,
          onChanged: (v) => setState(() => _settings['sms_enabled'] = v),
        ),
        SwitchListTile(
          title: const Text(
            'Enable Automated Bilingual Voice Calls (Twilio Prerecorded Audio)',
          ),
          value: _settings['voice_call_enabled'] == true,
          onChanged: (v) => setState(() => _settings['voice_call_enabled'] = v),
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: (_settings['delay_audio_url'] ?? '').toString(),
          onChanged: (v) => _settings['delay_audio_url'] = v,
          decoration: const InputDecoration(
            labelText:
                'Consultation Delay Tamil Audio URL (Public HTTPS MP3/WAV)',
            hintText: 'https://your-host/audio/tamil-consultation-delay.mp3',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          initialValue: (_settings['delay_audio_url_en'] ?? '').toString(),
          onChanged: (v) => _settings['delay_audio_url_en'] = v,
          decoration: const InputDecoration(
            labelText:
                'Consultation Delay English Audio URL (Public HTTPS MP3/WAV)',
            hintText: 'https://your-host/audio/english-consultation-delay.mp3',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          initialValue: (_settings['doctor_ready_audio_url'] ?? '').toString(),
          onChanged: (v) => _settings['doctor_ready_audio_url'] = v,
          decoration: const InputDecoration(
            labelText: 'Doctor Ready Tamil Audio URL (Public HTTPS MP3/WAV)',
            hintText: 'https://your-host/audio/tamil-doctor-ready.mp3',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          initialValue: (_settings['doctor_ready_audio_url_en'] ?? '')
              .toString(),
          onChanged: (v) => _settings['doctor_ready_audio_url_en'] = v,
          decoration: const InputDecoration(
            labelText: 'Doctor Ready English Audio URL (Public HTTPS MP3/WAV)',
            hintText: 'https://your-host/audio/english-doctor-ready.mp3',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const Divider(height: 24),
        Card(
          color: const Color(0xFFF8FAFC),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _gatewayStatus['configured'] == true
                          ? Icons.verified_outlined
                          : Icons.warning_amber_rounded,
                      color: _gatewayStatus['configured'] == true
                          ? Colors.green
                          : Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Twilio SMS & Tamil Voice Gateway (${_gatewayStatus['test_mode'] == true ? 'Test Mode' : 'Live'})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                if ((_gatewayStatus['message'] ?? '')
                    .toString()
                    .isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _gatewayStatus['message'].toString(),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _gatewayStatus['configured'] == true
                          ? Colors.green.shade800
                          : Colors.orange.shade900,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _testSmsPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Mobile Number (+91)',
                          hintText: '9342193932',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<String>(
                        value: _testChannel,
                        decoration: const InputDecoration(
                          labelText: 'Channel',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(value: 'SMS', child: Text('SMS')),
                          DropdownMenuItem(
                            value: 'Voice',
                            child: Text('Voice Call'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _testChannel = v);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<String>(
                        value: _testSmsLang,
                        decoration: const InputDecoration(
                          labelText: 'Language',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'English',
                            child: Text('English'),
                          ),
                          DropdownMenuItem(
                            value: 'Tamil',
                            child: Text('Tamil'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _testSmsLang = v);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 300,
                      child: TextField(
                        controller: _testSmsMsgCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Test Message (Optional)',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _isSendingTestSms ? null : _sendTestSms,
                      icon: _isSendingTestSms
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send),
                      label: Text('Send Test $_testChannel'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                if (_testSmsResult != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _testSmsResult!['success'] == true
                          ? Colors.green.withOpacity(0.1)
                          : Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _testSmsResult!['success'] == true
                            ? Colors.green
                            : Colors.red,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Request Status: ${_testSmsResult!['request_status'] ?? _testSmsResult!['status']} • Delivery Status: ${_testSmsResult!['delivery_status'] ?? 'Pending'}${_testSmsResult!['provider_request_id'] != null ? ' • Message ID: ${_testSmsResult!['provider_request_id']}' : ''}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: _testSmsResult!['success'] == true
                                ? Colors.green.shade900
                                : Colors.red.shade900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_testSmsResult!['message']}',
                          style: TextStyle(
                            fontSize: 12,
                            color: _testSmsResult!['success'] == true
                                ? Colors.green.shade800
                                : Colors.red.shade800,
                          ),
                        ),
                        if (_testSmsResult!['log_id'] != null &&
                            _testSmsResult!['provider_request_id'] != null) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _checkDeliveryStatus(
                              _testSmsResult!['log_id'] as int,
                              updateTestCard: true,
                            ),
                            icon: const Icon(Icons.sync, size: 16),
                            label: const Text('Check Delivery Status'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const Divider(height: 24),
        const Text(
          'Notification Templates & Triggers (English & Tamil — SMS & Voice)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ..._templates.map(
          (t) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t['event_label'] ?? t['event_key'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const Text(
                        'Trigger Active',
                        style: TextStyle(fontSize: 12),
                      ),
                      Switch(
                        value: t['is_active'] != false,
                        onChanged: (v) => setState(() => t['is_active'] = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: t['sms_template_en']?.toString() ?? '',
                    onChanged: (v) => t['sms_template_en'] = v,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'English SMS Template',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: t['sms_template_ta']?.toString() ?? '',
                    onChanged: (v) => t['sms_template_ta'] = v,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Tamil SMS Template',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: t['voice_template_en']?.toString() ?? '',
                    onChanged: (v) => t['voice_template_en'] = v,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'English Voice Call Script',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: t['voice_template_ta']?.toString() ?? '',
                    onChanged: (v) => t['voice_template_ta'] = v,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Tamil Voice Call Script',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _isSavingSettings
              ? null
              : () async {
                  setState(() => _isSavingSettings = true);
                  try {
                    await ApiService.put(
                      '$_baseUrl/consultation-queue/settings',
                      {'settings': _settings, 'templates': _templates},
                    );
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Queue settings & templates saved'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } finally {
                    if (mounted) setState(() => _isSavingSettings = false);
                  }
                },
          icon: const Icon(Icons.save),
          label: const Text('Save Settings & Templates'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _settingNumField(String label, String key) {
    return SizedBox(
      width: 220,
      child: TextFormField(
        initialValue: (_settings[key] ?? '').toString(),
        keyboardType: TextInputType.number,
        onChanged: (v) =>
            _settings[key] = int.tryParse(v.trim()) ?? _settings[key],
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}
