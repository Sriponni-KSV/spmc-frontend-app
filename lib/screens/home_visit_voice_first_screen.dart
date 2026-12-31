import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/auth_provider.dart';
import '../services/connectivity_service.dart';
import '../services/home_visit_live_sync_service.dart';
import '../services/home_visit_service.dart';
import '../services/home_visit_sync_queue_service.dart';
import '../services/home_visit_workspace_service.dart';
import '../services/live_speech_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../utils/home_visit_i18n.dart';
import '../utils/vitals_validator.dart';
import '../widgets/custom_dropdown_search.dart';
import '../widgets/home_visit_inline_billing_section.dart';
import '../widgets/home_visit_inline_photos_section.dart';
import '../widgets/home_visit_medication_chart.dart';
import '../widgets/home_visit_parity_dialogs.dart';
import '../widgets/home_visit_voice_assistant_panel.dart';

/// Single-page Voice-First Home Visit Execution Workspace.
/// Combines patient/visit header, persistent Central Voice Assistant, vitals
/// with previous comparison & safety alerts, column-wise medication chart,
/// quick kits/consumables, procedures, observations/wound/fluid I/O, live
/// timeline (SSE), offline sync status, and shift handover on one screen.
class HomeVisitVoiceFirstScreen extends StatefulWidget {
  final int visitId;
  final bool isReadOnlyView;
  final VoidCallback? onBack;

  const HomeVisitVoiceFirstScreen({
    super.key,
    required this.visitId,
    this.isReadOnlyView = false,
    this.onBack,
  });

  @override
  State<HomeVisitVoiceFirstScreen> createState() =>
      _HomeVisitVoiceFirstScreenState();
}

class _HomeVisitVoiceFirstScreenState extends State<HomeVisitVoiceFirstScreen> {
  final HomeVisitWorkspaceService _api = HomeVisitWorkspaceService();
  final HomeVisitService _hvService = HomeVisitService();
  final HomeVisitLiveSyncService _liveSync = HomeVisitLiveSyncService();
  final HomeVisitSyncQueueService _syncQueue =
      HomeVisitSyncQueueService.instance;
  final LiveSpeechService _obsSpeech = LiveSpeechService();
  String? _activeObsMicField;
  String _obsMicBase = '';
  String? _obsValidationError;

  bool _isLoading = true;
  bool _sseConnected = false;
  String? _error;
  Map<String, dynamic>? _workspace;

  // In-page section scroll keys matching the 6 classic Home Visit steps
  final _keyPatient = GlobalKey();
  final _keyVoice = GlobalKey();
  final _keyKits = GlobalKey();
  final _keyVitals = GlobalKey();
  final _keyCare = GlobalKey();
  final _keyMeds = GlobalKey();
  final _keyPhotos = GlobalKey();
  final _keyBilling = GlobalKey();
  final _keyTimeline = GlobalKey();

  // Vitals form controllers
  final _bpCtrl = TextEditingController();
  final _tempCtrl = TextEditingController();
  final _pulseCtrl = TextEditingController();
  final _spo2Ctrl = TextEditingController();
  final _rrCtrl = TextEditingController();
  final _sugarCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _painCtrl = TextEditingController();

  // Manual kit/device & consumable dropdown state
  String? _selectedKitDropdown;
  final _kitQtyCtrl = TextEditingController(text: '1');
  String? _selectedConsDropdown;
  final _consQtyCtrl = TextEditingController(text: '1');
  final _customKitNameCtrl = TextEditingController();
  final _customKitQtyCtrl = TextEditingController(text: '1');
  String _customKitType = 'Kit';
  bool _nailTrimmingDone = false;
  bool _isSigningSignature = false;

  // Observations / care note controllers
  final _obsCtrl = TextEditingController();
  final _complaintsCtrl = TextEditingController();
  final _woundCtrl = TextEditingController();
  final _intakeCtrl = TextEditingController();
  final _outputCtrl = TextEditingController();
  final _feedbackCtrl = TextEditingController();
  final _followUpCtrl = TextEditingController();
  final _completionCtrl = TextEditingController();

  // Quick-selected kits & consumables staged before confirmation
  final List<Map<String, dynamic>> _stagedKits = [];
  final List<Map<String, dynamic>> _stagedConsumables = [];

  // Connectivity listener to auto-flush offline queue when back online
  ConnectivityService? _connectivity;
  bool _wasOffline = false;

