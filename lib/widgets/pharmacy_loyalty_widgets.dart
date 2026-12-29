import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../controllers/pharmacy_loyalty_controller.dart';
import '../utils/app_theme.dart';

class PharmacyLoyaltyBillingSelection {
  final int? memberId;
  final String? mobileNumber;
  final String? membershipId;
  final String? tier;
  final int pointsBalance;
  final int redeemPoints;
  final int? offerId;
  final double redemptionDiscountInr;
  final double offerDiscountInr;
  final int earnedPointsPreview;

  const PharmacyLoyaltyBillingSelection({
    this.memberId,
    this.mobileNumber,
    this.membershipId,
    this.tier,
    this.pointsBalance = 0,
    this.redeemPoints = 0,
    this.offerId,
    this.redemptionDiscountInr = 0.0,
    this.offerDiscountInr = 0.0,
    this.earnedPointsPreview = 0,
  });

  double get totalLoyaltyDiscount => redemptionDiscountInr + offerDiscountInr;

  Map<String, dynamic>? toApiPayload() {
    if (memberId == null && (mobileNumber == null || mobileNumber!.isEmpty)) {
      return null;
    }
    return {
      if (memberId != null) 'member_id': memberId,
      if (mobileNumber != null && mobileNumber!.isNotEmpty) 'mobile_number': mobileNumber,
      if (redeemPoints > 0) 'redeem_points': redeemPoints,
      if (offerId != null) 'offer_id': offerId,
    };
  }
}

class LoyaltyTierBadge extends StatelessWidget {
  final String tier;
  const LoyaltyTierBadge({super.key, required this.tier});

  @override
  Widget build(BuildContext context) {
    final bool isGold = tier.toLowerCase() == 'gold';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isGold ? const Color(0xFFFEF3C7) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isGold ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isGold ? Icons.workspace_premium_rounded : Icons.card_membership_rounded,
            size: 13,
            color: isGold ? const Color(0xFFB45309) : const Color(0xFF475569),
          ),
          const SizedBox(width: 4),
          Text(
            tier,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isGold ? const Color(0xFFB45309) : const Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}

class PharmacyLoyaltyBillingPanel extends StatefulWidget {
  final String? initialMobile;
  final List<Map<String, dynamic>> items;
  final double manualDiscount;
  final ValueChanged<PharmacyLoyaltyBillingSelection> onSelectionChanged;

  const PharmacyLoyaltyBillingPanel({
    super.key,
    this.initialMobile,
    required this.items,
    required this.manualDiscount,
    required this.onSelectionChanged,
  });

  @override
  State<PharmacyLoyaltyBillingPanel> createState() =>
      _PharmacyLoyaltyBillingPanelState();
}

class _PharmacyLoyaltyBillingPanelState
    extends State<PharmacyLoyaltyBillingPanel> {
  final PharmacyLoyaltyController _ctrl = PharmacyLoyaltyController();
  final TextEditingController _mobileCtrl = TextEditingController();
  final TextEditingController _redeemCtrl = TextEditingController(text: '0');

  bool _isLoading = false;
  String? _statusMsg;
  Map<String, dynamic>? _member;
  List<Map<String, dynamic>> _activeOffers = [];
  int? _selectedOfferId;
  int _earnedPreview = 0;
  double _redemptionInr = 0.0;
  double _offerDiscountInr = 0.0;
  String? _redemptionError;
  Map<String, dynamic> _settings = {};

  @override
  void initState() {
    super.initState();
    if (widget.initialMobile != null && widget.initialMobile!.trim().isNotEmpty) {
      _mobileCtrl.text = widget.initialMobile!.trim();
      _lookupAndCalculate();
    }
  }

  @override
  void didUpdateWidget(covariant PharmacyLoyaltyBillingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialMobile != oldWidget.initialMobile &&
        widget.initialMobile != null &&
        widget.initialMobile!.trim().isNotEmpty &&
        widget.initialMobile!.trim() != _mobileCtrl.text.trim()) {
      _mobileCtrl.text = widget.initialMobile!.trim();
      _lookupAndCalculate();
    } else if (_member != null &&
        (widget.items.length != oldWidget.items.length ||
            widget.manualDiscount != oldWidget.manualDiscount)) {
      _recalculate();
    }
  }

  @override
  void dispose() {
    _mobileCtrl.dispose();
    _redeemCtrl.dispose();
    super.dispose();
  }

  void _emitSelection() {
    final pts = int.tryParse(_redeemCtrl.text.trim()) ?? 0;
    widget.onSelectionChanged(
      PharmacyLoyaltyBillingSelection(
        memberId: _member?['id'] is int
            ? _member!['id'] as int
            : int.tryParse((_member?['id'] ?? '').toString()),
        mobileNumber: _member?['mobile_number']?.toString(),
        membershipId: _member?['membership_id']?.toString(),
        tier: _member?['tier']?.toString(),
        pointsBalance: int.tryParse((_member?['points_balance'] ?? 0).toString()) ?? 0,
        redeemPoints: _redemptionError == null ? pts : 0,
        offerId: _selectedOfferId,
        redemptionDiscountInr: _redemptionInr,
        offerDiscountInr: _offerDiscountInr,
        earnedPointsPreview: _earnedPreview,
      ),
    );
  }

