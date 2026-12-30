import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../models/home_visit_model.dart';
import '../screens/home_visit_invoice_dialog.dart';
import '../services/home_visit_service.dart';
import '../services/live_speech_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../utils/home_visit_i18n.dart';
import 'custom_dropdown_search.dart';

/// Inline Attender Consent Form, Interactive Digital Signature Pad,
/// Billing Summary, Verification & Receipt Printing for the single-page
/// Voice-First Home Visit screen. Reuses HomeVisitService + HomeVisitInvoiceDialog.
class HomeVisitInlineBillingSection extends StatefulWidget {
  final int visitId;
  final bool isReadOnly;
  final Map<String, dynamic> visitMap;
  final List<Map<String, dynamic>> procedures;
  final List<Map<String, dynamic>> consumables;
  final VoidCallback onUpdated;
  final VoidCallback? onCompleted;
  final void Function(String message, {bool isError})? onToast;
  final ValueChanged<bool>? onSignatureDrawingChanged;

  const HomeVisitInlineBillingSection({
    super.key,
    required this.visitId,
    this.isReadOnly = false,
    required this.visitMap,
    required this.procedures,
    required this.consumables,
    required this.onUpdated,
    this.onCompleted,
    this.onToast,
    this.onSignatureDrawingChanged,
  });

  @override
  State<HomeVisitInlineBillingSection> createState() =>
      _HomeVisitInlineBillingSectionState();
}