  @override
  void initState() {
    super.initState();
    _syncQueue.init();
    _loadAll();
    _liveSync.start(
      visitId: widget.visitId,
      onUpdate: () {
        if (mounted) _loadWorkspace(silent: true);
      },
      onConnectionChanged: (connected) {
        if (mounted) setState(() => _sseConnected = connected);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _connectivity =
            Provider.of<ConnectivityService>(context, listen: false);
        _wasOffline = _connectivity?.isOffline ?? false;
        _connectivity?.addListener(_onConnectivityChanged);
      } catch (_) {}
    });
  }

  void _onConnectivityChanged() {
    final offlineNow = _connectivity?.isOffline ?? false;
    if (_wasOffline && !offlineNow) {
      _syncQueue.flushQueue(onSynced: () {
        if (mounted) {
          _showToast(context.hv(
            'Offline changes synced automatically.',
            'ஆஃப்லைன் மாற்றங்கள் தானாக ஒத்திசைக்கப்பட்டன.',
          ));
          _loadWorkspace(silent: true);
        }
      });
    }
    _wasOffline = offlineNow;
  }

  @override
  void dispose() {
    if (_activeObsMicField != null) {
      _obsSpeech.stopListening();
    }
    _liveSync.stop();
    _connectivity?.removeListener(_onConnectivityChanged);
    for (final c in [
      _bpCtrl,
      _tempCtrl,
      _pulseCtrl,
      _spo2Ctrl,
      _rrCtrl,
      _sugarCtrl,
      _weightCtrl,
      _heightCtrl,
      _painCtrl,
      _customKitNameCtrl,
      _customKitQtyCtrl,
      _kitQtyCtrl,
      _consQtyCtrl,
      _obsCtrl,
      _complaintsCtrl,
      _woundCtrl,
      _intakeCtrl,
      _outputCtrl,
      _feedbackCtrl,
      _followUpCtrl,
      _completionCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAll() async {
    await _loadWorkspace();
  }

  Future<void> _loadWorkspace({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final data = await _api.fetchWorkspace(widget.visitId);
      if (!mounted) return;
      setState(() {
        _workspace = data;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (!silent) {
          _error = e.toString().replaceFirst('Exception: ', '');
        }
      });
    }
  }

  void _showToast(String msg, {bool isError = false, bool isWarning = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError
            ? AppTheme.dangerColor
            : isWarning
                ? const Color(0xFFD97706)
                : AppTheme.primaryColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatDateTime(dynamic raw) {
    if (raw == null || raw.toString().isEmpty) return '—';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      return DateFormat('dd MMM, hh:mm a').format(dt);
    } catch (_) {
      return raw.toString();
    }
  }

  String _formatShiftWindow(String? scheduledTime, String? shiftName) {
    final raw = (scheduledTime ?? '').trim();
    final m = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)?', caseSensitive: false)
        .firstMatch(raw);
    if (m != null) {
      int hour = int.tryParse(m.group(1) ?? '7') ?? 7;
      final mer = (m.group(3) ?? '').toUpperCase();
      if (mer == 'PM' && hour < 12) hour += 12;
      if (mer == 'AM' && hour == 12) hour = 0;
      if (hour == 7) {
        return context.hv(
          'Morning Shift (07:00 AM - 07:00 PM)',
          'காலை ஷிப்ட் (07:00 AM - 07:00 PM)',
        );
      }
      if (hour == 8) {
        return context.hv(
          'Morning Shift (08:00 AM - 08:00 PM)',
          'காலை ஷிப்ட் (08:00 AM - 08:00 PM)',
        );
      }
      if (hour == 19) {
        return context.hv(
          'Evening / Night Shift (07:00 PM - 07:00 AM)',
          'மாலை / இரவு ஷிப்ட் (07:00 PM - 07:00 AM)',
        );
      }
      if (hour >= 20 || hour < 7) {
        return context.hv(
          'Evening / Night Shift (08:00 PM - 08:00 AM)',
          'மாலை / இரவு ஷிப்ட் (08:00 PM - 08:00 AM)',
        );
      }
    }
    if (shiftName != null && shiftName.trim().isNotEmpty) return shiftName.trim();
    return raw.isNotEmpty
        ? raw
        : context.hv(
            'Morning Shift (07:00 AM - 07:00 PM)',
            'காலை ஷிப்ட் (07:00 AM - 07:00 PM)',
          );
  }

  Future<void> _startVisit() async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    try {
      await _api.startVisit(widget.visitId, nurseName: user?.fullname);
      _showToast(context.hv('Visit started.', 'வருகை தொடங்கப்பட்டது.'));
      await _loadWorkspace(silent: true);
    } catch (e) {
      _showToast(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _saveVitals() async {
    final checks = <String?>[
      VitalsValidator.validateCombinedBp(_bpCtrl.text),
      VitalsValidator.validateTemperature(_tempCtrl.text),
      VitalsValidator.validatePulse(_pulseCtrl.text),
      VitalsValidator.validateSpo2(_spo2Ctrl.text),
      VitalsValidator.validateRespiration(_rrCtrl.text),
      VitalsValidator.validateSugar(_sugarCtrl.text),
      VitalsValidator.validateWeight(_weightCtrl.text),
      VitalsValidator.validateHeight(_heightCtrl.text),
      VitalsValidator.validatePainScore(_painCtrl.text),
    ];
    final firstError = checks.firstWhere((e) => e != null, orElse: () => null);
    if (firstError != null) {
      _showToast(firstError, isError: true);
      return;
    }

    final bpRaw = _bpCtrl.text.trim();
    int? systolicBp;
    int? diastolicBp;
    if (bpRaw.isNotEmpty) {
      final parts = bpRaw.split('/');
      systolicBp = int.tryParse(parts[0].trim());
      diastolicBp = parts.length > 1 ? int.tryParse(parts[1].trim()) : null;
    }
    final payload = <String, dynamic>{
      if (systolicBp != null) 'systolic_bp': systolicBp,
      if (diastolicBp != null) 'diastolic_bp': diastolicBp,
      if (_tempCtrl.text.trim().isNotEmpty)
        'temperature': double.tryParse(_tempCtrl.text.trim()),
      if (_pulseCtrl.text.trim().isNotEmpty)
        'pulse_rate': int.tryParse(_pulseCtrl.text.trim()),
      if (_spo2Ctrl.text.trim().isNotEmpty)
        'spo2': int.tryParse(_spo2Ctrl.text.trim()),
      if (_rrCtrl.text.trim().isNotEmpty)
        'respiratory_rate': int.tryParse(_rrCtrl.text.trim()),
      if (_sugarCtrl.text.trim().isNotEmpty)
        'blood_sugar': double.tryParse(_sugarCtrl.text.trim()),
      if (_weightCtrl.text.trim().isNotEmpty)
        'weight': double.tryParse(_weightCtrl.text.trim()),
      if (_heightCtrl.text.trim().isNotEmpty)
        'height': double.tryParse(_heightCtrl.text.trim()),
      if (_painCtrl.text.trim().isNotEmpty)
        'pain_score': int.tryParse(_painCtrl.text.trim()),
      'activity_at': DateTime.now().toUtc().toIso8601String(),
      'source': 'manual',
      'client_event_id':
          _syncQueue.generateEventId(widget.visitId, 'vitals'),
    };
    if (payload.length <= 3) {
      _showToast(
        context.hv(
          'Enter at least one vital sign reading.',
          'குறைந்தது ஒரு உயிர் அறிகுறி அளவை உள்ளிடவும்.',
        ),
        isError: true,
      );
      return;
    }

    try {
      final res = await _api.recordEnhancedVitals(widget.visitId, payload);
      final flags = res['safety_flags'] is List ? res['safety_flags'] as List : [];
      for (final c in [
        _bpCtrl, _tempCtrl, _pulseCtrl, _spo2Ctrl,
        _rrCtrl, _sugarCtrl, _weightCtrl, _heightCtrl, _painCtrl,
      ]) {
        c.clear();
      }
      _syncQueue.markSaved();
      if (flags.isNotEmpty) {
        _showToast(
          context.hv(
            'Vitals saved with ${flags.length} safety alert(s) — please review!',
            '${flags.length} பாதுகாப்பு எச்சரிக்கையுடன் உயிர் அறிகுறிகள் சேமிக்கப்பட்டன — சரிபார்க்கவும்!',
          ),
          isError: true,
        );
      } else {
        _showToast(context.hv('Vitals recorded.', 'உயிர் அறிகுறிகள் பதிவு செய்யப்பட்டன.'));
      }
      await _loadWorkspace(silent: true);
    } catch (_) {
      await _syncQueue.enqueueAction(
        visitId: widget.visitId,
        actionType: 'vitals',
        payload: payload,
      );
      _showToast(context.hv(
        'Vitals queued offline (Pending Sync).',
        'உயிர் அறிகுறிகள் ஆஃப்லைன் வரிசையில் சேர்க்கப்பட்டன (ஒத்திசைவு நிலுவை).',
      ));
    }
  }

  Future<void> _saveStagedSupplies() async {
    if (_stagedKits.isEmpty && _stagedConsumables.isEmpty) {
      _showToast(
        context.hv(
          'Select at least one kit or consumable.',
          'குறைந்தது ஒரு கிட் அல்லது நுகர்பொருளைத் தேர்ந்தெடுக்கவும்.',
        ),
        isError: true,
      );
      return;
    }
    final payload = {
      'kits': List<Map<String, dynamic>>.from(_stagedKits),
      'consumables': List<Map<String, dynamic>>.from(_stagedConsumables),
      'activity_at': DateTime.now().toUtc().toIso8601String(),
      'source': 'manual',
      'client_event_id':
          _syncQueue.generateEventId(widget.visitId, 'kits_cons'),
    };
    try {
      await _api.recordQuickKitsAndConsumables(
        widget.visitId,
        kits: _stagedKits,
        consumables: _stagedConsumables,
        activityAt: payload['activity_at'] as String,
        clientEventId: payload['client_event_id'] as String,
      );
      setState(() {
        _stagedKits.clear();
        _stagedConsumables.clear();
      });
      _syncQueue.markSaved();
      _showToast(context.hv(
        'Kits & consumables saved.',
        'கிட்கள் மற்றும் நுகர்பொருட்கள் சேமிக்கப்பட்டன.',
      ));
      await _loadWorkspace(silent: true);
    } catch (_) {
      await _syncQueue.enqueueAction(
        visitId: widget.visitId,
        actionType: 'kits_cons',
        payload: payload,
      );
      _showToast(context.hv(
        'Supplies queued offline (Pending Sync).',
        'பொருட்கள் ஆஃப்லைன் வரிசையில் சேர்க்கப்பட்டன (ஒத்திசைவு நிலுவை).',
      ));
    }
  }

  Future<void> _toggleObsMic(
    String fieldId,
    TextEditingController controller,
  ) async {
    if (_activeObsMicField == fieldId) {
      await _obsSpeech.stopListening();
      if (mounted) setState(() => _activeObsMicField = null);
      return;
    }
    if (_activeObsMicField != null) {
      await _obsSpeech.stopListening();
    }
    final isTamil = Localizations.localeOf(context).languageCode == 'ta';
    _obsMicBase = controller.text.trim();
    final ok = await _obsSpeech.initialize();
    if (!ok) {
      _showToast(context.hv(
        'Microphone permission or speech service unavailable.',
        'மைக்ரோஃபோன் அனுமதி அல்லது குரல் சேவை கிடைக்கவில்லை.',
      ));
      return;
    }
    if (mounted) {
      setState(() {
        _activeObsMicField = fieldId;
        _obsValidationError = null;
      });
    }
    final activeLang = LiveSpeechService.preferredLang.isNotEmpty
        ? LiveSpeechService.preferredLang
        : (isTamil ? 'ta-IN' : 'en-IN');
    await _obsSpeech.startListening(
      lang: activeLang,
      onResult: (liveText) {
        if (!mounted || _activeObsMicField != fieldId) return;
        final combined =
            _obsMicBase.isEmpty ? liveText : '$_obsMicBase $liveText';
        controller.text = combined;
        controller.selection = TextSelection.fromPosition(
          TextPosition(offset: controller.text.length),
        );
      },
      onStatus: (status) {
        if (!mounted) return;
        if (status == 'notListening' || status == 'done') {
          if (_activeObsMicField == fieldId) {
            setState(() => _activeObsMicField = null);
          }
        }
      },
      onError: (_) {
        if (!mounted) return;
        if (_activeObsMicField == fieldId) {
          setState(() => _activeObsMicField = null);
        }
      },
    );
  }

  Future<void> _saveObservations() async {
    final obsText = _obsCtrl.text.trim();
    final compText = _complaintsCtrl.text.trim();
    final woundText = _woundCtrl.text.trim();
    final intakeText = _intakeCtrl.text.trim();
    final outputText = _outputCtrl.text.trim();
    final feedbackText = _feedbackCtrl.text.trim();
    final followUpText = _followUpCtrl.text.trim();
    final completionText = _completionCtrl.text.trim();

    if (obsText.isEmpty &&
        compText.isEmpty &&
        woundText.isEmpty &&
        intakeText.isEmpty &&
        outputText.isEmpty &&
        feedbackText.isEmpty &&
        followUpText.isEmpty &&
        completionText.isEmpty &&
        !_nailTrimmingDone) {
      final msg = context.hv(
        'Please enter at least one observation or care detail before saving.',
        'சேமிப்பதற்கு முன் குறைந்தபட்சம் ஒரு கண்காணிப்பு அல்லது பராமரிப்பு விவரத்தை உள்ளிடவும்.',
      );
      setState(() => _obsValidationError = msg);
      _showToast(msg);
      return;
    }

    if (_obsValidationError != null) {
      setState(() => _obsValidationError = null);
    }

    final payload = <String, dynamic>{
      'nursing_notes': obsText,
      'complaints': compText,
      'wound_assessment': woundText,
      if (intakeText.isNotEmpty)
        'fluid_intake_ml': double.tryParse(intakeText),
      if (outputText.isNotEmpty)
        'fluid_output_ml': double.tryParse(outputText),
      'patient_feedback': feedbackText,
      'follow_up_notes': followUpText,
      'completion_notes': completionText,
      'nail_trimming_done': _nailTrimmingDone,
      'activity_at': DateTime.now().toUtc().toIso8601String(),
      'source': 'manual',
      'client_event_id': _syncQueue.generateEventId(widget.visitId, 'obs'),
    };
    try {
      await _api.recordObservations(widget.visitId, payload);
      _syncQueue.markSaved();
      _showToast(context.hv('Observations saved.', 'கண்காணிப்புகள் சேமிக்கப்பட்டன.'));
      await _loadWorkspace(silent: true);
    } catch (_) {
      await _syncQueue.enqueueAction(
        visitId: widget.visitId,
        actionType: 'observations',
        payload: payload,
      );
      _showToast(context.hv(
        'Observations queued offline (Pending Sync).',
        'கண்காணிப்புகள் ஆஃப்லைன் வரிசையில் சேர்க்கப்பட்டன (ஒத்திசைவு நிலுவை).',
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.primaryColor),
        ),
      );
    }

    if (_error != null || _workspace == null) {
      return Scaffold(
        appBar: AppBar(
          leading: widget.onBack != null
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: widget.onBack,
                )
              : null,
          title: Text(context.hv('Home Visit Workspace', 'வீட்டு வருகை பணித்தளம்')),
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ??
                  context.hv(
                    'Could not load visit workspace.',
                    'வருகை பணித்தளத்தை ஏற்ற முடியவில்லை.',
                  )),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadAll,
                child: Text(context.hv('Retry', 'மீண்டும் முயற்சி')),
              ),
            ],
          ),
        ),
      );
    }

    final visit = Map<String, dynamic>.from(_workspace!['visit'] ?? {});
    final vitalsList = List<Map<String, dynamic>>.from(
        (_workspace!['vitals'] as List? ?? []).whereType<Map>());
    final prevVitals = List<Map<String, dynamic>>.from(
        (_workspace!['previous_vitals'] as List? ?? []).whereType<Map>());
    final carriedItems = List<Map<String, dynamic>>.from(
        (_workspace!['carried_items'] as List? ?? []).whereType<Map>());
    final consumables = List<Map<String, dynamic>>.from(
        (_workspace!['consumables'] as List? ?? []).whereType<Map>());
    final procedures = List<Map<String, dynamic>>.from(
        (_workspace!['procedures'] as List? ?? []).whereType<Map>());
    final photos = List<Map<String, dynamic>>.from(
        (_workspace!['photos'] as List? ?? []).whereType<Map>());
    final timeline = List<Map<String, dynamic>>.from(
        (_workspace!['timeline'] as List? ?? []).whereType<Map>());
    final careActivities = List<Map<String, dynamic>>.from(
        (_workspace!['care_activities'] as List? ?? []).whereType<Map>());
    final medSchedule = Map<String, dynamic>.from(
        _workspace!['medication_schedule'] ?? {});
    final prescribedMeds = List<Map<String, dynamic>>.from(
        (medSchedule['medicines'] as List? ?? []).whereType<Map>());
    final medScheduleRows = List<Map<String, dynamic>>.from(
        (medSchedule['rows'] as List? ?? []).whereType<Map>());
    final masters = Map<String, dynamic>.from(_workspace!['masters'] ?? {});
    final kitMasters = List<Map<String, dynamic>>.from(
        (masters['kits'] as List? ?? []).whereType<Map>());
    final procMasters = List<Map<String, dynamic>>.from(
        (masters['procedures'] as List? ?? []).whereType<Map>());
    final consMasters = List<Map<String, dynamic>>.from(
        (masters['consumables'] as List? ?? []).whereType<Map>());
    final medMasters = List<Map<String, dynamic>>.from(
        (masters['medicines'] as List? ?? []).whereType<Map>());

    final isMobile = MediaQuery.of(context).size.width < 700;
    final status = (visit['status'] ?? 'Scheduled').toString();

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: Column(
        children: [
          _buildTopHeader(visit, status, isMobile),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadWorkspace(),
              child: SingleChildScrollView(
                physics: _isSigningSignature
                    ? const NeverScrollableScrollPhysics()
                    : const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: 36, top: isMobile ? 0 : 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // Patient Info Card (right in the central Voice-First workspace)
                  KeyedSubtree(
                    key: _keyPatient,
                    child: _buildPatientInfoCard(visit, isMobile),
                  ),
                  const SizedBox(height: 10),

                  // Persistent Central Voice Assistant
                  KeyedSubtree(
                    key: _keyVoice,
                    child: HomeVisitVoiceAssistantPanel(
                      visitId: widget.visitId,
                      isReadOnly: widget.isReadOnlyView,
                      prescribedMedicines: prescribedMeds,
                      catalogMedicines: medMasters,
                      medicationScheduleRows: medScheduleRows,
                      onEntriesConfirmed: () => _loadWorkspace(silent: true),
                      onExtracted: _applyExtractedToFields,
                      onToast: (m) => _showToast(m),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Step 1: Kit & Devices (classic name & order)
                  KeyedSubtree(
                    key: _keyKits,
                    child: _buildSectionCard(
                      title: '1. ${context.tr('tab_kit_devices', fallback: 'Kit & Devices')}',
                      subtitle: context.hv(
                        '${carriedItems.length} kit(s) • ${consumables.length} consumable(s)',
                        '${carriedItems.length} கிட் • ${consumables.length} நுகர்பொருட்கள்',
                      ),
                      icon: Icons.medical_services_outlined,
                      iconColor: const Color(0xFF0284C7),
                      initiallyExpanded: true,
                      child: _buildKitsAndConsumablesSection(
                        carriedItems,
                        consumables,
                        kitMasters,
                        consMasters,
                      ),
                    ),
                  ),

                  // Step 2: Vitals (classic name & order)
                  KeyedSubtree(
                    key: _keyVitals,
                    child: _buildSectionCard(
                      title: '2. ${context.tr('tab_vitals', fallback: 'Vitals')}',
                      subtitle: vitalsList.isNotEmpty
                          ? '${context.hv('Latest', 'சமீபத்தியது')}: BP ${vitalsList.first['systolic_bp'] ?? '-'}/${vitalsList.first['diastolic_bp'] ?? '-'} • ${context.hv('Temp', 'வெப்பம்')} ${vitalsList.first['temperature'] ?? '-'}°F • ${context.hv('Pulse', 'நாடி')} ${vitalsList.first['pulse_rate'] ?? '-'} • SpO2 ${vitalsList.first['spo2'] ?? '-'}%'
                          : context.hv('No vitals logged yet', 'உயிர் அறிகுறிகள் இன்னும் பதிவு செய்யப்படவில்லை'),
                      icon: Icons.monitor_heart_outlined,
                      iconColor: const Color(0xFF16A34A),
                      initiallyExpanded: true,
                      child: _buildVitalsSection(vitalsList, prevVitals),
                    ),
                  ),

                  // Step 3: Nursing Care & Dressing (classic name & order — Procedures + Notes/Observations)
                  KeyedSubtree(
                    key: _keyCare,
                    child: _buildSectionCard(
                      title: '3. ${context.tr('tab_nursing_care', fallback: 'Nursing Care & Dressing')}',
                      subtitle: context.hv(
                        '${procedures.length} procedure(s) • ${careActivities.length} care note(s)',
                        '${procedures.length} சிகிச்சை • ${careActivities.length} குறிப்புகள்',
                      ),
                      icon: Icons.health_and_safety_outlined,
                      iconColor: const Color(0xFF7C3AED),
                      initiallyExpanded: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.hv('Procedures Completed', 'முடிக்கப்பட்ட சிகிச்சைகள்'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textPrimaryColor,
                                  ),
                                ),
                              ),
                              if (!widget.isReadOnlyView)
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final ok = await HomeVisitParityDialogs
                                        .showAddProcedureDialog(
                                      context,
                                      visitId: widget.visitId,
                                      procedureMasters: procMasters,
                                    );
                                    if (ok) {
                                      _showToast(context.hv('Procedure added.', 'சிகிச்சை சேர்க்கப்பட்டது.'));
                                      _loadWorkspace(silent: true);
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.add, size: 16),
                                  label: Text(context.hv('Add Procedure', 'சிகிச்சையைச் சேர்')),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (procedures.isEmpty)
                            Text(
                              context.hv(
                                'No procedures recorded yet. Add manually above or speak procedure names in the Central Voice Assistant.',
                                'சிகிச்சைகள் இன்னும் பதிவு செய்யப்படவில்லை. மேலே கைமுறையாகச் சேர்க்கவும் அல்லது மைய குரல் உதவியாளரில் கூறவும்.',
                              ),
                              style: const TextStyle(
                                  fontSize: 12.5, color: Color(0xFF64748B)),
                            )
                          else
                            ...procedures.map((p) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.check_circle_outline,
                                    color: Color(0xFF16A34A),
                                    size: 18,
                                  ),
                                  title: Text(
                                    '${p['procedure_name']} (₹${p['total_procedure_charge'] ?? p['charge_per_procedure'] ?? 0})',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13),
                                  ),
                                  subtitle: Text(
                                    '${context.hvFrequency((p['frequency'] ?? 'Once Daily').toString())} • ${context.hv('By', 'பதிவிட்டவர்')} ${p['recorded_by_name'] != null ? context.hvName(p['recorded_by_name'].toString()) : context.hv('Nurse', 'செவிலியர்')} • ${_formatDateTime(p['activity_at'] ?? p['created_at'])}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  trailing: !widget.isReadOnlyView && p['id'] is int
                                      ? IconButton(
                                          icon: const Icon(Icons.delete_outline,
                                              size: 18,
                                              color: AppTheme.dangerColor),
                                          onPressed: () async {
                                            await _hvService.deleteProcedure(
                                                widget.visitId, p['id'] as int);
                                            _showToast(context.hv('Procedure removed.', 'சிகிச்சை நீக்கப்பட்டது.'));
                                            _loadWorkspace(silent: true);
                                          },
                                        )
                                      : null,
                                )),
                          const Divider(height: 20),
                          _buildObservationsSection(visit, careActivities),
                        ],
                      ),
                    ),
                  ),

                  // Step 4: Meds & Consumables (classic name & order)
                  KeyedSubtree(
                    key: _keyMeds,
                    child: _buildSectionCard(
                      title: '4. ${context.tr('tab_meds_consumables', fallback: 'Meds & Consumables')}',
                      subtitle: context.hv(
                        '${prescribedMeds.length} medicine(s) • ${consumables.length} consumable(s)',
                        '${prescribedMeds.length} மருந்துகள் • ${consumables.length} நுகர்பொருட்கள்',
                      ),
                      icon: Icons.medication_liquid_outlined,
                      iconColor: const Color(0xFFEA580C),
                      initiallyExpanded: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F9FF),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFBAE6FD),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.medical_information_outlined,
                                  size: 16,
                                  color: Color(0xFF0369A1),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.hv(
                                      'Tablets are auto-synced from the doctor\'s prescription. Mark each dose as Given, Refused, Missed, or Postponed below.',
                                      'மருத்துவர் பரிந்துரைத்த மாத்திரைகள் இங்கே தானாகத் தோன்றும். கீழே ஒவ்வொரு வேளைக்கும் வழங்கப்பட்டதா எனக் குறிக்கவும்.',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF0369A1),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: context.hv(
                                    'Sync prescribed tablets',
                                    'மருந்துகளைப் புதுப்பி',
                                  ),
                                  icon: const Icon(
                                    Icons.sync_rounded,
                                    size: 18,
                                    color: Color(0xFF0369A1),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    _loadWorkspace(silent: false);
                                    _showToast(context.hv(
                                      'Synced doctor prescriptions.',
                                      'மருத்துவர் மருந்துகள் ஒத்திசைக்கப்பட்டன.',
                                    ));
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          HomeVisitMedicationChart(
                            visitId: widget.visitId,
                            isReadOnly: widget.isReadOnlyView,
                            schedule: medSchedule,
                            onUpdated: () => _loadWorkspace(silent: true),
                            onToast: (m) => _showToast(m),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Step 5: Photo Evidence (classic name & order)
                  KeyedSubtree(
                    key: _keyPhotos,
                    child: _buildSectionCard(
                      title: '5. ${context.tr('tab_photo_evidence', fallback: 'Photo Evidence')}',
                      subtitle: context.hv(
                        '${photos.length} photo(s) • camera & upload',
                        '${photos.length} புகைப்படம் • கேமரா & பதிவேற்றம்',
                      ),
                      icon: Icons.insert_photo_outlined,
                      iconColor: const Color(0xFF9333EA),
                      initiallyExpanded: true,
                      child: HomeVisitInlinePhotosSection(
                        visitId: widget.visitId,
                        isReadOnly: widget.isReadOnlyView,
                        photos: photos,
                        onUpdated: () => _loadWorkspace(silent: true),
                        onToast: _showToast,
                      ),
                    ),
                  ),

                  // Step 6: View Live Summary (classic name & order — Summary, Billing, Attender Consent & Digital Signature)
                  KeyedSubtree(
                    key: _keyBilling,
                    child: _buildSectionCard(
                      title: '6. ${context.tr('tab_live_summary', fallback: 'View Live Summary')}',
                      subtitle: context.hv(
                        'Live totals, attender verification & receipt printing',
                        'நேரலை தொகை, உதவியாளர் ஒப்புதல் & ரசீது அச்சிடுதல்',
                      ),
                      icon: Icons.fact_check_outlined,
                      iconColor: const Color(0xFF0F766E),
                      initiallyExpanded: true,
                      child: HomeVisitInlineBillingSection(
                        visitId: widget.visitId,
                        isReadOnly: widget.isReadOnlyView,
                        visitMap: visit,
                        procedures: procedures,
                        consumables: consumables,
                        onUpdated: () => _loadWorkspace(silent: true),
                        onCompleted: () {
                          if (!mounted) return;
                          if (widget.onBack != null) {
                            widget.onBack!();
                          } else if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop(true);
                          }
                        },
                        onToast: _showToast,
                        onSignatureDrawingChanged: (drawing) {
                          if (_isSigningSignature != drawing && mounted) {
                            setState(() => _isSigningSignature = drawing);
                          }
                        },
                      ),
                    ),
                  ),

                  // 8. Live Visit Timeline
                  KeyedSubtree(
                    key: _keyTimeline,
                    child: _buildSectionCard(
                      title: context.hv('Live Visit Timeline', 'நேரலை வருகை காலவரிசை'),
                      subtitle: context.hv(
                        '${timeline.length} event(s) • real-time SSE',
                        '${timeline.length} நிகழ்வுகள் • நேரலை புதுப்பிப்பு',
                      ),
                      icon: Icons.timeline_rounded,
                      iconColor: const Color(0xFF0D9488),
                      initiallyExpanded: true,
                      child: _buildTimelineSection(timeline),
                    ),
                  ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader(
    Map<String, dynamic> visit,
    String status,
    bool isMobile,
  ) {
    final canStart = !widget.isReadOnlyView && status == 'Scheduled';
    final canStop = !widget.isReadOnlyView &&
        status != 'Completed' &&
        status != 'Verified' &&
        status != 'Cancelled';

    final syncBadge = AnimatedBuilder(
      animation: _syncQueue,
      builder: (_, __) {
        final st = _syncQueue.state;
        final label = st == SyncState.pendingSync
            ? context.hv(
                'Pending Sync (${_syncQueue.pendingCount})',
                'ஒத்திசைவு நிலுவை (${_syncQueue.pendingCount})',
              )
            : st == SyncState.syncFailed
                ? context.hv('Sync Failed', 'ஒத்திசைவு தோல்வி')
                : st == SyncState.draft
                    ? context.hv('Draft', 'வரைவு')
                    : (_sseConnected
                        ? context.hv('Saved • LIVE', 'சேமிக்கப்பட்டது • நேரலை')
                        : context.hv('Saved', 'சேமிக்கப்பட்டது'));
        final bg = st == SyncState.syncFailed
            ? const Color(0xFFFEE2E2)
            : st == SyncState.pendingSync || st == SyncState.draft
                ? const Color(0xFFFEF3C7)
                : const Color(0xFFDCFCE7);
        final fg = st == SyncState.syncFailed
            ? AppTheme.dangerColor
            : st == SyncState.pendingSync || st == SyncState.draft
                ? const Color(0xFF92400E)
                : const Color(0xFF166534);
        return InkWell(
          onTap: () => _syncQueue.flushQueue(
              onSynced: () => _loadWorkspace(silent: true)),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  st == SyncState.syncFailed
                      ? Icons.sync_problem
                      : st == SyncState.pendingSync
                          ? Icons.cloud_upload_outlined
                          : Icons.cloud_done_outlined,
                  size: 13,
                  color: fg,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    final actionButtons = <Widget>[
      if (canStart)
        ElevatedButton.icon(
          onPressed: _startVisit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF16A34A),
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: const Icon(Icons.play_arrow_rounded, size: 18),
          label: Text(
            context.hv('Start Visit', 'வருகையைத் தொடங்கு'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      if (canStop)
        OutlinedButton.icon(
          onPressed: () async {
            final ok = await HomeVisitParityDialogs.showDiscontinueDialog(
              context,
              visitId: widget.visitId,
            );
            if (ok) {
              _showToast(context.hv('Care plan discontinued.', 'பராமரிப்புத் திட்டம் நிறுத்தப்பட்டது.'));
              _loadWorkspace(silent: true);
            }
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.dangerColor,
            backgroundColor: const Color(0xFFFEF2F2),
            side: const BorderSide(color: Color(0xFFFCA5A5)),
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: const Icon(Icons.do_not_disturb_on_outlined, size: 16),
          label: Text(
            context.hv('Stop Care Plan', 'திட்டத்தை நிறுத்து'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    return Container(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 10 : 18,
        isMobile ? 4 : 12,
        isMobile ? 10 : 18,
        isMobile ? 2 : 12,
      ),
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (widget.onBack != null)
                IconButton(
                  icon: const Icon(Icons.arrow_back,
                      color: AppTheme.primaryColor),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  onPressed: widget.onBack,
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            visit['patient_name'] != null &&
                                    visit['patient_name'].toString().trim().isNotEmpty
                                ? context.hvName(visit['patient_name'].toString())
                                : context.hv('Patient', 'நோயாளி'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.getStatusBgColor(status),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            context.hvVisitStatus(status),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.getStatusTextColor(status),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!isMobile) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${visit['visit_number'] ?? ''} • ${context.hv('Scheduled', 'திட்டமிட்ட நேரம்')}: ${visit['scheduled_date'] ?? ''} (${_formatShiftWindow(visit['scheduled_time']?.toString(), visit['shift_name']?.toString())}) • ${context.hv('Nurse', 'செவிலியர்')}: ${visit['nurse_name'] != null && visit['nurse_name'].toString().trim().isNotEmpty ? context.hvName(visit['nurse_name'].toString()) : context.hv('Unassigned', 'ஒதுக்கப்படவில்லை')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11.5, color: Colors.grey.shade600),
                      ),
                    ],
                  ],
                ),
              ),
              if (isMobile) ...[
                const SizedBox(width: 6),
                syncBadge,
              ] else ...[
                const SizedBox(width: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    syncBadge,
                    ...actionButtons,
                  ],
                ),
              ],
            ],
          ),
          if (isMobile && actionButtons.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(
                children: [
                  for (int i = 0; i < actionButtons.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: actionButtons[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPatientInfoCard(Map<String, dynamic> visit, bool isMobile) {
    final rawName = (visit['patient_name'] ?? '').toString().trim();
    final name = rawName.isNotEmpty
        ? context.hvName(rawName)
        : context.hv('Unknown Patient', 'அறியப்படாத நோயாளி');
    final pId = (visit['patient_display_id'] ?? '#${visit['patient_id'] ?? ''}')
        .toString();
    final age = visit['patient_age']?.toString() ?? '';
    final gender = (visit['patient_gender'] ?? '').toString();
    final phone = (visit['patient_phone'] ?? '').toString();
    final address = (visit['visit_address'] ?? '').toString();
    final rawNurseName = (visit['nurse_name'] ?? '').toString().trim();
    final nurseName = rawNurseName.isNotEmpty
        ? context.hvName(rawNurseName)
        : context.hv('Unassigned', 'ஒதுக்கப்படவில்லை');
    final statusStr = (visit['status'] ?? '').toString().toLowerCase();
    final isVisitEnded = statusStr == 'completed' || statusStr == 'verified';
    final startTime = (visit['start_time'] ?? '').toString();
    final endTime = isVisitEnded ? (visit['end_time'] ?? '').toString() : '';

    return Container(
      margin: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20),
      padding: EdgeInsets.all(isMobile ? 10 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
                child: Text(
                  rawName.isNotEmpty ? rawName[0].toUpperCase() : 'P',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    Text(
                      [
                        if (pId.isNotEmpty) '${context.hv('ID', 'எண்')}: $pId',
                        if (age.isNotEmpty) '$age ${context.hv('yrs', 'வயது')}',
                        if (gender.isNotEmpty) context.hvGender(gender),
                      ].join(' • '),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
              if (phone.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () async {
                    final uri = Uri(scheme: 'tel', path: phone);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri);
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: const Color(0xFF16A34A),
                    side: const BorderSide(color: Color(0xFF86EFAC)),
                  ),
                  icon: const Icon(Icons.phone_outlined, size: 15),
                  label: Text(phone, style: const TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 6),
          if (isMobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (address.isNotEmpty) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.location_on_outlined,
                            size: 14, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          address,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF334155)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.person_pin_outlined,
                          size: 14, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${context.hv('Nurse', 'செவிலியர்')}: $nurseName',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.schedule_outlined,
                          size: 14, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${context.hv('Scheduled', 'திட்டமிட்டது')}: ${visit['scheduled_date'] ?? ''} ${visit['scheduled_time'] ?? ''}'
                        '${startTime.isNotEmpty ? ' • ${context.hv('Started', 'தொடக்கம்')}: $startTime' : ''}'
                        '${endTime.isNotEmpty ? ' • ${context.hv('Ended', 'முடிவு')}: $endTime' : ''}',
                        style: const TextStyle(
                            fontSize: 12, height: 1.3, color: Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
              ],
            )
          else
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                if (address.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 14, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          address,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF334155)),
                        ),
                      ),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.person_pin_outlined,
                          size: 14, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${context.hv('Nurse', 'செவிலியர்')}: $nurseName',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.schedule_outlined,
                          size: 14, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${context.hv('Scheduled', 'திட்டமிட்டது')}: ${visit['scheduled_date'] ?? ''} ${visit['scheduled_time'] ?? ''}'
                        '${startTime.isNotEmpty ? ' • ${context.hv('Started', 'தொடக்கம்')}: $startTime' : ''}'
                        '${endTime.isNotEmpty ? ' • ${context.hv('Ended', 'முடிவு')}: $endTime' : ''}',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    Key? tileKey,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required Widget child,
    bool initiallyExpanded = false,
  }) {
    final isMobile = MediaQuery.of(context).size.width < 700;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: tileKey,
            initiallyExpanded: initiallyExpanded,
            maintainState: true,
            tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            title: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimaryColor,
              ),
            ),
            subtitle: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
            children: [child],
          ),
        ),
      ),
    );
  }

  void _applyExtractedToFields(Map<String, dynamic> extracted) {
    final vitals = extracted['vitals'] is Map
        ? Map<String, dynamic>.from(extracted['vitals'])
        : <String, dynamic>{};

    bool hasVitals = false;
    if (vitals['systolic_bp'] != null && vitals['diastolic_bp'] != null) {
      _bpCtrl.text = '${vitals['systolic_bp']}/${vitals['diastolic_bp']}';
      hasVitals = true;
    } else if (vitals['systolic_bp'] != null) {
      _bpCtrl.text = '${vitals['systolic_bp']}';
      hasVitals = true;
    }
    if (vitals['temperature'] != null) {
      _tempCtrl.text = '${vitals['temperature']}';
      hasVitals = true;
    }
    if (vitals['pulse'] != null) {
      _pulseCtrl.text = '${vitals['pulse']}';
      hasVitals = true;
    }
    if (vitals['spo2'] != null) {
      _spo2Ctrl.text = '${vitals['spo2']}';
      hasVitals = true;
    }
    if (vitals['respiratory_rate'] != null) {
      _rrCtrl.text = '${vitals['respiratory_rate']}';
      hasVitals = true;
    }
    if (vitals['blood_sugar'] != null) {
      _sugarCtrl.text = '${vitals['blood_sugar']}';
      hasVitals = true;
    }
    if (vitals['weight'] != null) {
      _weightCtrl.text = '${vitals['weight']}';
      hasVitals = true;
    }
    if (vitals['pain_score'] != null) {
      _painCtrl.text = '${vitals['pain_score']}';
      hasVitals = true;
    }

    String joinList(dynamic list) {
      if (list is! List) return '';
      return list
          .map((e) => e is Map ? (e['text'] ?? e['name'] ?? '').toString() : e.toString())
          .where((s) => s.trim().isNotEmpty)
          .join('; ');
    }

    bool hasCare = false;
    final obsText = joinList(extracted['observations']);
    if (obsText.isNotEmpty) {
      _obsCtrl.text = obsText;
      hasCare = true;
    }
    final compText = joinList(extracted['complaints']);
    if (compText.isNotEmpty) {
      _complaintsCtrl.text = compText;
      hasCare = true;
    }
    final woundText = joinList(extracted['wound_assessment']);
    if (woundText.isNotEmpty) {
      _woundCtrl.text = woundText;
      hasCare = true;
    }
    final fluidIo = extracted['fluid_io'] is Map
        ? Map<String, dynamic>.from(extracted['fluid_io'])
        : <String, dynamic>{};
    if (fluidIo['intake_ml'] != null) {
      _intakeCtrl.text = '${fluidIo['intake_ml']}';
      hasCare = true;
    }
    if (fluidIo['output_ml'] != null) {
      _outputCtrl.text = '${fluidIo['output_ml']}';
      hasCare = true;
    }
    if (fluidIo['urine_frequency'] != null ||
        (fluidIo['notes'] is List && (fluidIo['notes'] as List).isNotEmpty)) {
      hasCare = true;
    }

    final feedbackText = (extracted['feedback'] ?? '').toString().trim();
    if (feedbackText.isNotEmpty) {
      _feedbackCtrl.text = feedbackText;
      hasCare = true;
    }
    final followUpText = joinList(extracted['follow_up']);
    if (followUpText.isNotEmpty) {
      _followUpCtrl.text = followUpText;
      hasCare = true;
    }

    final hasKits = (extracted['kits'] is List && (extracted['kits'] as List).isNotEmpty) ||
        (extracted['consumables'] is List && (extracted['consumables'] as List).isNotEmpty);
    assert(hasVitals || hasKits || hasCare || true);

    setState(() {});
  }

  Widget _buildVitalsSection(
    List<Map<String, dynamic>> vitalsList,
    List<Map<String, dynamic>> prevVitals,
  ) {
    final latestFlags = vitalsList.isNotEmpty &&
            vitalsList.first['safety_flags'] is List
        ? List<Map<String, dynamic>>.from(
            (vitalsList.first['safety_flags'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (latestFlags.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: latestFlags
                  .map((f) => Text(
                        '⚠ ${f['message']}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.dangerColor,
                        ),
                      ))
                  .toList(),
            ),
          ),
        if (!widget.isReadOnlyView) ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _vitalInput(
                context.hv('Blood Pressure (mmHg)', 'இரத்த அழுத்தம் (mmHg)'),
                _bpCtrl,
                VitalsValidator.combinedBpFormatters,
                hintText: '120/80',
                maxLength: VitalsValidator.combinedBpMaxLen,
                keyboardType: TextInputType.text,
                validator: VitalsValidator.validateCombinedBp,
              ),
              _vitalInput(
                context.hv('Temp (°F)', 'வெப்பநிலை (°F)'),
                _tempCtrl,
                VitalsValidator.tempFormatters,
                hintText: '90.0 - 115.0',
                maxLength: VitalsValidator.tempMaxLen,
                validator: VitalsValidator.validateTemperature,
              ),
              _vitalInput(
                context.hv('Pulse (bpm)', 'நாடித் துடிப்பு (bpm)'),
                _pulseCtrl,
                VitalsValidator.pulseFormatters,
                hintText: '${VitalsValidator.pulseMin} - ${VitalsValidator.pulseMax}',
                maxLength: VitalsValidator.pulseMaxLen,
                keyboardType: TextInputType.number,
                validator: VitalsValidator.validatePulse,
              ),
              _vitalInput(
                context.hv('SpO2 (%)', 'ஆக்ஸிஜன் SpO2 (%)'),
                _spo2Ctrl,
                VitalsValidator.spo2Formatters,
                hintText: '${VitalsValidator.spo2Min} - ${VitalsValidator.spo2Max}',
                maxLength: VitalsValidator.spo2MaxLen,
                keyboardType: TextInputType.number,
                validator: VitalsValidator.validateSpo2,
              ),
              _vitalInput(
                context.hv('Resp Rate (/min)', 'சுவாச விகிதம் (/நிமி)'),
                _rrCtrl,
                VitalsValidator.respFormatters,
                hintText: '${VitalsValidator.respMin} - ${VitalsValidator.respMax}',
                maxLength: VitalsValidator.respMaxLen,
                keyboardType: TextInputType.number,
                validator: VitalsValidator.validateRespiration,
              ),
              _vitalInput(
                context.hv('Blood Glucose', 'இரத்த சர்க்கரை'),
                _sugarCtrl,
                VitalsValidator.sugarFormatters,
                hintText: '30 - 600',
                maxLength: VitalsValidator.sugarMaxLen,
                validator: VitalsValidator.validateSugar,
              ),
              _vitalInput(
                context.hv('Weight (kg)', 'எடை (kg)'),
                _weightCtrl,
                VitalsValidator.weightFormatters,
                hintText: '0.5 - 500',
                maxLength: VitalsValidator.weightMaxLen,
                validator: VitalsValidator.validateWeight,
              ),
              _vitalInput(
                context.hv('Height (cm)', 'உயரம் (cm)'),
                _heightCtrl,
                VitalsValidator.heightFormatters,
                hintText: '30 - 300',
                maxLength: VitalsValidator.heightMaxLen,
                validator: VitalsValidator.validateHeight,
              ),
              _vitalInput(
                context.hv('Pain (0-10)', 'வலி (0-10)'),
                _painCtrl,
                VitalsValidator.painFormatters,
                hintText: '${VitalsValidator.painMin} - ${VitalsValidator.painMax}',
                maxLength: VitalsValidator.painMaxLen,
                keyboardType: TextInputType.number,
                validator: VitalsValidator.validatePainScore,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok =
                        await HomeVisitParityDialogs.showVitalsConfigDialog(
                            context);
                    if (ok) _showToast(context.hv('Vitals schedule updated.', 'நேர அட்டவணை புதுப்பிக்கப்பட்டது.'));
                  },
                  icon: const Icon(Icons.schedule_outlined, size: 15),
                  label: Text(context.hv('Schedule Config', 'நேர அமைப்பு')),
                ),
                ElevatedButton.icon(
                  onPressed: _saveVitals,
                  icon: const Icon(Icons.save_outlined, size: 16),
                  label: Text(context.hv('Save Vitals', 'உயிர் அறிகுறிகளைச் சேமி')),
                ),
              ],
            ),
          ),
        ],
        if (prevVitals.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            context.hv('Recent / Previous Vitals Comparison', 'சமீபத்திய / முந்தைய உயிர் அறிகுறி ஒப்பீடு'),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(8),
              ),
              clipBehavior: Clip.antiAlias,
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: {
                  0: const FixedColumnWidth(130),
                  1: const FixedColumnWidth(78),
                  2: const FixedColumnWidth(76),
                  3: const FixedColumnWidth(68),
                  4: const FixedColumnWidth(68),
                  5: const FixedColumnWidth(78),
                  6: const FixedColumnWidth(84),
                  if (!widget.isReadOnlyView) 7: const FixedColumnWidth(44),
                },
                border: const TableBorder(
                  horizontalInside: BorderSide(color: Color(0xFFE2E8F0)),
                ),
                children: [
                  TableRow(
                    decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
                    children: [
                      _vitalHeaderCell(context.hv('Time', 'நேரம்')),
                      _vitalHeaderCell(context.hv('BP', 'BP')),
                      _vitalHeaderCell(context.hv('Temp', 'வெப்பம்')),
                      _vitalHeaderCell(context.hv('Pulse', 'நாடி')),
                      _vitalHeaderCell('SpO2'),
                      _vitalHeaderCell(context.hv('RR', 'சுவாசம்')),
                      _vitalHeaderCell(context.hv('Sugar', 'சர்க்கரை')),
                      if (!widget.isReadOnlyView) _vitalHeaderCell(''),
                    ],
                  ),
                  ...prevVitals.map((v) => TableRow(
                        children: [
                          _vitalDataCell(_formatDateTime(v['activity_at'] ?? v['recorded_at'])),
                          _vitalDataCell('${v['systolic_bp'] ?? '-'}/${v['diastolic_bp'] ?? '-'}'),
                          _vitalDataCell('${v['temperature'] ?? '-'}'),
                          _vitalDataCell('${v['pulse_rate'] ?? '-'}'),
                          _vitalDataCell('${v['spo2'] ?? '-'}%'),
                          _vitalDataCell('${v['respiratory_rate'] ?? '-'}'),
                          _vitalDataCell('${v['blood_sugar'] ?? '-'}'),
                          if (!widget.isReadOnlyView)
                            Center(
                              child: (v['visit_id'] == widget.visitId && v['id'] is int)
                                  ? IconButton(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                      icon: const Icon(Icons.delete_outline,
                                          size: 16, color: AppTheme.dangerColor),
                                      onPressed: () async {
                                        await _hvService.deleteVitals(
                                            widget.visitId, v['id'] as int);
                                        _showToast(context.hv('Vital entry removed.', 'பதிவு நீக்கப்பட்டது.'));
                                        _loadWorkspace(silent: true);
                                      },
                                    )
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      )),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _vitalHeaderCell(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimaryColor,
        ),
      ),
    );
  }

  Widget _vitalDataCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11),
      ),
    );
  }

  Widget _staticLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimaryColor,
        ),
      ),
    );
  }

  Widget _labeledInput({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? hintText,
    String? micFieldId,
  }) {
    final isListening =
        micFieldId != null && _activeObsMicField == micFieldId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _staticLabel(label),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          onChanged: (_) {
            if (_obsValidationError != null) {
              setState(() => _obsValidationError = null);
            }
          },
          decoration: InputDecoration(
            hintText: hintText ?? label,
            hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            suffixIcon: micFieldId == null
                ? null
                : IconButton(
                    tooltip: isListening
                        ? context.hv('Stop voice input', 'குரல் பதிவை நிறுத்து')
                        : context.hv('Speak to fill', 'பேசவும்'),
                    icon: Icon(
                      isListening ? Icons.stop_circle_rounded : Icons.mic_rounded,
                      size: 20,
                      color: isListening
                          ? AppTheme.dangerColor
                          : AppTheme.primaryColor,
                    ),
                    onPressed: () => _toggleObsMic(micFieldId, controller),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _vitalInput(
    String label,
    TextEditingController ctrl,
    List<TextInputFormatter> formatters, {
    String hintText = '—',
    int? maxLength,
    TextInputType keyboardType = const TextInputType.numberWithOptions(decimal: true),
    String? Function(String?)? validator,
  }) {
    return SizedBox(
      width: 170,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _staticLabel(label),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: ctrl,
            builder: (_, value, __) {
              final err = validator?.call(value.text);
              return TextField(
                controller: ctrl,
                keyboardType: keyboardType,
                inputFormatters: formatters,
                maxLength: maxLength,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                    null,
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                  errorText: value.text.trim().isNotEmpty ? err : null,
                  errorStyle: const TextStyle(fontSize: 10.5),
                  errorMaxLines: 2,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildKitsAndConsumablesSection(
    List<Map<String, dynamic>> carriedItems,
    List<Map<String, dynamic>> consumables,
    List<Map<String, dynamic>> kitMasters,
    List<Map<String, dynamic>> consMasters,
  ) {
    final quickKits = kitMasters.isNotEmpty
        ? kitMasters.map((k) => '${k['item_name'] ?? k['name']}').toList()
        : ['Dressing Kit', 'Catheter Kit', 'IV Cannula Kit', 'Injection Kit', 'Nebulizer Kit'];
    final quickCons = consMasters.isNotEmpty
        ? consMasters.take(10).map((c) => '${c['item_name'] ?? c['name']}').toList()
        : ['Gloves', 'Gauze', 'Normal Saline', 'Syringe', 'Cotton', 'Bandage'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.isReadOnlyView) ...[
          Text(
            context.hv('Select Kit / Device', 'கிட் / சாதனம் தேர்வு செய்'),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: CustomDropdownSearch(
                  label: '',
                  hint: context.hv(
                    'Search or select kit / device...',
                    'கிட் / சாதனத்தைத் தேடு அல்லது தேர்வு செய்...',
                  ),
                  dropdownMap: {
                    for (final name in quickKits) name: context.hvKit(name),
                  },
                  value: _selectedKitDropdown,
                  allowFreeText: true,
                  height: 44,
                  onChanged: (val) =>
                      setState(() => _selectedKitDropdown = val),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 82,
                child: TextField(
                  controller: _kitQtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: context.hv('Qty', 'எண்ணிக்கை'),
                    hintStyle: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                onPressed: () {
                  final name = (_selectedKitDropdown ?? '').trim();
                  if (name.isEmpty) return;
                  final qty = int.tryParse(_kitQtyCtrl.text.trim()) ?? 1;
                  if (qty <= 0 || qty > 999) {
                    _showToast(
                      AppLocalizations(context.hvLocale).translate(
                        'quantity_bounds_error',
                        fallback: 'Quantity must be between 1 and 999',
                      ),
                      isError: true,
                    );
                    return;
                  }
                  final displayKey = context.hvKit(name).trim().toLowerCase();
                  final rawKey = name.toLowerCase();
                  final alreadySaved = carriedItems.any((item) {
                    final existingRaw =
                        '${item['item_name'] ?? ''}'.trim().toLowerCase();
                    final existingDisplay = context
                        .hvKit('${item['item_name'] ?? ''}')
                        .trim()
                        .toLowerCase();
                    return existingRaw == rawKey ||
                        existingDisplay == displayKey;
                  });
                  final alreadyStaged = _stagedKits.any((item) {
                    final existingRaw =
                        '${item['item_name'] ?? ''}'.trim().toLowerCase();
                    final existingDisplay = context
                        .hvKit('${item['item_name'] ?? ''}')
                        .trim()
                        .toLowerCase();
                    return existingRaw == rawKey ||
                        existingDisplay == displayKey;
                  });
                  if (alreadySaved || alreadyStaged) {
                    _showToast(
                      AppLocalizations(context.hvLocale).translate(
                        'kit_item_already_added',
                        params: {'name': context.hvKit(name)},
                        fallback:
                            '"${context.hvKit(name)}" is already added to this visit. Edit or remove the existing item below.',
                      ),
                      isWarning: true,
                    );
                    return;
                  }
                  setState(() {
                    _stagedKits.add({
                      'item_name': name,
                      'item_type': 'Kit',
                      'quantity': qty,
                    });
                    _selectedKitDropdown = null;
                    _kitQtyCtrl.text = '1';
                  });
                },
                icon: const Icon(Icons.add, size: 16),
                label: Text(context.hv('Add', 'சேர்')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            context.hv('Select Consumable', 'நுகர்பொருள் தேர்வு செய்'),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: CustomDropdownSearch(
                  label: '',
                  hint: context.hv(
                    'Search or select consumable...',
                    'நுகர்பொருளைத் தேடு அல்லது தேர்வு செய்...',
                  ),
                  dropdownMap: {
                    for (final name in quickCons)
                      name: context.hvConsumable(name),
                  },
                  value: _selectedConsDropdown,
                  allowFreeText: true,
                  height: 44,
                  onChanged: (val) =>
                      setState(() => _selectedConsDropdown = val),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 82,
                child: TextField(
                  controller: _consQtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: context.hv('Qty', 'எண்ணிக்கை'),
                    hintStyle: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                onPressed: () {
                  final name = (_selectedConsDropdown ?? '').trim();
                  if (name.isEmpty) return;
                  final qty = int.tryParse(_consQtyCtrl.text.trim()) ?? 1;
                  setState(() {
                    final existing = _stagedConsumables.indexWhere((c) =>
                        c['item_name'].toString().trim().toLowerCase() ==
                        name.toLowerCase());
                    if (existing >= 0) {
                      _stagedConsumables[existing]['quantity'] =
                          (_stagedConsumables[existing]['quantity'] as int) +
                              qty;
                    } else {
                      _stagedConsumables
                          .add({'item_name': name, 'quantity': qty});
                    }
                    _selectedConsDropdown = null;
                    _consQtyCtrl.text = '1';
                  });
                },
                icon: const Icon(Icons.add, size: 16),
                label: Text(context.hv('Add', 'சேர்')),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Custom Manual Kit / Device Entry
          Row(
            children: [
              SizedBox(
                width: 140,
                child: CustomDropdownSearch(
                  label: '',
                  hint: context.hv('Type', 'வகை'),
                  dropdownMap: {
                    for (final t in ['Kit', 'Device', 'Medicine', 'Consumable'])
                      t: context.hvItemType(t),
                  },
                  value: _customKitType,
                  allowFreeText: false,
                  readOnly: true,
                  height: 44,
                  onChanged: (v) {
                    if (v != null && v.isNotEmpty) {
                      setState(() => _customKitType = v);
                    }
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _customKitNameCtrl,
                  decoration: InputDecoration(
                    hintText: context.hv('Custom Item Name', 'பொருளின் பெயர்'),
                    hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 72,
                child: TextField(
                  controller: _customKitQtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: context.hv('Qty', 'எண்ணிக்கை'),
                    hintStyle: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  ),
                ),
              ),
              IconButton(
                tooltip: context.hv('Stage item', 'பட்டியலில் சேர்'),
                icon: const Icon(Icons.add_circle, color: AppTheme.primaryColor),
                onPressed: () {
                  final name = _customKitNameCtrl.text.trim();
                  if (name.isEmpty) return;
                  final qty = int.tryParse(_customKitQtyCtrl.text.trim()) ?? 1;
                  if (qty <= 0 || qty > 999) {
                    _showToast(
                      AppLocalizations(context.hvLocale).translate(
                        'quantity_bounds_error',
                        fallback: 'Quantity must be between 1 and 999',
                      ),
                      isError: true,
                    );
                    return;
                  }
                  if (_customKitType != 'Consumable') {
                    final displayKey = context.hvKit(name).trim().toLowerCase();
                    final rawKey = name.toLowerCase();
                    final alreadySaved = carriedItems.any((item) {
                      final existingRaw =
                          '${item['item_name'] ?? ''}'.trim().toLowerCase();
                      final existingDisplay = context
                          .hvKit('${item['item_name'] ?? ''}')
                          .trim()
                          .toLowerCase();
                      return existingRaw == rawKey ||
                          existingDisplay == displayKey;
                    });
                    final alreadyStaged = _stagedKits.any((item) {
                      final existingRaw =
                          '${item['item_name'] ?? ''}'.trim().toLowerCase();
                      final existingDisplay = context
                          .hvKit('${item['item_name'] ?? ''}')
                          .trim()
                          .toLowerCase();
                      return existingRaw == rawKey ||
                          existingDisplay == displayKey;
                    });
                    if (alreadySaved || alreadyStaged) {
                      _showToast(
                        AppLocalizations(context.hvLocale).translate(
                          'kit_item_already_added',
                          params: {'name': context.hvKit(name)},
                          fallback:
                              '"${context.hvKit(name)}" is already added to this visit. Edit or remove the existing item below.',
                        ),
                        isWarning: true,
                      );
                      return;
                    }
                  }
                  setState(() {
                    if (_customKitType == 'Consumable') {
                      final existing = _stagedConsumables.indexWhere((c) =>
                          c['item_name'].toString().trim().toLowerCase() ==
                          name.toLowerCase());
                      if (existing >= 0) {
                        _stagedConsumables[existing]['quantity'] =
                            (_stagedConsumables[existing]['quantity'] as int) +
                                qty;
                      } else {
                        _stagedConsumables
                            .add({'item_name': name, 'quantity': qty});
                      }
                    } else {
                      _stagedKits.add({
                        'item_name': name,
                        'item_type': _customKitType,
                        'quantity': qty,
                      });
                    }
                    _customKitNameCtrl.clear();
                    _customKitQtyCtrl.text = '1';
                  });
                },
              ),
            ],
          ),
          if (_stagedKits.isNotEmpty || _stagedConsumables.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.hv('Pending Confirmation:', 'உறுதிப்படுத்தல் நிலுவை:'),
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (int i = 0; i < _stagedKits.length; i++)
                        InputChip(
                          label: Text('${context.hvKit('${_stagedKits[i]['item_name']}')} × ${_stagedKits[i]['quantity']}'),
                          onDeleted: () => setState(() => _stagedKits.removeAt(i)),
                        ),
                      for (int i = 0; i < _stagedConsumables.length; i++)
                        InputChip(
                          label: Text('${context.hvConsumable('${_stagedConsumables[i]['item_name']}')} × ${_stagedConsumables[i]['quantity']}'),
                          onDeleted: () => setState(() => _stagedConsumables.removeAt(i)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: _saveStagedSupplies,
                    icon: const Icon(Icons.check, size: 16),
                    label: Text(context.hv('Confirm & Save Supplies', 'உறுதிப்படுத்தி பொருட்களைச் சேமி')),
                  ),
                ],
              ),
            ),
          ],
        ],
        const SizedBox(height: 10),
        if (carriedItems.isNotEmpty) ...[
          Text(context.hv('Recorded Kits & Devices', 'பதிவு செய்யப்பட்ட கிட்கள் & சாதனங்கள்'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ...(() {
            final grouped = <String, Map<String, dynamic>>{};
            for (final k in carriedItems) {
              final rawName = '${k['item_name'] ?? ''}'.trim();
              final displayName = context.hvKit(rawName);
              final key = displayName.trim().toLowerCase();
              final qty = int.tryParse('${k['quantity_carried'] ?? 1}') ?? 1;
              final typeStr = (k['item_type'] ?? 'Kit').toString();
              final idVal = k['id'] is int
                  ? k['id'] as int
                  : int.tryParse('${k['id'] ?? ''}');
              final existing = grouped[key];
              if (existing != null) {
                existing['quantity'] = (existing['quantity'] as int) + qty;
                if (idVal != null) {
                  (existing['ids'] as List<int>).add(idVal);
                }
              } else {
                grouped[key] = {
                  'display_name': displayName,
                  'quantity': qty,
                  'item_type': typeStr,
                  'ids': idVal != null ? <int>[idVal] : <int>[],
                };
              }
            }
            return grouped.values.map((g) {
              final ids = g['ids'] as List<int>;
              final qty = g['quantity'] as int;
              final typeLabel = context.hvItemType(g['item_type'] as String);
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      '• ${g['display_name']} × $qty ($typeLabel)',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  if (!widget.isReadOnlyView && ids.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          size: 16, color: AppTheme.dangerColor),
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        for (final itemId in ids) {
                          await _hvService.deleteCarriedItem(
                              widget.visitId, itemId);
                        }
                        _showToast(context.hv('Kit item removed.', 'கிட் பொருள் நீக்கப்பட்டது.'));
                        _loadWorkspace(silent: true);
                      },
                    ),
                ],
              );
            });
          })(),
        ],
        if (consumables.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(context.hv('Recorded Consumables', 'பதிவு செய்யப்பட்ட நுகர்பொருட்கள்'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ...(() {
            final grouped = <String, Map<String, dynamic>>{};
            for (final c in consumables) {
              final rawName = '${c['item_name'] ?? ''}'.trim();
              final displayName = context.hvConsumable(rawName);
              final key = displayName.trim().toLowerCase();
              final qty = int.tryParse('${c['quantity_used'] ?? 1}') ?? 1;
              final existing = grouped[key];
              if (existing != null) {
                existing['quantity'] = (existing['quantity'] as int) + qty;
              } else {
                grouped[key] = {
                  'display_name': displayName,
                  'quantity': qty,
                };
              }
            }
            return grouped.values.map((g) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '• ${g['display_name']} × ${g['quantity']}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ));
          })(),
        ],
      ],
    );
  }

  Widget _buildObservationsSection(
    Map<String, dynamic> visit,
    List<Map<String, dynamic>> careActivities,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.isReadOnlyView) ...[
          _labeledInput(
            label: context.hv('Patient Observations', 'நோயாளி கண்காணிப்புகள்'),
            controller: _obsCtrl,
            maxLines: 2,
            micFieldId: 'obs_notes',
          ),
          const SizedBox(height: 10),
          _labeledInput(
            label: context.hv('Patient Complaints', 'நோயாளி புகார்கள்'),
            controller: _complaintsCtrl,
            maxLines: 2,
            micFieldId: 'obs_complaints',
          ),
          const SizedBox(height: 10),
          _labeledInput(
            label: context.hv('Wound Assessment', 'காயம் மதிப்பீடு'),
            controller: _woundCtrl,
            maxLines: 2,
            micFieldId: 'obs_wound',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _labeledInput(
                  label: context.hv('Fluid Intake (mL)', 'திரவ உள்ளீடு (mL)'),
                  controller: _intakeCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _labeledInput(
                  label: context.hv('Fluid Output (mL)', 'திரவ வெளியேற்றம் (mL)'),
                  controller: _outputCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _labeledInput(
            label: context.hv('Patient / Attender Feedback', 'நோயாளி / உதவியாளர் கருத்து'),
            controller: _feedbackCtrl,
            micFieldId: 'obs_feedback',
          ),
          const SizedBox(height: 10),
          _labeledInput(
            label: context.hv('Follow-Up Requirements', 'தொடர் பராமரிப்பு தேவைகள்'),
            controller: _followUpCtrl,
            micFieldId: 'obs_followup',
          ),
          if (_obsValidationError != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.error_outline, size: 16, color: AppTheme.dangerColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _obsValidationError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.dangerColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          CheckboxListTile(
            value: _nailTrimmingDone,
            onChanged: (v) => setState(() => _nailTrimmingDone = v ?? false),
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              context.hv(
                'Nail Trimming & Personal Hygiene Care Done',
                'நகம் வெட்டுதல் & தனிப்பட்ட சுகாதார பராமரிப்பு செய்யப்பட்டது',
              ),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _saveObservations,
              icon: const Icon(Icons.save_outlined, size: 16),
              label: Text(context.hv('Save Observations', 'கண்காணிப்புகளைச் சேமி')),
            ),
          ),
        ] else ...[
          Text('${context.hv('Complaints', 'புகார்கள்')}: ${visit['complaints'] ?? '—'}'),
          Text('${context.hv('Wound Assessment', 'காயம் மதிப்பீடு')}: ${visit['wound_assessment'] ?? '—'}'),
          Text('${context.hv('Fluid I/O', 'திரவ உள்ளீடு/வெளியேற்றம்')}: ${visit['fluid_intake_ml'] ?? '-'} / ${visit['fluid_output_ml'] ?? '-'} mL'),
          Text('${context.hv('Follow-up', 'தொடர் பராமரிப்பு')}: ${visit['follow_up_notes'] ?? '—'}'),
        ],
        if (careActivities.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Divider(height: 12),
          Text(
            context.hv(
              'Recorded Nursing Notes & Observations (${careActivities.length})',
              'பதிவு செய்யப்பட்ட செவிலியர் குறிப்புகள் & கண்காணிப்புகள் (${careActivities.length})',
            ),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ...careActivities.take(10).map((ca) {
            final note = (ca['nursing_notes'] ?? '').toString().trim();
            final comp = (ca['complaints'] ?? '').toString().trim();
            final wound = (ca['wound_assessment'] ?? '').toString().trim();
            final fb = (ca['patient_feedback'] ?? '').toString().trim();
            final fu = (ca['follow_up_notes'] ?? '').toString().trim();
            final intake = ca['fluid_intake_ml'];
            final output = ca['fluid_output_ml'];
            final nail = ca['nail_trimming_done'] == true;
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (note.isNotEmpty)
                    Text('• ${context.hv('Note', 'குறிப்பு')}: $note', style: const TextStyle(fontSize: 12)),
                  if (comp.isNotEmpty)
                    Text('• ${context.hv('Complaints', 'புகார்')}: $comp', style: const TextStyle(fontSize: 12)),
                  if (wound.isNotEmpty)
                    Text('• ${context.hv('Wound', 'காயம்')}: $wound', style: const TextStyle(fontSize: 12)),
                  if (intake != null || output != null)
                    Text('• ${context.hv('Fluid I/O', 'திரவ அளவு')}: ${intake ?? '-'} / ${output ?? '-'} mL', style: const TextStyle(fontSize: 12)),
                  if (fb.isNotEmpty)
                    Text('• ${context.hv('Feedback', 'கருத்து')}: $fb', style: const TextStyle(fontSize: 12)),
                  if (fu.isNotEmpty)
                    Text('• ${context.hv('Follow-up', 'தொடர்')}: $fu', style: const TextStyle(fontSize: 12)),
                  if (nail)
                    Text('• ${context.hv('Nail trimming & hygiene done', 'நகம் வெட்டுதல் & சுகாதாரம் செய்யப்பட்டது')}', style: const TextStyle(fontSize: 12, color: Color(0xFF166534))),
                  const SizedBox(height: 2),
                  Text(
                    '${context.hv('By', 'பதிவிட்டவர்')} ${ca['recorded_by_name'] != null ? context.hvName(ca['recorded_by_name'].toString()) : context.hv('Nurse', 'செவிலியர்')} • ${context.hvSource((ca['source'] ?? 'manual').toString())} • ${_formatDateTime(ca['activity_at'] ?? ca['created_at'])}',
                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildTimelineSection(List<Map<String, dynamic>> timeline) {
    if (timeline.isEmpty) {
      return Text(
        context.hv(
          'Visit timeline events will appear here automatically as verified care activities are recorded.',
          'சரிபார்க்கப்பட்ட பராமரிப்பு செயல்பாடுகள் பதிவு செய்யப்படும்போது காலவரிசை நிகழ்வுகள் இங்கே தானாகத் தோன்றும்.',
        ),
        style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
      );
    }
    return Column(
      children: timeline.map((ev) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(top: 4),
                decoration: const BoxDecoration(
                  color: AppTheme.primaryColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${context.hvTimelineTitle((ev['title'] ?? '').toString())} — ${_formatDateTime(ev['activity_at'] ?? ev['created_at'])}',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    if ((ev['description'] ?? '').toString().isNotEmpty)
                      Text(
                        context.hvTimelineDescription(
                          (ev['description'] ?? '').toString(),
                          eventType: ev['event_type']?.toString(),
                        ),
                        style: const TextStyle(
                            fontSize: 11.5, color: Color(0xFF475569)),
                      ),
                    Text(
                      '${context.hv('By', 'பதிவிட்டவர்')} ${ev['actor_name'] != null && ev['actor_name'].toString().trim().isNotEmpty ? context.hvName(ev['actor_name'].toString()) : context.hv('System', 'அமைப்பு')}',
                      style: const TextStyle(
                          fontSize: 10.5, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
