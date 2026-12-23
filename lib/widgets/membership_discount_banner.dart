import 'package:flutter/material.dart';
import '../controllers/loyalty_coins_controller.dart';

class MembershipDiscountBanner extends StatefulWidget {
  final int? patientId;
  final String department;
  final double subtotal;
  final List<Map<String, dynamic>> items;
  final void Function({
    required bool eligible,
    required double discountAmount,
    required double discountPct,
    required bool allowStackingWithCoins,
  })
  onDiscountCalculated;

  const MembershipDiscountBanner({
    super.key,
    required this.patientId,
    required this.department,
    required this.subtotal,
    this.items = const [],
    required this.onDiscountCalculated,
  });

  @override
  State<MembershipDiscountBanner> createState() =>
      _MembershipDiscountBannerState();
}

class _MembershipDiscountBannerState extends State<MembershipDiscountBanner> {
  final LoyaltyCoinsController _ctrl = LoyaltyCoinsController();
  Map<String, dynamic>? _preview;
  int? _loadedPid;
  String _loadedDept = '';
  double _loadedSub = -1;
  int _loadedItemsLen = -1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MembershipDiscountBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.patientId != _loadedPid ||
        widget.department != _loadedDept ||
        (widget.subtotal - _loadedSub).abs() > 0.01 ||
        widget.items.length != _loadedItemsLen) {
      _load();
    }
  }

  Future<void> _load() async {
    final pid = widget.patientId;
    final dept = widget.department.trim();
    if (pid == null ||
        pid <= 0 ||
        (dept != 'Pharmacy' && dept != 'Lab') ||
        widget.subtotal <= 0) {
      if (mounted) setState(() => _preview = null);
      widget.onDiscountCalculated(
        eligible: false,
        discountAmount: 0,
        discountPct: 0,
        allowStackingWithCoins: true,
      );
      return;
    }
    _loadedPid = pid;
    _loadedDept = dept;
    _loadedSub = widget.subtotal;
    _loadedItemsLen = widget.items.length;

    try {
      final data = await _ctrl.previewMembershipDiscount(
        patientId: pid,
        department: dept,
        subtotal: widget.subtotal,
        items: widget.items,
      );
      if (!mounted) return;
      setState(() => _preview = data);
      widget.onDiscountCalculated(
        eligible: data['eligible'] == true,
        discountAmount:
            double.tryParse((data['discount_amount'] ?? 0).toString()) ?? 0.0,
        discountPct:
            double.tryParse((data['discount_pct'] ?? 0).toString()) ?? 0.0,
        allowStackingWithCoins: data['allow_stacking_with_coins'] != false,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    if (p == null) return const SizedBox.shrink();
    if (p['eligible'] != true) {
      if (p['is_member'] == true &&
          (p['reason'] ?? '').toString().trim().isNotEmpty) {
        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: Colors.amber.shade900,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  p['reason'].toString(),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.amber.shade900,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return const SizedBox.shrink();
    }

    final orig = double.tryParse((p['original_amount'] ?? 0).toString()) ?? 0.0;
    final disc = double.tryParse((p['discount_amount'] ?? 0).toString()) ?? 0.0;
    final pct = p['discount_pct'] ?? 0;
    final discounted =
        double.tryParse((p['discounted_amount'] ?? 0).toString()) ?? 0.0;
    final code = (p['membership_code'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.teal.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.teal.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.card_membership_rounded,
                size: 16,
                color: Colors.teal.shade800,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Membership Discount Applied ($pct%)${code.isNotEmpty ? ' • $code' : ''}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: Colors.teal.shade900,
                  ),
                ),
              ),
              Text(
                '-₹${disc.toStringAsFixed(2)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.teal.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Original: ₹${orig.toStringAsFixed(2)}  •  After Membership Discount: ₹${discounted.toStringAsFixed(2)}',
            style: TextStyle(fontSize: 11.5, color: Colors.teal.shade800),
          ),
        ],
      ),
    );
  }
}

