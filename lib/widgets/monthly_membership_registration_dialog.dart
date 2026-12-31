import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../controllers/loyalty_coins_controller.dart';

class MonthlyMembershipRegistrationDialog extends StatefulWidget {
  final LoyaltyCoinsController controller;
  final Map<String, dynamic> settings;
  final String performedBy;
  final String? initialPatientMobile;
  final bool hideMobileLookup;
  final Map<String, dynamic>? initialPatient;
  final Map<String, dynamic>? initialMembership;
  final bool isPatientRegistration;

  const MonthlyMembershipRegistrationDialog({
    super.key,
    required this.controller,
    required this.settings,
    required this.performedBy,
    this.initialPatientMobile,
    this.hideMobileLookup = false,
    this.initialPatient,
    this.initialMembership,
    this.isPatientRegistration = false,
  });

  @override
  State<MonthlyMembershipRegistrationDialog> createState() =>
      _MonthlyMembershipRegistrationDialogState();
}

class _MonthlyMembershipRegistrationDialogState
    extends State<MonthlyMembershipRegistrationDialog> {
  final TextEditingController _patientMobileController =
      TextEditingController();

  Map<String, dynamic>? _patient;
  Map<String, dynamic>? _membership;
  Map<String, dynamic>? _completedMembership;
  String? _error;
  String? _mobileError;
  bool _isLookingUp = false;
  bool _isSubmitting = false;
  bool _optedIn = false;
  bool _regularCustomerConfirmed = false;

  @override
  void initState() {
    super.initState();
    _patientMobileController.text = widget.initialPatientMobile ?? '';
    if (widget.initialPatient != null) {
      _patient = Map<String, dynamic>.from(widget.initialPatient!);
      _membership = widget.initialMembership == null
          ? null
          : Map<String, dynamic>.from(widget.initialMembership!);
    } else if (_patientMobileController.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _lookupPatient();
      });
    }
  }

  int get _validityDays =>
      int.tryParse('${widget.settings['membership_validity_days'] ?? 30}') ??
      30;

  double get _regFee =>
      double.tryParse('${widget.settings['membership_registration_fee'] ?? 0}') ??
      0;

  bool get _alreadyActive => _membership?['live_status'] == 'Active';

  @override
  void dispose() {
    _patientMobileController.dispose();
    super.dispose();
  }

  String? _validateMobile(String value, {bool required = true}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return required ? 'Enter a 10-digit mobile number.' : null;
    }
    if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
      return 'Mobile number must contain digits only.';
    }
    if (trimmed.length != 10) {
      return 'Mobile number must be exactly 10 digits.';
    }
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(trimmed)) {
      return 'Enter a valid 10-digit mobile number starting with 6-9.';
    }
    return null;
  }

  Future<void> _lookupPatient() async {
    final mobile = _patientMobileController.text.trim();
    final validationError = _validateMobile(mobile);
    if (validationError != null) {
      setState(() {
        _mobileError = validationError;
        _error = null;
        _patient = null;
        _membership = null;
      });
      return;
    }

    setState(() {
      _isLookingUp = true;
      _mobileError = null;
      _error = null;
      _patient = null;
      _membership = null;
    });
    try {
      final result = await widget.controller.lookupPatientForMembership(
        patientMobile: mobile,
      );
      if (!mounted) return;
      setState(() {
        _patient = Map<String, dynamic>.from(result['patient']);
        _membership = result['membership'] == null
            ? null
            : Map<String, dynamic>.from(result['membership']);
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isLookingUp = false);
    }
  }

  Future<void> _registerMembership() async {
    if (_patient == null || _alreadyActive) return;
    if (!_optedIn) {
      setState(() => _error = 'Confirm that the patient has opted in.');
      return;
    }
    if (!_regularCustomerConfirmed) {
      setState(
        () =>
            _error = 'Confirm that the patient is a regular monthly customer.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      final result = widget.isPatientRegistration
          ? await widget.controller.activateMembershipAsPatient(
              customerOptedIn: _optedIn,
            )
          : await widget.controller.activateMembership(
              patientMobile: _patient!['phone'].toString(),
              customerOptedIn: _optedIn,
              regularCustomerConfirmed: _regularCustomerConfirmed,
              performedBy: widget.performedBy,
            );
      if (mounted) setState(() => _completedMembership = result);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _formatDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? '—'
        : DateFormat('dd MMM yyyy').format(date.toLocal());
  }

  Widget _patientDetails() {
    final patient = _patient!;
    final patientId = patient['patient_display_id'] ?? patient['id'] ?? '—';
    final age = patient['age'] == null ? '' : ' • ${patient['age']} years';
    final address = patient['address']?.toString() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            patient['name']?.toString() ?? 'Patient',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text('Patient ID: $patientId'),
          Text('Mobile: ${patient['phone'] ?? '—'}'),
          Text(
            'Details: ${patient['gender'] ?? '—'}$age'
            '${address.isEmpty ? '' : ' • $address'}',
          ),
          if (patient['email']?.toString().isNotEmpty == true)
            Text('Email: ${patient['email']}'),
          const SizedBox(height: 8),
          if (_alreadyActive) ...[
            const SizedBox(height: 6),
            Text(
              'Membership is already Active.',
              style: TextStyle(color: Colors.orange.shade900),
            ),
          ] else if (_membership != null) ...[
            const SizedBox(height: 6),
            Text(
              'Expired membership ${_membership?['membership_code'] ?? ''} '
              'can be renewed after expiry.',
              style: TextStyle(color: Colors.orange.shade900),
            ),
          ],
        ],
      ),
    );
  }

  Widget _benefits() {
    final earning = widget.settings['earning_percentage'] ?? 2;
    final coinsPerRupee = widget.settings['coins_per_rupee'] ?? 10;
    final consultationCoins =
        int.tryParse(
          '${widget.settings['consultation_required_coins'] ?? 0}',
        ) ??
        0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Member benefits',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            '• Earn $earning% cashback coins on every eligible paid pharmacy medicine purchase.',
          ),
          Text(
            '• Redeem coins for future pharmacy purchases ($coinsPerRupee coins = ₹1).',
          ),
          Text(
            consultationCoins > 0
                ? '• Redeem $consultationCoins coins for eligible free doctor consultations when enabled by Admin.'
                : '• Eligible free doctor consultations may be enabled by Admin.',
          ),
        ],
      ),
    );
  }

  Widget _registrationForm() {
    final canRegister = _patient != null && !_alreadyActive && !_isSubmitting;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Single Monthly Pharmacy Membership',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          _regFee > 0
              ? 'Registration Fee: ₹${_regFee.toStringAsFixed(_regFee.truncateToDouble() == _regFee ? 0 : 2)} • Validity: $_validityDays days'
              : 'Free • Lifetime validity • No payment required',
        ),
        if (!widget.hideMobileLookup) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _patientMobileController,
                  enabled: !_isLookingUp && !_isSubmitting,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: (value) {
                    final nextErr = value.trim().isEmpty
                        ? null
                        : _validateMobile(value, required: false);
                    if (nextErr != _mobileError) {
                      setState(() => _mobileError = nextErr);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Existing Patient mobile number',
                    hintText: 'Enter 10-digit mobile number',
                    border: const OutlineInputBorder(),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                        color: _mobileError != null
                            ? Colors.red.shade700
                            : Colors.grey.shade500,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                        color: _mobileError != null
                            ? Colors.red.shade700
                            : Theme.of(context).colorScheme.primary,
                        width: 1.5,
                      ),
                    ),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _lookupPatient(),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: IconButton.filled(
                  onPressed: _isLookingUp || _isSubmitting
                      ? null
                      : _lookupPatient,
                  tooltip: 'Search patient',
                  icon: _isLookingUp
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                ),
              ),
            ],
          ),
          if (_mobileError != null) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, size: 15, color: Colors.red.shade700),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    _mobileError!,
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ] else if (_isLookingUp && _patient == null) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
        if (_patient != null) ...[
          const SizedBox(height: 12),
          _patientDetails(),
          const SizedBox(height: 12),
          _benefits(),
          if (!_alreadyActive) ...[
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _optedIn,
              onChanged: _isSubmitting
                  ? null
                  : (value) => setState(() => _optedIn = value ?? false),
              title: const Text(
                'Patient has opted in to the monthly pharmacy membership.',
                style: TextStyle(fontSize: 13),
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _regularCustomerConfirmed,
              onChanged: _isSubmitting
                  ? null
                  : (value) => setState(
                      () => _regularCustomerConfirmed = value ?? false,
                    ),
              title: const Text(
                'I confirm this is a regular monthly pharmacy customer.',
                style: TextStyle(fontSize: 13),
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: Colors.red.shade700)),
        ],
        if (_isSubmitting) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
        ],
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: canRegister ? _registerMembership : null,
            icon: const Icon(Icons.verified_user_outlined),
            label: Text(
              _isSubmitting ? 'Registering…' : 'Register Free Membership',
            ),
          ),
        ),
      ],
    );
  }

  Widget _successDetails() {
    final membership = _completedMembership!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.check_circle, color: Colors.green, size: 44),
        const SizedBox(height: 8),
        const Text(
          'Membership registered successfully',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Text('Membership ID: ${membership['membership_code'] ?? '—'}'),
        Text('Start date: ${_formatDate(membership['activated_at'])}'),
        Text('Expiry date: ${_formatDate(membership['expires_at'])}'),
        const Text('Status: Active'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _completedMembership == null
            ? 'Register Free Member'
            : 'Registration Complete',
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: SingleChildScrollView(
          child: _completedMembership == null
              ? _registrationForm()
              : _successDetails(),
        ),
      ),
      actions: [
        if (_completedMembership != null)
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_completedMembership),
            child: const Text('Done'),
          )
        else
          TextButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
      ],
    );
  }
}
