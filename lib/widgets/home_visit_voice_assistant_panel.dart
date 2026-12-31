import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/home_visit_sync_queue_service.dart';
import '../services/home_visit_workspace_service.dart';
import '../services/live_speech_service.dart';
import '../utils/app_theme.dart';
import '../utils/home_visit_i18n.dart';
import 'custom_dropdown_search.dart';

/// Centralized, persistent Voice Assistant panel for the single-page Home Visit
/// Execution screen. Reuses LiveSpeechService (English / Tamil / Tanglish).
/// Never silently confirms clinical entries — always presents an editable
/// verification card before writing to structured database tables.
class HomeVisitVoiceAssistantPanel extends StatefulWidget {
  final int visitId;
  final bool isReadOnly;
  final List<Map<String, dynamic>> prescribedMedicines;
  final List<Map<String, dynamic>> catalogMedicines;
  final List<Map<String, dynamic>> medicationScheduleRows;
  final VoidCallback onEntriesConfirmed;
  final void Function(Map<String, dynamic> extracted)? onExtracted;
  final void Function(String message)? onToast;

  const HomeVisitVoiceAssistantPanel({
    super.key,
    required this.visitId,
    this.isReadOnly = false,
    required this.prescribedMedicines,
    this.catalogMedicines = const [],
    this.medicationScheduleRows = const [],
    required this.onEntriesConfirmed,
    this.onExtracted,
    this.onToast,
  });

  @override
  State<HomeVisitVoiceAssistantPanel> createState() =>
      _HomeVisitVoiceAssistantPanelState();
}

