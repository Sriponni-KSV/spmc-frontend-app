import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../controllers/loyalty_coins_controller.dart';
import '../utils/app_theme.dart';

class HospitalCoinRedemptionBox extends StatefulWidget {
  final int? patientId;
  final String department;
  final double billAmount;
  final List<Map<String, dynamic>> items;
  final bool applyCoins;
  final int coinsToRedeem;
  final void Function({
    required bool apply,
    required int coins,
    required double discountRupees,
    required int coinsPerRupee,
  })
  onChanged;

  const HospitalCoinRedemptionBox({
    super.key,
    required this.patientId,
    required this.department,
    required this.billAmount,
    this.items = const [],
    required this.applyCoins,
    required this.coinsToRedeem,
    required this.onChanged,
  });

  @override
  State<HospitalCoinRedemptionBox> createState() =>
      _HospitalCoinRedemptionBoxState();
}

class _HospitalCoinRedemptionBoxState extends State<HospitalCoinRedemptionBox> {
  final LoyaltyCoinsController _ctrl = LoyaltyCoinsController();
  final TextEditingController _coinsCtrl = TextEditingController();
  bool _loading = false;
  Map<String, dynamic>? _preview;
  int? _loadedPatientId;
  double _loadedBillAmount = -1;
  String _loadedDept = '';

  @override
  void initState() {
    super.initState();
    _coinsCtrl.text = widget.coinsToRedeem > 0
        ? widget.coinsToRedeem.toString()
        : '';
    _loadPreview();
  }

  @override
  void didUpdateWidget(covariant HospitalCoinRedemptionBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.patientId != _loadedPatientId ||
        widget.department != _loadedDept ||
        (widget.billAmount - _loadedBillAmount).abs() > 0.01) {
      _loadPreview();
    }
  }

  @override
  void dispose() {
    _coinsCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPreview({int? overrideCoins}) async {
    final pid = widget.patientId;
    if (pid == null || pid <= 0) {
      if (mounted) setState(() => _preview = null);
      return;
    }
    _loadedPatientId = pid;
    _loadedBillAmount = widget.billAmount;
    _loadedDept = widget.department;

    setState(() => _loading = true);
    try {
      final reqCoins = overrideCoins ?? widget.coinsToRedeem;
      final data = await _ctrl.previewRedemption(
        patientId: pid,
        coinsToRedeem: reqCoins > 0 ? reqCoins : 10,
        billAmount: widget.billAmount,
        department: widget.department,
        items: widget.items,
      );
      if (!mounted) return;
      final maxCoins =
          int.tryParse((data['max_redeemable_coins'] ?? 0).toString()) ?? 0;
      final cpr = int.tryParse((data['coins_per_rupee'] ?? 10).toString()) ?? 10;
      setState(() {
        _preview = data;
        _loading = false;
      });
      if (widget.applyCoins) {
        final effective = (reqCoins > 0 ? reqCoins : maxCoins)
            .clamp(0, maxCoins)
            .toInt();
        widget.onChanged(
          apply: true,
          coins: effective,
          discountRupees: effective / cpr,
          coinsPerRupee: cpr,
        );
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.patientId == null || widget.patientId! <= 0) {
      return const SizedBox.shrink();
    }
    if (_loading && _preview == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: LinearProgressIndicator(minHeight: 2),
      );
    }
    final p = _preview;
    if (p == null) return const SizedBox.shrink();

    final available =
        int.tryParse((p['available_coins'] ?? 0).toString()) ?? 0;
    final maxCoins =
        int.tryParse((p['max_redeemable_coins'] ?? 0).toString()) ?? 0;
    final minCoins = int.tryParse((p['min_redeem_coins'] ?? 10).toString()) ?? 10;
    final cpr = int.tryParse((p['coins_per_rupee'] ?? 10).toString()) ?? 10;
    final eligible = p['eligible'] == true;
    final tier = (p['patient_tier'] ?? 'OPD').toString();
    final maxPct = p['max_discount_pct'] ?? 100;
    final reason = p['reason']?.toString();

    if (available <= 0) {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Text(
          'Reward Wallet ($tier): 0 coins available',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
      );
    }

    final appliedCoins = widget.applyCoins
        ? widget.coinsToRedeem.clamp(0, maxCoins).toInt()
        : 0;
    final discountRs = appliedCoins / cpr;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: eligible ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: eligible ? Colors.green.shade200 : Colors.orange.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.stars_rounded,
                size: 16,
                color: eligible ? Colors.green.shade700 : Colors.orange.shade700,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Apply Reward Coins ($tier) • Available: $available coins (₹${(available / cpr).toStringAsFixed(2)})',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: eligible
                        ? Colors.green.shade900
                        : Colors.orange.shade900,
                  ),
                ),
              ),
              if (eligible && maxCoins >= minCoins)
                Checkbox(
                  value: widget.applyCoins,
                  activeColor: Colors.green.shade700,
                  onChanged: (val) {
                    final checked = val == true;
                    final nextCoins = checked
                        ? (widget.coinsToRedeem >= minCoins
                              ? widget.coinsToRedeem.clamp(minCoins, maxCoins)
                              : maxCoins)
                        : 0;
                    _coinsCtrl.text = checked ? nextCoins.toString() : '';
                    widget.onChanged(
                      apply: checked,
                      coins: nextCoins,
                      discountRupees: nextCoins / cpr,
                      coinsPerRupee: cpr,
                    );
                  },
                ),
            ],
          ),
          Text(
            eligible
                ? '${p['department'] ?? widget.department} limit: ${p['limit_mode'] == 'no_limit' ? 'No Limit' : (p['limit_mode'] == 'percentage' ? 'Up to $maxPct%' : 'Up to $maxPct% (max ₹${p['max_discount_amount'] ?? 0})')} • Max $maxCoins coins (₹${(maxCoins / cpr).toStringAsFixed(2)}) • Min $minCoins coins • $cpr coins = ₹1'
                : (reason ?? 'Not eligible for ${p['department'] ?? widget.department} redemption.'),
            style: TextStyle(
              fontSize: 11.5,
              color: eligible ? Colors.green.shade800 : Colors.orange.shade800,
            ),
          ),
          if (eligible && widget.applyCoins && maxCoins >= minCoins) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _coinsCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: 'Coins to Redeem ($minCoins - $maxCoins)',
                      border: const OutlineInputBorder(),
                      fillColor: Colors.white,
                      filled: true,
                    ),
                    onChanged: (v) {
                      final entered = int.tryParse(v.trim()) ?? 0;
                      final clamped = entered.clamp(0, maxCoins).toInt();
                      widget.onChanged(
                        apply: true,
                        coins: clamped,
                        discountRupees: clamped / cpr,
                        coinsPerRupee: cpr,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () {
                    _coinsCtrl.text = maxCoins.toString();
                    widget.onChanged(
                      apply: true,
                      coins: maxCoins,
                      discountRupees: maxCoins / cpr,
                      coinsPerRupee: cpr,
                    );
                  },
                  child: const Text('Max'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$appliedCoins coins redeemed = ₹${discountRs.toStringAsFixed(2)} discount  •  Payable: ₹${(widget.billAmount - discountRs).clamp(0, double.infinity).toStringAsFixed(2)}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: AppTheme.primaryColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