class _HomeVisitInlineBillingSectionState
    extends State<HomeVisitInlineBillingSection> {
  final HomeVisitService _service = HomeVisitService();
  final LiveSpeechService _speech = LiveSpeechService();
  final GlobalKey _signatureBoundaryKey = GlobalKey();
  String? _listeningField;
  String _speechBaseText = '';
  final _feeCtrl = TextEditingController();
  final _attenderNameCtrl = TextEditingController();
  final _feedbackCtrl = TextEditingController();
  final _feedbackScrollCtrl = ScrollController();

  final List<Offset?> _signaturePoints = [];
  bool _isDrawing = false;
  bool _consentChecked = false;
  String _relation = 'Family Member';
  Map<String, dynamic>? _invoice;
  bool _isLoadingInvoice = false;
  bool _isSyncingInvoice = false;
  bool _isSubmitting = false;
  String _lastSyncedSignature = '';

  static const List<String> _relations = [
    'Family Member',
    'Son',
    'Daughter',
    'Spouse',
    'Parent',
    'Caregiver',
    'Self',
  ];

  static const List<String> _quickFeedbackTemplates = [
    'Patient is stable and comfortable',
    'Medication administered on time',
    'Vitals checked and normal',
    'Wound dressing changed cleanly',
    'Attender satisfied with home care',
    'Patient advised on diet & hydration',
    'Catheter & hygiene care provided',
  ];

  @override
  void initState() {
    super.initState();
    _feeCtrl.text = (widget.visitMap['consultation_fee'] ?? '0').toString();
    // Do NOT pre-fill previously entered attender data when executing a visit;
    // start with a clean attender consent & signature form every time.
    _attenderNameCtrl.text = '';
    _feedbackCtrl.text = '';
    _relation = 'Family Member';
    _consentChecked = false;
    _initAndSyncInvoice();
  }

  @override
  void didUpdateWidget(covariant HomeVisitInlineBillingSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newSig = _billingSignature;
    if (!widget.isReadOnly && newSig != _lastSyncedSignature) {
      final serverFee =
          (widget.visitMap['consultation_fee'] ?? '0').toString();
      if (serverFee !=
          (oldWidget.visitMap['consultation_fee'] ?? '0').toString()) {
        _feeCtrl.text = serverFee;
      }
      _syncInvoiceSilently();
    }
  }

  String get _billingSignature =>
      '${widget.procedures.length}|${_proceduresTotal.toStringAsFixed(2)}|${widget.consumables.length}|${_consumablesTotal.toStringAsFixed(2)}|${_consultationFee.toStringAsFixed(2)}';

  Map<String, dynamic>? get _invoiceObj {
    if (_invoice == null) return null;
    if (_invoice!['invoice'] is Map) {
      return Map<String, dynamic>.from(_invoice!['invoice'] as Map);
    }
    return _invoice;
  }

  bool get _isInvoicePaid {
    final st = (_invoiceObj?['payment_status'] ?? _invoiceObj?['status'] ?? '')
        .toString()
        .toLowerCase();
    return st == 'paid';
  }

  @override
  void dispose() {
    if (_listeningField != null) {
      _speech.stopListening();
    }
    _feeCtrl.dispose();
    _attenderNameCtrl.dispose();
    _feedbackCtrl.dispose();
    _feedbackScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleSpeechForField(
    String fieldKey,
    TextEditingController ctrl,
  ) async {
    if (_listeningField == fieldKey) {
      await _speech.stopListening();
      if (mounted) setState(() => _listeningField = null);
      return;
    }
    if (_listeningField != null) {
      await _speech.stopListening();
    }
    final lang = context.hvIsTamil ? 'ta-IN' : 'en-IN';
    final micErrMsg = context.hv(
      'Microphone unavailable or permission denied.',
      'மைக்ரோஃபோன் கிடைக்கவில்லை அல்லது அனுமதி மறுக்கப்பட்டது.',
    );
    _speechBaseText = ctrl.text.trim();
    final ok = await _speech.startListening(
      lang: lang,
      onResult: (text) {
        if (!mounted || _listeningField != fieldKey) return;
        final trimmed = text.trim();
        if (trimmed.isEmpty) return;
        final combined = _speechBaseText.isEmpty
            ? trimmed
            : '$_speechBaseText $trimmed';
        setState(() {
          ctrl.text = combined;
          ctrl.selection = TextSelection.fromPosition(
            TextPosition(offset: ctrl.text.length),
          );
        });
        if (ctrl == _feedbackCtrl) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_feedbackScrollCtrl.hasClients) {
              _feedbackScrollCtrl.jumpTo(
                _feedbackScrollCtrl.position.maxScrollExtent,
              );
            }
          });
        }
      },
      onStatus: (status) {
        if (!mounted) return;
        if (status == 'notListening' || status == 'done') {
          if (_listeningField == fieldKey) {
            setState(() => _listeningField = null);
          }
        }
      },
      onError: (err) {
        if (!mounted) return;
        if (_listeningField == fieldKey) {
          setState(() => _listeningField = null);
        }
        widget.onToast?.call(err, isError: true);
      },
    );
    if (mounted) {
      setState(() => _listeningField = ok ? fieldKey : null);
      if (!ok) {
        widget.onToast?.call(micErrMsg, isError: true);
      }
    }
  }

  Future<void> _initAndSyncInvoice() async {
    await _loadInvoice();
    if (!widget.isReadOnly && mounted && !_isInvoicePaid) {
      await _syncInvoiceSilently();
    }
  }

  Future<void> _loadInvoice() async {
    setState(() => _isLoadingInvoice = true);
    try {
      final inv = await _service.getInvoiceForVisit(widget.visitId);
      if (mounted) {
        setState(() {
          _invoice = inv;
          _lastSyncedSignature = _billingSignature;
        });
      }
    } catch (_) {
      // No invoice generated yet
    } finally {
      if (mounted) setState(() => _isLoadingInvoice = false);
    }
  }

  Future<void> _syncInvoiceSilently() async {
    if (widget.isReadOnly || _isSyncingInvoice || _isInvoicePaid) return;
    final sig = _billingSignature;
    setState(() => _isSyncingInvoice = true);
    try {
      final res = await _service.generateInvoice(
        widget.visitId,
        customFee: _consultationFee,
        forceRegenerate: true,
      );
      if (!mounted) return;
      setState(() {
        _invoice = res;
        _lastSyncedSignature = sig;
      });
    } catch (_) {
      // Keep UI usable even if offline; will retry on next change/completion
    } finally {
      if (mounted) setState(() => _isSyncingInvoice = false);
    }
  }

  double get _proceduresTotal => widget.procedures.fold<double>(
        0.0,
        (sum, p) =>
            sum +
            (double.tryParse(
                    '${p['total_procedure_charge'] ?? p['charge_per_procedure'] ?? 0}') ??
                0.0),
      );

  double get _consumablesTotal => widget.consumables.fold<double>(
        0.0,
        (sum, c) =>
            sum +
            ((double.tryParse('${c['quantity_used'] ?? 1}') ?? 1.0) *
                (double.tryParse('${c['unit_price'] ?? 0}') ?? 0.0)),
      );

  double get _consultationFee => double.tryParse(_feeCtrl.text.trim()) ?? 0.0;

  double get _estimatedTotal =>
      _consultationFee + _proceduresTotal + _consumablesTotal;

  bool get _hasExistingSignature {
    if (!widget.isReadOnly) return false;
    final url = (widget.visitMap['attender_signature_url'] ?? '').toString().trim();
    return url.isNotEmpty;
  }

  Future<String?> _exportSignatureDataUrl() async {
    if (_signaturePoints.whereType<Offset>().isEmpty) return null;
    try {
      final boundary = _signatureBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      final bytes = byteData.buffer.asUint8List();
      return 'data:image/png;base64,${base64Encode(bytes)}';
    } catch (_) {
      return null;
    }
  }

  Future<void> _updateConsultationFee() async {
    setState(() => _isSubmitting = true);
    try {
      final res = await _service.updateInvoiceConsultationFee(
        widget.visitId,
        _consultationFee,
      );
      if (!mounted) return;
      setState(() {
        _invoice = res;
        _lastSyncedSignature = _billingSignature;
      });
      widget.onToast?.call(
        context.hv('Consultation fee updated.', 'ஆலோசனைக் கட்டணம் புதுப்பிக்கப்பட்டது.'),
      );
      widget.onUpdated();
    } catch (e) {
      widget.onToast?.call(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _verifyAndBill() async {
    final name = _attenderNameCtrl.text.trim();
    if (name.isEmpty) {
      widget.onToast?.call(
        context.hv(
          'Please enter the attender name to verify.',
          'சரிபார்க்க உதவியாளர் பெயரை உள்ளிடவும்.',
        ),
        isError: true,
      );
      return;
    }
    if (!_consentChecked) {
      widget.onToast?.call(
        context.hv(
          'Please confirm the Attender Consent checkbox before verifying.',
          'சரிபார்க்கும் முன் உதவியாளர் ஒப்புதல் பெட்டியைத் தேர்ந்தெடுக்கவும்.',
        ),
        isError: true,
      );
      return;
    }
    final hasNewSig = _signaturePoints.whereType<Offset>().isNotEmpty;
    if (!hasNewSig) {
      widget.onToast?.call(
        context.hv(
          'Please capture the attender digital signature on the pad.',
          'பலகையில் உதவியாளரின் டிஜிட்டல் கையொப்பத்தைப் பெறவும்.',
        ),
        isError: true,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final dataUrl = await _exportSignatureDataUrl() ?? 'signature_captured';

      final res = await _service.verifyAndGenerateBill(
        widget.visitId,
        name,
        _relation,
        dataUrl,
        feedback: _feedbackCtrl.text.trim(),
        consultationFee: _consultationFee,
      );
      if (!mounted) return;
      setState(() {
        _invoice = res;
        _signaturePoints.clear();
        _lastSyncedSignature = _billingSignature;
      });
      widget.onToast?.call(
        context.hv(
          'Visit completed! Opening generated bill...',
          'வருகை முடிந்தது! உருவாக்கப்பட்ட விலைப்பட்டியல் திறக்கிறது...',
        ),
      );
      widget.onUpdated();

      // Open the generated billing invoice dialog; closing it exits Execute Visit
      final visitModel = HomeVisitModel.fromJson({
        ...widget.visitMap,
        'status': 'Completed',
        'attender_name': name,
        'attender_relation': _relation,
        'attender_signature_url': dataUrl,
        'feedback': _feedbackCtrl.text.trim(),
        'consultation_fee': _consultationFee,
      });
      final parentLocale = Localizations.localeOf(context);
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => Localizations.override(
          context: dialogCtx,
          locale: parentLocale,
          child: HomeVisitInvoiceDialog(
            invoiceData: res,
            visit: visitModel,
            onCloseAndComplete: () {
              widget.onCompleted?.call();
            },
          ),
        ),
      );
    } catch (e) {
      widget.onToast?.call(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _openFullInvoiceModal() async {
    Map<String, dynamic>? inv = _invoice;
    if (inv == null) {
      await _syncInvoiceSilently();
      inv = _invoice;
    }
    if (inv == null || !mounted) return;

    final visitModel = HomeVisitModel.fromJson(widget.visitMap);
    await showDialog(
      context: context,
      builder: (_) => HomeVisitInvoiceDialog(
        invoiceData: inv!,
        visit: visitModel,
        onCloseAndComplete: () => widget.onUpdated(),
      ),
    );
    _loadInvoice();
  }

  @override
  Widget build(BuildContext context) {
    final obj = _invoiceObj;
    final invStatus = (obj?['payment_status'] ??
            obj?['status'] ??
            (obj != null ? 'Generated' : 'Not Generated'))
        .toString();
    final invNumber =
        (obj?['invoice_number'] ?? obj?['invoice_no'] ?? '').toString();
    final invTotal = obj != null
        ? (double.tryParse(
                '${obj['total_amount'] ?? obj['grand_total'] ?? _estimatedTotal}') ??
            _estimatedTotal)
        : _estimatedTotal;
    final isPaid = invStatus.toLowerCase() == 'paid';
    final sigUrl = (widget.visitMap['attender_signature_url'] ?? '').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Live Cost Summary ────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.hv('Invoice Status', 'விலைப்பட்டியல் நிலை'),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ),
                  if (_isLoadingInvoice || _isSyncingInvoice)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: isPaid
                            ? const Color(0xFFDCFCE7)
                            : (_invoice != null
                                ? const Color(0xFFFEF3C7)
                                : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        invNumber.isNotEmpty
                            ? '$invNumber • ${context.hvInvoiceStatus(invStatus)}'
                            : context.hvInvoiceStatus(invStatus),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isPaid
                              ? const Color(0xFF166534)
                              : (_invoice != null
                                  ? const Color(0xFF92400E)
                                  : const Color(0xFF475569)),
                        ),
                      ),
                    ),
                ],
              ),
              const Divider(height: 16),
              _costRow(
                context.hv('Consultation / Visit Fee', 'ஆலோசனை / வருகைக் கட்டணம்'),
                _consultationFee,
              ),
              _costRow(
                context.hv(
                  'Procedures (${widget.procedures.length})',
                  'சிகிச்சைகள் (${widget.procedures.length})',
                ),
                _proceduresTotal,
              ),
              _costRow(
                context.hv(
                  'Consumables (${widget.consumables.length})',
                  'நுகர்பொருட்கள் (${widget.consumables.length})',
                ),
                _consumablesTotal,
              ),
              const Divider(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.hv('Total Amount', 'மொத்தத் தொகை'),
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    '₹${invTotal.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // ── Attender Consent & Digital Signature Form ───────────────────────
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _hasExistingSignature
                  ? const Color(0xFF86EFAC)
                  : const Color(0xFFCBD5E1),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _hasExistingSignature
                        ? Icons.verified_user_rounded
                        : Icons.draw_outlined,
                    size: 18,
                    color: _hasExistingSignature
                        ? const Color(0xFF16A34A)
                        : AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _hasExistingSignature
                          ? context.hv(
                              'Attender Consent & Digital Signature Verified',
                              'உதவியாளர் ஒப்புதல் & டிஜிட்டல் கையொப்பம் சரிபார்க்கப்பட்டது',
                            )
                          : context.hv(
                              'Patient Attender Consent Form & Digital Signature',
                              'நோயாளி உதவியாளர் ஒப்புதல் படிவம் & டிஜிட்டல் கையொப்பம்',
                            ),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                    width: 1.2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            Icons.verified_user_outlined,
                            size: 15,
                            color: Color(0xFFB45309),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          context.hv(
                            'Consent Declarations',
                            'ஒப்புதல் அறிவிப்புகள்',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.hv(
                        'I confirm that home care nursing services, vitals checks, medications, procedures, and consumables documented in this visit have been explained to me and provided with my informed consent (including optional voice documentation for clinical records).',
                        'இந்த வருகையில் பதிவு செய்யப்பட்ட வீட்டு பராமரிப்பு செவிலியர் சேவைகள், உயிர் அறிகுறிகள் பரிசோதனை, மருந்துகள், சிகிச்சைகள் மற்றும் நுகர்பொருட்கள் குறித்து எனக்கு விளக்கப்பட்டு, என் முழுமையான ஒப்புதலுடன் வழங்கப்பட்டுள்ளன என்பதை உறுதிப்படுத்துகிறேன் (மருத்துவப் பதிவுகளுக்கான குரல் பதிவு உட்பட).',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF78350F),
                      ),
                    ),
                  ],
                ),
              ),

              if (_hasExistingSignature) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.check_circle,
                        size: 16, color: Color(0xFF16A34A)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${context.hv('Verified by', 'சரிபார்த்தவர்')}: ${widget.visitMap['attender_name'] != null && widget.visitMap['attender_name'].toString().trim().isNotEmpty ? context.hvName(widget.visitMap['attender_name'].toString()) : context.hv('Attender', 'உதவியாளர்')} (${context.hvRelation((widget.visitMap['attender_relation'] ?? 'Family Member').toString())})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ),
                  ],
                ),
                if (sigUrl.startsWith('data:image/')) ...[
                  const SizedBox(height: 8),
                  Container(
                    height: 80,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: Image.memory(
                      base64Decode(sigUrl.split(',').last),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Center(
                        child: Text(
                          context.hv(
                            'Digital Signature Verified & Stored',
                            'டிஜிட்டல் கையொப்பம் சரிபார்க்கப்பட்டு சேமிக்கப்பட்டது',
                          ),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF166534),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],

              if (!widget.isReadOnly) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.hv('Consultation Fee (₹)', 'ஆலோசனைக் கட்டணம் (₹)'),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimaryColor),
                          ),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _feeCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*\.?\d{0,2}')),
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: '0',
                              isDense: true,
                              fillColor: Colors.white,
                              filled: true,
                              suffixIcon: IconButton(
                                tooltip: context.hv('Save fee to invoice', 'கட்டணத்தைச் சேமி'),
                                icon: const Icon(Icons.check, size: 17),
                                onPressed: _isSubmitting
                                    ? null
                                    : _updateConsultationFee,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppTheme.requiredLabel(
                            context.hv('Attender Name *', 'உதவியாளர் பெயர் *'),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimaryColor),
                          ),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _attenderNameCtrl,
                            decoration: InputDecoration(
                              hintText: context.hv('Enter attender name', 'உதவியாளர் பெயரை உள்ளிடவும்'),
                              isDense: true,
                              fillColor: Colors.white,
                              filled: true,
                              suffixIcon: IconButton(
                                tooltip: _listeningField == 'attender_name'
                                    ? context.hv('Stop voice input', 'குரல் பதிவை நிறுத்து')
                                    : context.hv('Speak attender name', 'உதவியாளர் பெயரைப் பேசவும்'),
                                icon: Icon(
                                  _listeningField == 'attender_name'
                                      ? Icons.stop_circle_rounded
                                      : Icons.mic_rounded,
                                  size: 20,
                                  color: _listeningField == 'attender_name'
                                      ? AppTheme.dangerColor
                                      : AppTheme.primaryColor,
                                ),
                                onPressed: () => _toggleSpeechForField(
                                  'attender_name',
                                  _attenderNameCtrl,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CustomDropdownSearch(
                  label: '',
                  hint: context.hv('Relationship', 'உறவுமுறை'),
                  dropdownMap: {
                    for (final r in _relations) r: context.hvRelation(r),
                  },
                  value: _relation,
                  allowFreeText: false,
                  readOnly: true,
                  height: 46,
                  fillColor: Colors.white,
                  onChanged: (v) {
                    if (v != null && v.isNotEmpty) {
                      setState(() => _relation = v);
                    }
                  },
                ),
                const SizedBox(height: 8),
                // Quick Feedback Chips (parity with Classic Screen)
                Text(
                  context.hv('Quick Feedback Templates', 'விரைவு கருத்து வார்ப்புருக்கள்'),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _quickFeedbackTemplates.map((tpl) {
                    final display = context.hvFeedbackTemplate(tpl);
                    return ActionChip(
                      label: Text(display, style: const TextStyle(fontSize: 10.5)),
                      backgroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final cur = _feedbackCtrl.text.trim();
                        _feedbackCtrl.text =
                            cur.isEmpty ? display : '$cur. $display';
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Text(
                  context.hv('Attender Feedback / Remarks', 'உதவியாளர் கருத்து / குறிப்புகள்'),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimaryColor),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: _feedbackCtrl,
                  scrollController: _feedbackScrollCtrl,
                  minLines: 3,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    hintText: context.hv('Enter feedback or remarks...', 'கருத்து அல்லது குறிப்புகளை உள்ளிடவும்...'),
                    fillColor: Colors.white,
                    filled: true,
                    suffixIcon: IconButton(
                      tooltip: _listeningField == 'feedback'
                          ? context.hv('Stop voice input', 'குரல் பதிவை நிறுத்து')
                          : context.hv('Speak feedback / remarks', 'கருத்து / குறிப்புகளைப் பேசவும்'),
                      icon: Icon(
                        _listeningField == 'feedback'
                            ? Icons.stop_circle_rounded
                            : Icons.mic_rounded,
                        size: 22,
                        color: _listeningField == 'feedback'
                            ? AppTheme.dangerColor
                            : AppTheme.primaryColor,
                      ),
                      onPressed: () => _toggleSpeechForField(
                        'feedback',
                        _feedbackCtrl,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Consent Checkbox
                CheckboxListTile(
                  value: _consentChecked,
                  onChanged: (v) =>
                      setState(() => _consentChecked = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: const Color(0xFF16A34A),
                  title: Text(
                    context.hv(
                      'I have read and agree to the consent declaration above and verify the care services recorded.',
                      'மேற்கண்ட ஒப்புதல் அறிவிப்பைப் படித்து ஏற்றுக்கொள்கிறேன்; பதிவு செய்யப்பட்ட பராமரிப்புச் சேவைகளை உறுதிப்படுத்துகிறேன்.',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Interactive Digital Signature Pad
                Row(
                  children: [
                    Expanded(
                      child: AppTheme.requiredLabel(
                        context.hv(
                          'Attender Digital Signature Pad *',
                          'உதவியாளர் டிஜிட்டல் கையொப்பப் பலகை *',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          setState(() => _signaturePoints.clear()),
                      icon: const Icon(Icons.cleaning_services_outlined,
                          size: 14),
                      label: Text(
                        context.hv('Clear Signature', 'கையொப்பத்தை அழி'),
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
                RepaintBoundary(
                  key: _signatureBoundaryKey,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 150,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _signaturePoints.isNotEmpty
                              ? AppTheme.primaryColor
                              : const Color(0xFFCBD5E1),
                          width: _signaturePoints.isNotEmpty ? 1.5 : 1,
                        ),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) => Stack(
                          children: [
                            if (_signaturePoints.isEmpty)
                              Center(
                                child: Text(
                                  context.hv(
                                    'Draw attender signature here with mouse or touch...',
                                    'மவுஸ் அல்லது விரலால் உதவியாளர் கையொப்பத்தை இங்கே வரையவும்...',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                              ),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: (_) {},
                              onPanUpdate: (_) {},
                              onPanEnd: (_) {},
                              child: Listener(
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: (e) {
                                  widget.onSignatureDrawingChanged?.call(true);
                                  final clamped = Offset(
                                    e.localPosition.dx.clamp(0.0, constraints.maxWidth),
                                    e.localPosition.dy.clamp(0.0, constraints.maxHeight),
                                  );
                                  setState(() {
                                    _isDrawing = true;
                                    _signaturePoints.add(clamped);
                                  });
                                },
                                onPointerMove: (e) {
                                  if (!_isDrawing) return;
                                  final clamped = Offset(
                                    e.localPosition.dx.clamp(0.0, constraints.maxWidth),
                                    e.localPosition.dy.clamp(0.0, constraints.maxHeight),
                                  );
                                  setState(() => _signaturePoints.add(clamped));
                                },
                                onPointerUp: (_) {
                                  widget.onSignatureDrawingChanged?.call(false);
                                  setState(() {
                                    _isDrawing = false;
                                    _signaturePoints.add(null);
                                  });
                                },
                                onPointerCancel: (_) {
                                  widget.onSignatureDrawingChanged?.call(false);
                                  setState(() {
                                    _isDrawing = false;
                                    _signaturePoints.add(null);
                                  });
                                },
                                child: CustomPaint(
                                  size: Size.infinite,
                                  painter: _InlineSignaturePainter(_signaturePoints),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
            ),
          ),
        ),

        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!widget.isReadOnly)
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _verifyAndBill,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                icon: const Icon(Icons.verified_outlined, size: 16),
                label: Text(
                  context.tr(
                    'end_todays_visit',
                    fallback: "End Today's Visit",
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: _isSubmitting ? null : _openFullInvoiceModal,
              icon: const Icon(Icons.print_outlined, size: 16),
              label: Text(
                context.hv('View / Print Receipt', 'ரசீதைப் பார் / அச்சிடு'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _costRow(String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
            ),
          ),
          Text(
            '₹${value.toStringAsFixed(2)}',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _InlineSignaturePainter extends CustomPainter {
  final List<Offset?> points;
  _InlineSignaturePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      if (p1 != null && p2 != null) {
        canvas.drawLine(p1, p2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _InlineSignaturePainter oldDelegate) => true;
}