  Future<void> _lookupAndCalculate() async {
    final mob = _mobileCtrl.text.trim();
    if (mob.isEmpty) {
      setState(() {
        _member = null;
        _activeOffers = [];
        _selectedOfferId = null;
        _earnedPreview = 0;
        _redemptionInr = 0;
        _offerDiscountInr = 0;
        _statusMsg = null;
      });
      _emitSelection();
      return;
    }

    if (!RegExp(r'^\d{10}$').hasMatch(mob)) {
      setState(() {
        _member = null;
        _activeOffers = [];
        _selectedOfferId = null;
        _earnedPreview = 0;
        _redemptionInr = 0;
        _offerDiscountInr = 0;
        _statusMsg = 'Please enter a valid 10-digit mobile number.';
      });
      _emitSelection();
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMsg = null;
    });
    try {
      final res = await _ctrl.calculatePreview(
        mobileNumber: mob,
        items: widget.items,
        discount: widget.manualDiscount,
        redeemPoints: int.tryParse(_redeemCtrl.text.trim()) ?? 0,
        offerId: _selectedOfferId,
      );
      if (!mounted) return;
      setState(() {
        _member = res['member'] != null ? Map<String, dynamic>.from(res['member']) : null;
        _activeOffers = List<Map<String, dynamic>>.from(res['activeOffers'] ?? []);
        _earnedPreview = int.tryParse((res['earnedPoints'] ?? 0).toString()) ?? 0;
        _redemptionInr = double.tryParse((res['redemptionDiscountInr'] ?? 0).toString()) ?? 0.0;
        _offerDiscountInr = double.tryParse((res['offerDiscountInr'] ?? 0).toString()) ?? 0.0;
        _redemptionError = res['redemptionError']?.toString();
        _settings = Map<String, dynamic>.from(res['settings'] ?? {});
        if (_member == null) {
          final unregPatient = res['unregistered_patient_name']?.toString();
          _statusMsg = (unregPatient != null && unregPatient.isNotEmpty)
              ? 'Patient "$unregPatient" ($mob) is not enrolled in Loyalty/Pharmacy Membership.'
              : 'No loyalty member found for $mob';
        }
      });
      _emitSelection();
    } catch (e) {
      if (!mounted) return;
      setState(() => _statusMsg = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _recalculate() async {
    if (_member == null) return;
    try {
      final res = await _ctrl.calculatePreview(
        memberId: int.tryParse((_member!['id'] ?? '').toString()),
        items: widget.items,
        discount: widget.manualDiscount,
        redeemPoints: int.tryParse(_redeemCtrl.text.trim()) ?? 0,
        offerId: _selectedOfferId,
      );
      if (!mounted) return;
      setState(() {
        _activeOffers = List<Map<String, dynamic>>.from(res['activeOffers'] ?? []);
        _earnedPreview = int.tryParse((res['earnedPoints'] ?? 0).toString()) ?? 0;
        _redemptionInr = double.tryParse((res['redemptionDiscountInr'] ?? 0).toString()) ?? 0.0;
        _offerDiscountInr = double.tryParse((res['offerDiscountInr'] ?? 0).toString()) ?? 0.0;
        _redemptionError = res['redemptionError']?.toString();
        _settings = Map<String, dynamic>.from(res['settings'] ?? {});
      });
      _emitSelection();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final int balance = int.tryParse((_member?['points_balance'] ?? 0).toString()) ?? 0;
    final double ptValue = double.tryParse((_settings['point_value_inr'] ?? 0.5).toString()) ?? 0.5;
    final double minBill = double.tryParse((_settings['min_redemption_amount'] ?? 100).toString()) ?? 100;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.loyalty_rounded, size: 16, color: AppTheme.primaryColor),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Loyalty & Membership (Optional)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: AppTheme.primaryColor),
                ),
              ),
              if (_isLoading)
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _mobileCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  maxLength: 10,
                  style: const TextStyle(fontSize: 12.5),
                  decoration: InputDecoration(
                    hintText: 'Enter 10-digit mobile...',
                    counterText: '',
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onSubmitted: (_) => _lookupAndCalculate(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isLoading ? null : _lookupAndCalculate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  elevation: 0,
                ),
                child: const Text('Lookup', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Text(
              _statusMsg!,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Colors.red.shade700,
              ),
            ),
          ],
          if (_member != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_member!['customer_name']} (${_member!['membership_id']})',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      LoyaltyTierBadge(tier: (_member!['tier'] ?? 'Silver').toString()),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text('Available: $balance pts (₹${(balance * ptValue).toStringAsFixed(2)})',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0F766E))),
                      Text('Will Earn: +$_earnedPreview pts',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.primaryColor)),
                    ],
                  ),
                  if (_activeOffers.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int?>(
                      value: _selectedOfferId,
                      isDense: true,
                      decoration: InputDecoration(
                        labelText: 'Apply Active Offer',
                        labelStyle: const TextStyle(fontSize: 11.5),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(value: null, child: Text('No Offer Applied', style: TextStyle(fontSize: 12))),
                        ..._activeOffers.map((o) => DropdownMenuItem<int?>(
                              value: int.tryParse(o['id'].toString()),
                              child: Text('${o['title']} (${o['target_tier']})', style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (val) {
                        setState(() => _selectedOfferId = val);
                        _recalculate();
                      },
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _redeemCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            labelText: 'Redeem Points (Min bill ₹${minBill.toStringAsFixed(0)})',
                            labelStyle: const TextStyle(fontSize: 11),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onChanged: (_) => _recalculate(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_redemptionInr > 0 || _offerDiscountInr > 0)
                        Chip(
                          label: Text(
                            '-₹${(_redemptionInr + _offerDiscountInr).toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF047857)),
                          ),
                          backgroundColor: const Color(0xFFD1FAE5),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  if (_redemptionError != null && (int.tryParse(_redeemCtrl.text.trim()) ?? 0) > 0) ...[
                    const SizedBox(height: 4),
                    Text(_redemptionError!, style: const TextStyle(fontSize: 11, color: AppTheme.dangerColor)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