class _HomeVisitVoiceAssistantPanelState
    extends State<HomeVisitVoiceAssistantPanel>
    with SingleTickerProviderStateMixin {
  final LiveSpeechService _speech = LiveSpeechService();
  final HomeVisitWorkspaceService _api = HomeVisitWorkspaceService();
  final TextEditingController _transcriptCtrl = TextEditingController();

  late AnimationController _pulseCtrl;
  bool _isListening = false;
  bool _isParsing = false;
  bool _isConfirming = false;
  bool _consentConfirmed = false;
  String _selectedLang = 'en-IN';
  String _modeLabel = 'Mixed (EN/TA)';
  String _baseTranscript = '';
  bool? _lastAppIsTamil;
  String? _statusText;
  String? _errorText;
  int? _activeDraftId;
  String? _parserSource;
  Map<String, dynamic>? _extracted;
  DateTime _recordedActivityTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _speech.initialize();
    _restoreLocalDraft();
  }

  Future<void> _restoreLocalDraft() async {
    final draft =
        await HomeVisitSyncQueueService.instance.loadDraft(widget.visitId);
    if (draft != null && mounted) {
      setState(() {
        if ((draft['transcript'] ?? '').toString().isNotEmpty) {
          _transcriptCtrl.text = draft['transcript'].toString();
        }
        _consentConfirmed = draft['consent_confirmed'] == true;
        if (draft['extracted'] is Map) {
          _extracted = Map<String, dynamic>.from(draft['extracted']);
          _activeDraftId = draft['draft_id'] is int ? draft['draft_id'] : null;
        }
      });
    }
  }

  Future<void> _autoSaveLocalDraft() async {
    await HomeVisitSyncQueueService.instance.saveDraft(widget.visitId, {
      'transcript': _transcriptCtrl.text,
      'consent_confirmed': _consentConfirmed,
      'draft_id': _activeDraftId,
      'extracted': _extracted,
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isTa = context.hvIsTamil;
    if (_lastAppIsTamil != isTa) {
      _lastAppIsTamil = isTa;
      if (isTa) {
        _selectedLang = 'ta-IN';
        _modeLabel = 'தமிழ்';
      } else {
        _selectedLang = 'en-IN';
        _modeLabel = 'Mixed (EN/TA)';
      }
      LiveSpeechService.preferredLang = _selectedLang;
      if (!_isListening && !_isParsing && _extracted == null) {
        _statusText = null;
      }
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _transcriptCtrl.dispose();
    _speech.stopListening();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (widget.isReadOnly) return;
    if (_isListening) {
      await _speech.stopListening();
      if (mounted) {
        setState(() {
          _isListening = false;
          _statusText = context.hv(
            'Recording paused — tap Analyze to extract fields',
            'பதிவு நிறுத்தப்பட்டது — விவரங்களைப் பிரித்தெடுக்க "வகைப்படுத்தி சரிபார்" தட்டவும்',
          );
        });
      }
      await _autoSaveLocalDraft();
      return;
    }

    setState(() {
      _errorText = null;
      _baseTranscript = _transcriptCtrl.text.trim();
      _statusText = context.hv(
        'Listening... speak naturally in English, Tamil, or mixed.',
        'கேட்கிறது... தமிழ், ஆங்கிலம் அல்லது கலந்து இயல்பாகப் பேசுங்கள்.',
      );
      _recordedActivityTime = DateTime.now();
    });

    final ok = await _speech.startListening(
      lang: _selectedLang,
      onResult: (text) {
        if (!mounted || text.trim().isEmpty) return;
        final combined = _baseTranscript.isEmpty
            ? text.trim()
            : '$_baseTranscript ${text.trim()}'.trim();
        setState(() => _transcriptCtrl.text = combined);
        _autoSaveLocalDraft();
      },
      onStatus: (status) {
        if (!mounted) return;
        setState(() {
          if (status == 'listening') {
            _isListening = true;
          } else if (status == 'notListening' || status == 'done') {
            _isListening = false;
            _statusText = context.hv('Recording stopped', 'பதிவு நிறுத்தப்பட்டது');
          }
        });
      },
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _isListening = false;
          _errorText = err;
          _statusText = null;
        });
      },
    );

    if (mounted) {
      setState(() {
        _isListening = ok;
        if (!ok && _errorText == null) {
          _errorText = context.hv(
            'Microphone unavailable or permission denied.',
            'மைக்ரோஃபோன் கிடைக்கவில்லை அல்லது அனுமதி மறுக்கப்பட்டது.',
          );
        }
      });
    }
  }

  Future<void> _analyzeTranscript() async {
    final text = _transcriptCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _errorText = context.hv(
            'Speak or type a clinical note first.',
            'முதலில் மருத்துவக் குறிப்பைப் பேசவும் அல்லது தட்டச்சு செய்யவும்.',
          ));
      return;
    }
    if (_isListening) {
      await _speech.stopListening();
      setState(() => _isListening = false);
    }

    setState(() {
      _isParsing = true;
      _errorText = null;
      _statusText = context.hv(
        'Categorizing clinical note into structured fields...',
        'மருத்துவக் குறிப்பைப் பிரித்தெடுத்து வகைப்படுத்துகிறது...',
      );
    });

    try {
      final res = await _api.parseAndSaveVoiceDraft(
        widget.visitId,
        transcript: text,
        language: _selectedLang,
        consentConfirmed: _consentConfirmed,
        activityAt: _recordedActivityTime.toUtc().toIso8601String(),
        clientEventId: HomeVisitSyncQueueService.instance
            .generateEventId(widget.visitId, 'voice_draft'),
      );
      if (!mounted) return;
      final draft = res['data'] is Map ? Map<String, dynamic>.from(res['data']) : null;
      final extracted = res['extracted'] is Map
          ? Map<String, dynamic>.from(res['extracted'])
          : (draft?['extracted_json'] is Map
              ? Map<String, dynamic>.from(draft!['extracted_json'])
              : <String, dynamic>{});

      final normalized = (extracted['normalized_transcript'] ?? '').toString().trim();
      setState(() {
        _isParsing = false;
        _activeDraftId = draft?['id'] is int ? draft!['id'] : null;
        _parserSource = (res['source'] ?? 'rule_based').toString();
        _extracted = extracted;
        if (normalized.isNotEmpty) {
          _transcriptCtrl.text = normalized;
          _baseTranscript = normalized;
        }
        _statusText = context.hv(
          'Categorized into matching fields below — review and save.',
          'கீழே உள்ள தொடர்புடைய புலங்களில் வகைப்படுத்தப்பட்டது — சரிபார்த்து சேமிக்கவும்.',
        );
      });
      widget.onExtracted?.call(extracted);
      await _autoSaveLocalDraft();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isParsing = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
        _statusText = context.hv(
          'Saved locally as offline draft',
          'ஆஃப்லைன் வரைவாகச் சேமிக்கப்பட்டது',
        );
      });
      await _autoSaveLocalDraft();
    }
  }

  bool _hasMissingMedReasons(Map<String, dynamic> data) {
    final meds = data['medications'];
    if (meds is! List) return false;
    for (final m in meds) {
      if (m is Map) {
        final st = (m['status'] ?? '').toString();
        final reason = (m['reason'] ?? '').toString().trim();
        if (['Refused', 'Missed', 'Postponed'].contains(st) && reason.isEmpty) {
          return true;
        }
      }
    }
    return false;
  }

  Future<void> _confirmExtracted() async {
    final data = _extracted;
    if (data == null) return;

    if (_hasMissingMedReasons(data)) {
      setState(() {
        _errorText = context.hv(
          'Please provide a reason for every Refused, Missed, or Postponed medication before confirming.',
          'மறுக்கப்பட்ட, தவறவிடப்பட்ட அல்லது ஒத்திவைக்கப்பட்ட ஒவ்வொரு மருந்திற்கும் காரணத்தை உள்ளிடவும்.',
        );
      });
      return;
    }

    setState(() {
      _isConfirming = true;
      _errorText = null;
    });

    try {
      await _api.confirmVoiceDraft(
        widget.visitId,
        draftId: _activeDraftId,
        verifiedData: data,
        activityAt: _recordedActivityTime.toUtc().toIso8601String(),
      );
      await HomeVisitSyncQueueService.instance.clearDraft(widget.visitId);
      if (!mounted) return;
      setState(() {
        _isConfirming = false;
        _extracted = null;
        _activeDraftId = null;
        _baseTranscript = '';
        _transcriptCtrl.clear();
        _statusText = context.hv(
          'Confirmed and saved to visit record!',
          'உறுதிப்படுத்தப்பட்டு வருகைப் பதிவில் சேமிக்கப்பட்டது!',
        );
      });
      widget.onToast?.call(
        context.hv(
          'Voice entries verified & saved.',
          'குரல் பதிவுகள் சரிபார்க்கப்பட்டு சேமிக்கப்பட்டன.',
        ),
      );
      widget.onEntriesConfirmed();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isConfirming = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _discardDraft() {
    HomeVisitSyncQueueService.instance.clearDraft(widget.visitId);
    setState(() {
      _extracted = null;
      _activeDraftId = null;
      _baseTranscript = '';
      _transcriptCtrl.clear();
      _errorText = null;
      _statusText = _isListening
          ? context.hv(
              'Draft cleared — listening for new speech...',
              'வரைவு அழிக்கப்பட்டது — புதிய பேச்சைக் கேட்கிறது...',
            )
          : context.hv('Draft cleared', 'வரைவு அழிக்கப்பட்டது');
    });
    if (_isListening) {
      _speech.clearTranscript();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 700;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20),
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF0F9FF), Color(0xFFFFFFFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isListening
              ? AppTheme.dangerColor
              : AppTheme.primaryColor.withValues(alpha: 0.35),
          width: _isListening ? 2 : 1.2,
        ),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              ScaleTransition(
                scale: _isListening
                    ? Tween<double>(begin: 1.0, end: 1.14).animate(_pulseCtrl)
                    : const AlwaysStoppedAnimation(1.0),
                child: InkWell(
                  onTap: widget.isReadOnly ? null : _toggleMic,
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _isListening
                          ? AppTheme.dangerColor
                          : AppTheme.primaryColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (_isListening
                                  ? AppTheme.dangerColor
                                  : AppTheme.primaryColor)
                              .withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(
                      _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            context.hv(
                              'Central Voice Assistant',
                              'மைய குரல் உதவியாளர்',
                            ),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _isListening
                                ? const Color(0xFFFEE2E2)
                                : const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _isListening
                                ? context.hv('LIVE REC', 'நேரலை பதிவு')
                                : context.hv('TAMIL • EN', 'தமிழ் • EN'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: _isListening
                                  ? AppTheme.dangerColor
                                  : AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _statusText ??
                          context.hv(
                            'Speak vitals, medicines, kits, consumables, wound notes & feedback in one recording.',
                            'உயிர் அறிகுறிகள், மருந்துகள், கிட், நுகர்பொருட்கள், காயக் குறிப்பு மற்றும் கருத்தை ஒரே பதிவில் பேசவும்.',
                          ),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (!widget.isReadOnly) ...[
            const SizedBox(height: 12),
            // Language selector
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildLangChip('Mixed (EN/TA)', 'en-IN'),
                _buildLangChip('English', 'en-IN'),
                _buildLangChip('தமிழ்', 'ta-IN'),
              ],
            ),

            const SizedBox(height: 10),
            // Live Transcript Preview (editable)
            TextField(
              controller: _transcriptCtrl,
              maxLines: 3,
              minLines: 2,
              onChanged: (_) => _autoSaveLocalDraft(),
              decoration: InputDecoration(
                hintText: context.hv(
                  'Example: "Patient BP 120/80, temp 99, pulse 82. Morning paracetamol given. One dressing kit and two pairs of gloves used. Condition stable."',
                  'எடுத்துக்காட்டு: "நோயாளி BP 120/80, காய்ச்சல் 99, நாடி 82. காலை பாராசிட்டமால் கொடுக்கப்பட்டது. ஒரு டிரெஸ்ஸிங் கிட் மற்றும் இரண்டு ஜோடி கையுறை பயன்படுத்தப்பட்டது. நிலைமை சீராக உள்ளது."',
                ),
                hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
              ),
              style: const TextStyle(fontSize: 13),
            ),

            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        size: 16, color: AppTheme.dangerColor),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _errorText!,
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.dangerColor),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: _isParsing ? null : _toggleMic,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isListening
                        ? AppTheme.dangerColor
                        : AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: Icon(_isListening ? Icons.stop : Icons.mic, size: 17),
                  label: Text(_isListening
                      ? context.hv('Stop Recording', 'பதிவை நிறுத்து')
                      : context.hv('Start Voice', 'குரல் பதிவு தொடங்கு')),
                ),
                ElevatedButton.icon(
                  onPressed: _isParsing ? null : _analyzeTranscript,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: _isParsing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.auto_awesome, size: 16),
                  label: Text(_isParsing
                      ? context.hv('Analyzing...', 'ஆய்வு செய்கிறது...')
                      : context.hv('Categorize & Review', 'வகைப்படுத்தி சரிபார்')),
                ),
                if (_transcriptCtrl.text.isNotEmpty || _extracted != null)
                  TextButton.icon(
                    onPressed: _discardDraft,
                    icon: const Icon(Icons.clear, size: 16),
                    label: Text(context.hv('Clear Draft', 'வரைவை அழி')),
                  ),
                Text(
                  '${context.hv('Activity', 'செயல்பாடு')}: ${DateFormat('hh:mm a').format(_recordedActivityTime)}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ],

          // Editable Verification Review Card
          if (_extracted != null) ...[
            const SizedBox(height: 14),
            _buildReviewCard(_extracted!),
          ],
        ],
      ),
    );
  }

  Widget _buildLangChip(String label, String langCode) {
    final selected = _modeLabel == label;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppTheme.primaryColor,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.textPrimaryColor,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(
        color: selected ? AppTheme.primaryColor : const Color(0xFFCBD5E1),
      ),
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() {
        _modeLabel = label;
        _selectedLang = langCode;
        LiveSpeechService.preferredLang = langCode;
      }),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> data) {
    final vitals = data['vitals'] is Map
        ? Map<String, dynamic>.from(data['vitals'])
        : <String, dynamic>{};
    final flags = data['vitals_safety_flags'] is List
        ? List<Map<String, dynamic>>.from(
            (data['vitals_safety_flags'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final meds = data['medications'] is List
        ? data['medications'] as List
        : <dynamic>[];
    final kits =
        data['kits'] is List ? data['kits'] as List : <dynamic>[];
    final cons = data['consumables'] is List
        ? data['consumables'] as List
        : <dynamic>[];
    final procs = data['procedures'] is List
        ? data['procedures'] as List
        : <dynamic>[];
    final ambiguities = data['ambiguities'] is List
        ? data['ambiguities'] as List
        : <dynamic>[];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_rounded,
                  color: Color(0xFF0D9488), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.hv(
                    'Verify Extracted Data Before Saving',
                    'சேமிக்கும் முன் பிரித்தெடுக்கப்பட்ட விவரங்களைச் சரிபார்க்கவும்',
                  ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
              if (_parserSource != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _parserSource == 'gemini_hybrid'
                        ? context.hv('AI Hybrid', 'AI கலப்பு')
                        : context.hv('Smart Rule', 'தானியங்கி விதி'),
                    style: const TextStyle(
                        fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),

          if (ambiguities.isNotEmpty || flags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFCD34D)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final f in flags)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          Icon(
                            Icons.health_and_safety_rounded,
                            size: 14,
                            color: f['severity'] == 'critical'
                                ? AppTheme.dangerColor
                                : const Color(0xFFD97706),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${context.hv('Alert', 'எச்சரிக்கை')}: ${_localizeAlertMessage(context, (f['message'] ?? '').toString())}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: f['severity'] == 'critical'
                                    ? AppTheme.dangerColor
                                    : const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final a in ambiguities)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '⚠ ${_localizeAlertMessage(context, (a is Map ? a['message'] : a).toString())}',
                        style: const TextStyle(
                            fontSize: 11.5, color: Color(0xFF92400E)),
                      ),
                    ),
                ],
              ),
            ),
          ],

          if (vitals.isNotEmpty) ...[
            const SizedBox(height: 12),
            _reviewSectionTitle(context.hv('1. Vitals', '1. உயிர் அறிகுறிகள்'), Icons.monitor_heart_outlined),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (vitals['systolic_bp'] != null || vitals['diastolic_bp'] != null)
                  _dataChip('${context.hv('BP', 'இரத்த அழுத்தம்')}: ${vitals['systolic_bp'] ?? '-'}/${vitals['diastolic_bp'] ?? '-'} mmHg'),
                if (vitals['temperature'] != null)
                  _dataChip('${context.hv('Temp', 'வெப்பநிலை')}: ${vitals['temperature']} ${vitals['temperature_unit'] ?? '°F'}'),
                if (vitals['pulse'] != null)
                  _dataChip('${context.hv('Pulse', 'நாடித் துடிப்பு')}: ${vitals['pulse']} bpm'),
                if (vitals['spo2'] != null)
                  _dataChip('${context.hv('SpO2', 'ஆக்சிஜன்')}: ${vitals['spo2']}%'),
                if (vitals['respiratory_rate'] != null)
                  _dataChip('${context.hv('RR', 'சுவாச விகிதம்')}: ${vitals['respiratory_rate']} /min'),
                if (vitals['blood_sugar'] != null)
                  _dataChip('${context.hv('Sugar', 'சர்க்கரை')}: ${vitals['blood_sugar']} mg/dL'),
                if (vitals['weight'] != null)
                  _dataChip('${context.hv('Weight', 'எடை')}: ${vitals['weight']} kg'),
                if (vitals['height'] != null)
                  _dataChip('${context.hv('Height', 'உயரம்')}: ${vitals['height']} cm'),
                if (vitals['pain_score'] != null)
                  _dataChip('${context.hv('Pain', 'வலி')}: ${vitals['pain_score']}/10'),
              ],
            ),
          ],

          if (meds.isNotEmpty) ...[
            const SizedBox(height: 12),
            _reviewSectionTitle(
                context.hv(
                  '2. Medications (verify identity & slot)',
                  '2. மருந்துகள் (பெயர் & வேளையைச் சரிபார்க்கவும்)',
                ),
                Icons.medication_outlined),
            for (int i = 0; i < meds.length; i++)
              _buildMedReviewRow(meds[i] as Map<String, dynamic>, i),
          ],

          if (kits.isNotEmpty) ...[
            const SizedBox(height: 12),
            _reviewSectionTitle(context.hv('3. Kits Used', '3. பயன்படுத்தப்பட்ட கிட்கள்'), Icons.medical_services_outlined),
            for (int i = 0; i < kits.length; i++)
              _buildQtyRow(kits, i, unitDefault: 'kit'),
          ],

          if (cons.isNotEmpty) ...[
            const SizedBox(height: 12),
            _reviewSectionTitle(context.hv('4. Consumables Used', '4. பயன்படுத்தப்பட்ட நுகர்பொருட்கள்'), Icons.inventory_2_outlined),
            for (int i = 0; i < cons.length; i++)
              _buildQtyRow(cons, i, unitDefault: 'units'),
          ],

          if (procs.isNotEmpty) ...[
            const SizedBox(height: 12),
            _reviewSectionTitle(context.hv('5. Procedures', '5. சிகிச்சைகள்'), Icons.healing_outlined),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (int i = 0; i < procs.length; i++)
                  InputChip(
                    label: Text(
                      (procs[i]['procedure_name'] ?? '').toString(),
                      style: const TextStyle(fontSize: 12),
                    ),
                    onDeleted: () => setState(() => procs.removeAt(i)),
                  ),
              ],
            ),
          ],

          ..._buildNotePreview(context.hv('6. Observations', '6. கண்காணிப்புகள்'), data['observations']),
          ..._buildNotePreview(context.hv('7. Complaints', '7. புகார்கள்'), data['complaints']),
          ..._buildNotePreview(context.hv('8. Wound Assessment', '8. காயம் மதிப்பீடு'), data['wound_assessment']),
          if (data['fluid_io'] is Map &&
              (data['fluid_io']['intake_ml'] != null ||
                  data['fluid_io']['output_ml'] != null ||
                  data['fluid_io']['urine_frequency'] != null ||
                  (data['fluid_io']['notes'] is List &&
                      (data['fluid_io']['notes'] as List).isNotEmpty))) ...[
            const SizedBox(height: 10),
            _reviewSectionTitle(context.hv('9. Fluid Intake / Output', '9. திரவ உள்ளீடு / வெளியேற்றம்'), Icons.water_drop_outlined),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (data['fluid_io']['intake_ml'] != null)
                  _dataChip('${context.hv('Intake', 'உள்ளீடு')}: ${data['fluid_io']['intake_ml']} mL'),
                if (data['fluid_io']['output_ml'] != null)
                  _dataChip('${context.hv('Output', 'வெளியேற்றம்')}: ${data['fluid_io']['output_ml']} mL'),
                if (data['fluid_io']['urine_frequency'] != null)
                  _dataChip(
                    '${context.hv('Urine Output Frequency', 'சிறுநீர் தடவைகள்')}: ${data['fluid_io']['urine_frequency']} ${context.hv('times', 'முறை')}',
                  ),
              ],
            ),
            if (data['fluid_io']['notes'] is List &&
                (data['fluid_io']['notes'] as List).isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                (data['fluid_io']['notes'] as List)
                    .map((e) => e.toString())
                    .where((e) => e.trim().isNotEmpty)
                    .join(' • '),
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ],
          ],
          if ((data['feedback'] ?? '').toString().trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            _reviewSectionTitle(context.hv('10. Patient Feedback', '10. நோயாளி கருத்து'), Icons.sentiment_satisfied_outlined),
            Text(data['feedback'].toString(), style: const TextStyle(fontSize: 12.5)),
          ],
          ..._buildNotePreview(context.hv('11. Follow-up', '11. தொடர் பராமரிப்பு'), data['follow_up']),
          ..._buildNotePreview(context.hv('12. Completion Notes', '12. நிறைவு குறிப்புகள்'), data['completion_notes']),

          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isConfirming ? null : _discardDraft,
                  child: Text(context.hv('Discard', 'நிராகரி')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _isConfirming ? null : _confirmExtracted,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: _isConfirming
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(
                    _isConfirming
                        ? context.hv('Saving...', 'சேமிக்கிறது...')
                        : context.hv(
                            'Confirm & Save Verified Entries',
                            'சரிபார்த்த பதிவுகளை உறுதிப்படுத்தி சேமி',
                          ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Set<String> _getAlreadyAdministeredSlots(dynamic medId, String medName) {
    final given = <String>{};
    final nameLower = medName.trim().toLowerCase();
    for (final row in widget.medicationScheduleRows) {
      final rowId = row['medicine_id'];
      final rowName = (row['medicine_name'] ?? '').toString().trim().toLowerCase();
      final matches = (medId != null && rowId != null && rowId.toString() == medId.toString()) ||
          (nameLower.isNotEmpty && rowName == nameLower);
      if (!matches) continue;
      final slots = row['slots'];
      if (slots is Map) {
        for (final entry in slots.entries) {
          final slotKey = entry.key.toString();
          final slotVal = entry.value;
          if (slotVal is Map) {
            final st = (slotVal['status'] ?? '').toString().trim().toLowerCase();
            if (st == 'administered') {
              given.add(slotKey);
            }
          }
        }
      }
    }
    return given;
  }

  Widget _buildMedReviewRow(Map<String, dynamic> m, int idx) {
    // Auto-select the prescribed tablet when there is only one prescribed medicine
    if (widget.prescribedMedicines.length == 1) {
      final onlyRx = widget.prescribedMedicines.first;
      final onlyId = onlyRx['id'];
      final onlyName = (onlyRx['medicine_name'] ?? '').toString();
      if (onlyId != null && m['medicine_id']?.toString() != onlyId.toString()) {
        m['medicine_id'] = onlyId;
        m['medicine_name'] = onlyName;
        m['dosage'] = onlyRx['dosage'] ?? '';
        m['matched_prescription'] = true;
        m['needs_verification'] = false;
      }
    }
    final status = (m['status'] ?? 'Pending').toString();
    final needsReason = ['Refused', 'Missed', 'Postponed'].contains(status);
    final selectedId = m['medicine_id'] is int
        ? m['medicine_id'] as int
        : int.tryParse((m['medicine_id'] ?? '').toString());
    final isSingleRx = widget.prescribedMedicines.length == 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: m['needs_verification'] == true
            ? const Color(0xFFFFFBEB)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: m['needs_verification'] == true
              ? const Color(0xFFFCD34D)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Builder(builder: (_) {
                  final medMap = <String, String>{};
                  for (final rx in widget.prescribedMedicines) {
                    if (rx['id'] != null) {
                      final rxName = (rx['medicine_name'] ?? '').toString();
                      final rxDosage = (rx['dosage'] ?? '').toString().trim();
                      final displayRx = context.hvMedicine(rxName);
                      medMap['rx_${rx['id']}'] =
                          '$displayRx${rxDosage.isNotEmpty && !displayRx.toLowerCase().contains(rxDosage.toLowerCase()) ? ' $rxDosage' : ''} [Rx]'.trim();
                    }
                  }
                  final curName = (m['medicine_name'] ?? '').toString().trim();
                  String? curValue;
                  if (selectedId != null &&
                      widget.prescribedMedicines.any((rx) => rx['id'] == selectedId)) {
                    curValue = 'rx_$selectedId';
                  } else if (curName.isNotEmpty) {
                    final matchedRx = widget.prescribedMedicines.where(
                      (rx) =>
                          (rx['medicine_name'] ?? '').toString().trim().toLowerCase() ==
                          curName.toLowerCase(),
                    );
                    if (matchedRx.isNotEmpty && matchedRx.first['id'] != null) {
                      curValue = 'rx_${matchedRx.first['id']}';
                    }
                  }
                  if (widget.prescribedMedicines.isEmpty) {
                    return Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Text(
                        context.hv(
                          'No prescribed tablets for this patient',
                          'இந்த நோயாளிக்கு பரிந்துரைக்கப்பட்ட மாத்திரைகள் இல்லை',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    );
                  }
                  if (isSingleRx) {
                    final onlyRx = widget.prescribedMedicines.first;
                    final rxName = (onlyRx['medicine_name'] ?? '').toString();
                    final rxDosage = (onlyRx['dosage'] ?? '').toString().trim();
                    final displayRx = context.hvMedicine(rxName);
                    final labelText =
                        '$displayRx${rxDosage.isNotEmpty && !displayRx.toLowerCase().contains(rxDosage.toLowerCase()) ? ' $rxDosage' : ''} [Rx]';
                    return Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.medication_rounded,
                              size: 16, color: Color(0xFF15803D)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              labelText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return CustomDropdownSearch(
                    label: '',
                    hint: context.hv(
                      'Select Prescribed Tablet',
                      'பரிந்துரைக்கப்பட்ட மாத்திரையைத் தேர்வு செய்',
                    ),
                    dropdownMap: medMap,
                    value: curValue,
                    allowFreeText: false,
                    readOnly: true,
                    height: 44,
                    onChanged: (rawVal) {
                      final val = (rawVal ?? '').trim();
                      if (!val.startsWith('rx_')) return;
                      final id = int.tryParse(val.substring(3));
                      final match = widget.prescribedMedicines.firstWhere(
                        (rx) => rx['id'] == id,
                        orElse: () => {},
                      );
                      final newName = (match['medicine_name'] ?? '').toString();
                      final given = _getAlreadyAdministeredSlots(id, newName);
                      final available = ['Morning', 'Afternoon', 'Evening', 'Night']
                          .where((s) => !given.contains(s))
                          .toList();
                      setState(() {
                        m['medicine_id'] = id;
                        m['medicine_name'] = newName;
                        m['dosage'] = match['dosage'] ?? '';
                        m['needs_verification'] = id == null;
                        if (given.contains(m['slot_label']) && available.isNotEmpty) {
                          m['slot_label'] = available.first;
                        }
                      });
                    },
                  );
                }),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: Colors.grey),
                onPressed: () => setState(
                    () => (_extracted!['medications'] as List).removeAt(idx)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Builder(builder: (_) {
                  final medNameStr = (m['medicine_name'] ?? '').toString();
                  final givenSlots = _getAlreadyAdministeredSlots(selectedId, medNameStr);
                  final availableSlots = ['Morning', 'Afternoon', 'Evening', 'Night']
                      .where((s) => !givenSlots.contains(s))
                      .toList();
                  if (availableSlots.isEmpty) {
                    return Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: Text(
                        context.hv(
                          'All slots given today',
                          'இன்று அனைத்தும் கொடுக்கப்பட்டது',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF166534),
                        ),
                      ),
                    );
                  }
                  final curSlot = (m['slot_label'] ?? '').toString();
                  final selectedSlot = availableSlots.contains(curSlot)
                      ? curSlot
                      : availableSlots.first;
                  if (selectedSlot != curSlot) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && m['slot_label'] != selectedSlot) {
                        setState(() => m['slot_label'] = selectedSlot);
                      }
                    });
                  }
                  return CustomDropdownSearch(
                    label: '',
                    hint: context.hv('Time Slot', 'வேளை'),
                    dropdownMap: {
                      for (final s in availableSlots) s: context.hvSlot(s),
                    },
                    value: selectedSlot,
                    allowFreeText: false,
                    readOnly: true,
                    height: 44,
                    onChanged: (v) {
                      if (v != null && v.isNotEmpty) {
                        setState(() => m['slot_label'] = v);
                      }
                    },
                  );
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CustomDropdownSearch(
                  label: '',
                  hint: context.hv('Status', 'நிலை'),
                  dropdownMap: {
                    for (final s in [
                      'Administered',
                      'Pending',
                      'Refused',
                      'Missed',
                      'Postponed',
                      'Not Applicable',
                    ])
                      s: context.hvMedStatus(s),
                  },
                  value: [
                    'Administered',
                    'Pending',
                    'Refused',
                    'Missed',
                    'Postponed',
                    'Not Applicable',
                  ].contains(status)
                      ? status
                      : 'Pending',
                  allowFreeText: false,
                  readOnly: true,
                  height: 44,
                  onChanged: (v) {
                    if (v != null && v.isNotEmpty) {
                      setState(() => m['status'] = v);
                    }
                  },
                ),
              ),
            ],
          ),
          if (needsReason) ...[
            const SizedBox(height: 8),
            Text(
              context.hv('Reason (required)', 'காரணம் (கட்டாயம்)'),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimaryColor),
            ),
            const SizedBox(height: 4),
            TextFormField(
              initialValue: (m['reason'] ?? '').toString(),
              onChanged: (v) => m['reason'] = v,
              decoration: InputDecoration(
                hintText: context.hv('Enter reason...', 'காரணத்தை உள்ளிடவும்...'),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              ),
            ),
          ],
          if (m['ambiguity_note'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                m['ambiguity_note'].toString(),
                style:
                    const TextStyle(fontSize: 11, color: Color(0xFF92400E)),
              ),
            ),
        ],
      ),
    );
  }

  String _localizeAlertMessage(BuildContext context, String msg) {
    final lower = msg.toLowerCase();
    final sysOnly = RegExp(r'only systolic bp \((\d+)\)', caseSensitive: false).firstMatch(msg);
    if (sysOnly != null) {
      return context.hv(
        msg,
        'மேல் இரத்த அழுத்தம் (${sysOnly.group(1)}) மட்டும் சொல்லப்பட்டது — முழுமையாக்க கீழ் இரத்த அழுத்தத்தை (Diastolic BP) உள்ளிடவும்.',
      );
    }
    if (lower.startsWith('low spo2')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^Low SpO2', caseSensitive: false), 'குறைந்த ஆக்சிஜன் (SpO2)'));
    }
    if (lower.startsWith('low systolic bp')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^Low systolic BP', caseSensitive: false), 'குறைந்த மேல் இரத்த அழுத்தம்'));
    }
    if (lower.startsWith('severely elevated systolic bp')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^Severely elevated systolic BP', caseSensitive: false), 'மிக அதிக மேல் இரத்த அழுத்தம்'));
    }
    if (lower.startsWith('elevated systolic bp')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^Elevated systolic BP', caseSensitive: false), 'அதிக மேல் இரத்த அழுத்தம்'));
    }
    if (lower.startsWith('low diastolic bp')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^Low diastolic BP', caseSensitive: false), 'குறைந்த கீழ் இரத்த அழுத்தம்'));
    }
    if (lower.startsWith('severely elevated diastolic bp')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^Severely elevated diastolic BP', caseSensitive: false), 'மிக அதிக கீழ் இரத்த அழுத்தம்'));
    }
    if (lower.startsWith('elevated diastolic bp')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^Elevated diastolic BP', caseSensitive: false), 'அதிக கீழ் இரத்த அழுத்தம்'));
    }
    if (lower.startsWith('high temperature') || lower.startsWith('elevated temperature') || lower.startsWith('fever')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^(High temperature|Elevated temperature|Fever)', caseSensitive: false), 'அதிக வெப்பநிலை'));
    }
    if (lower.startsWith('low temperature')) {
      return context.hv(msg, msg.replaceFirst(RegExp(r'^Low temperature', caseSensitive: false), 'குறைந்த வெப்பநிலை'));
    }
    return msg;
  }

  String _localizeUnit(BuildContext context, String unit) {
    switch (unit.trim().toLowerCase()) {
      case 'kit':
        return context.hv('kit', 'கிட்');
      case 'units':
      case 'unit':
        return context.hv(unit, 'எண்ணிக்கை');
      case 'pairs':
      case 'pair':
        return context.hv(unit, 'ஜோடி');
      default:
        return unit;
    }
  }

  Widget _buildQtyRow(List items, int idx, {required String unitDefault}) {
    final item = items[idx] as Map<String, dynamic>;
    final qty = item['quantity'] is int ? item['quantity'] as int : 1;
    final displayName = context.hvKit('${item['item_name'] ?? ''}');
    final displayUnit = _localizeUnit(context, '${item['unit'] ?? unitDefault}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$displayName ($displayUnit)',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, size: 18),
            visualDensity: VisualDensity.compact,
            onPressed: () {
              setState(() {
                if (qty <= 1) {
                  items.removeAt(idx);
                } else {
                  item['quantity'] = qty - 1;
                }
              });
            },
          ),
          Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, size: 18),
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => item['quantity'] = qty + 1),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildNotePreview(String title, dynamic val) {
    final items = val is List
        ? val.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList()
        : <String>[];
    if (items.isEmpty) return [];
    return [
      const SizedBox(height: 10),
      _reviewSectionTitle(title, Icons.notes_rounded),
      Text(items.join('. '), style: const TextStyle(fontSize: 12.5)),
    ];
  }

  Widget _reviewSectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppTheme.primaryColor),
          const SizedBox(width: 6),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dataChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimaryColor,
        ),
      ),
    );
  }
}
