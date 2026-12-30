import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../controllers/loyalty_coins_controller.dart';
import '../controllers/patient_rewards_controller.dart';
import '../controllers/pharmacy_loyalty_controller.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/custom_dropdown_search.dart';
import '../widgets/monthly_membership_registration_dialog.dart';

class AdminRewardsDashboardView extends StatefulWidget {
  final bool isMobile;
  const AdminRewardsDashboardView({super.key, this.isMobile = false});

  @override
  State<AdminRewardsDashboardView> createState() =>
      _AdminRewardsDashboardViewState();
}

class _AdminRewardsDashboardViewState extends State<AdminRewardsDashboardView>
    with SingleTickerProviderStateMixin {
  final PatientRewardsController _ptCtrl = PatientRewardsController();
  final PharmacyLoyaltyController _phCtrl = PharmacyLoyaltyController();
  final LoyaltyCoinsController _monthlyMembershipCtrl =
      LoyaltyCoinsController();
  late TabController _tabController;

  bool _isLoading = true;
  Map<String, dynamic> _ptDashboard = {};
  Map<String, dynamic> _ptSettings = {};
  List<Map<String, dynamic>> _ptAuditLogs = [];

  Map<String, dynamic> _phDashboard = {};
  List<Map<String, dynamic>> _phVouchers = [];
  List<Map<String, dynamic>> _phBenefits = [];
  List<Map<String, dynamic>> _monthlyMemberships = [];
  Map<String, dynamic> _monthlyMembershipSettings = {};
  Map<String, dynamic> _departmentReports = {};
  Map<String, dynamic> _membershipDiscountReport = {};

  final TextEditingController _patientSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _patientSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final res = await Future.wait([
        _ptCtrl.fetchDashboard(),
        _ptCtrl.fetchSettings(),
        _ptCtrl.fetchAuditLogs(),
        _phCtrl.fetchDashboard(),
        _phCtrl.fetchVouchers(),
        _phCtrl.fetchBenefits(),
        _monthlyMembershipCtrl.fetchMemberships(),
        _monthlyMembershipCtrl.fetchSettings(),
        _monthlyMembershipCtrl.fetchDepartmentReports(),
        _monthlyMembershipCtrl.fetchMembershipDiscountReport(),
      ]);
      if (!mounted) return;
      setState(() {
        _ptDashboard = res[0] as Map<String, dynamic>;
        _ptSettings = res[1] as Map<String, dynamic>;
        _ptAuditLogs = res[2] as List<Map<String, dynamic>>;
        _phDashboard = res[3] as Map<String, dynamic>;
        _phVouchers = res[4] as List<Map<String, dynamic>>;
        _phBenefits = res[5] as List<Map<String, dynamic>>;
        _monthlyMemberships = res[6] as List<Map<String, dynamic>>;
        _monthlyMembershipSettings = res[7] as Map<String, dynamic>;
        _departmentReports = res[8] as Map<String, dynamic>;
        _membershipDiscountReport = res[9] as Map<String, dynamic>;
      });
    } catch (e) {
      if (mounted)
        _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.dangerColor : Colors.green,
      ),
    );
  }

  String _adminName() {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    return user?.rawFullname ?? user?.fullname ?? 'Admin';
  }

  Future<void> _registerMonthlyMember() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => MonthlyMembershipRegistrationDialog(
        controller: _monthlyMembershipCtrl,
        settings: _monthlyMembershipSettings,
        performedBy: _adminName(),
      ),
    );
    if (result == null) return;

    _showSnack(
      'Membership ${result['membership_code']} activated through '
      '${DateFormat('dd MMM yyyy').format(DateTime.parse(result['expires_at'].toString()).toLocal())}.',
    );
    try {
      final results = await Future.wait([
        _monthlyMembershipCtrl.fetchMemberships(),
        _monthlyMembershipCtrl.fetchSettings(),
      ]);
      if (!mounted) return;
      setState(() {
        _monthlyMemberships = results[0] as List<Map<String, dynamic>>;
        _monthlyMembershipSettings = results[1] as Map<String, dynamic>;
      });
    } catch (e) {
      _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
    }
  }

  Future<void> _configureMembershipDiscounts() async {
    final cfg = Map<String, dynamic>.from(
      (_monthlyMembershipSettings['membership_discount_config'] as Map?) ?? {},
    );
    bool phEnabled = cfg['pharmacy_enabled'] != false;
    bool labEnabled = cfg['lab_enabled'] != false;
    bool allowStacking = cfg['allow_stacking_with_coins'] != false;

    final phPctCtrl = TextEditingController(
      text: (cfg['pharmacy_discount_pct'] ?? 5).toString(),
    );
    final phMaxCtrl = TextEditingController(
      text: (cfg['pharmacy_max_discount_amount'] ?? 500).toString(),
    );
    final phMinBillCtrl = TextEditingController(
      text: (cfg['pharmacy_min_bill_amount'] ?? 100).toString(),
    );
    final phExclItemsCtrl = TextEditingController(
      text: ((cfg['pharmacy_excluded_items'] as List?) ?? []).join(', '),
    );
    final phExclCatsCtrl = TextEditingController(
      text: ((cfg['pharmacy_excluded_categories'] as List?) ?? []).join(', '),
    );

    final labPctCtrl = TextEditingController(
      text: (cfg['lab_discount_pct'] ?? 10).toString(),
    );
    final labPkgPctCtrl = TextEditingController(
      text: (cfg['lab_package_discount_pct'] ?? 10).toString(),
    );
    final labMaxCtrl = TextEditingController(
      text: (cfg['lab_max_discount_amount'] ?? 1000).toString(),
    );
    final labMinBillCtrl = TextEditingController(
      text: (cfg['lab_min_bill_amount'] ?? 500).toString(),
    );
    final labExclItemsCtrl = TextEditingController(
      text: ((cfg['lab_excluded_items'] as List?) ?? []).join(', '),
    );
    final labExclCatsCtrl = TextEditingController(
      text: ((cfg['lab_excluded_categories'] as List?) ?? []).join(', '),
    );

    final promoPctCtrl = TextEditingController(
      text: (cfg['promo_discount_pct'] ?? 0).toString(),
    );
    final validFromCtrl = TextEditingController(
      text: (cfg['offer_valid_from'] ?? '').toString(),
    );
    final validUntilCtrl = TextEditingController(
      text: (cfg['offer_valid_until'] ?? '').toString(),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Membership Discount Management (Pharmacy & Lab)'),
          content: SizedBox(
            width: 620,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Pharmacy Membership Discounts'),
                    value: phEnabled,
                    onChanged: (v) => setDlg(() => phEnabled = v),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: phPctCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Pharmacy Discount %',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: phMaxCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Pharmacy Max ₹ (0=No Cap)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: phMinBillCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min Bill (> ₹)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: phExclItemsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Excluded Pharmacy Medicines (comma-separated)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: phExclCatsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Excluded Pharmacy Categories (comma-separated)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Laboratory Membership Discounts'),
                    value: labEnabled,
                    onChanged: (v) => setDlg(() => labEnabled = v),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: labPctCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Lab Test %',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: labPkgPctCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Lab Package %',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: labMaxCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Lab Max ₹ (0=No Cap)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: labMinBillCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min Bill (> ₹)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: labExclItemsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Excluded Lab Tests (comma-separated)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: labExclCatsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Excluded Lab Categories (comma-separated)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Allow Stacking Membership Discount with Reward Coin Redemption',
                    ),
                    value: allowStacking,
                    onChanged: (v) => setDlg(() => allowStacking = v),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: promoPctCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Extra Promo %',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: validFromCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Valid From (YYYY-MM-DD)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: validUntilCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Valid Until (YYYY-MM-DD)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save Discount Rules'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        List<String> splitCsv(String raw) => raw
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        final updated = await _monthlyMembershipCtrl.updateSettings({
          'membership_discount_config': {
            'pharmacy_enabled': phEnabled,
            'pharmacy_discount_pct':
                double.tryParse(phPctCtrl.text.trim()) ?? 5,
            'pharmacy_max_discount_amount':
                double.tryParse(phMaxCtrl.text.trim()) ?? 500,
            'pharmacy_min_bill_amount':
                double.tryParse(phMinBillCtrl.text.trim()) ?? 100,
            'pharmacy_apply_to_all': true,
            'pharmacy_excluded_items': splitCsv(phExclItemsCtrl.text),
            'pharmacy_excluded_categories': splitCsv(phExclCatsCtrl.text),
            'lab_enabled': labEnabled,
            'lab_discount_pct': double.tryParse(labPctCtrl.text.trim()) ?? 10,
            'lab_package_discount_pct':
                double.tryParse(labPkgPctCtrl.text.trim()) ?? 10,
            'lab_max_discount_amount':
                double.tryParse(labMaxCtrl.text.trim()) ?? 1000,
            'lab_min_bill_amount':
                double.tryParse(labMinBillCtrl.text.trim()) ?? 500,
            'lab_apply_to_all': true,
            'lab_excluded_items': splitCsv(labExclItemsCtrl.text),
            'lab_excluded_categories': splitCsv(labExclCatsCtrl.text),
            'allow_stacking_with_coins': allowStacking,
            'promo_discount_pct':
                double.tryParse(promoPctCtrl.text.trim()) ?? 0,
            'offer_valid_from': validFromCtrl.text.trim().isEmpty
                ? null
                : validFromCtrl.text.trim(),
            'offer_valid_until': validUntilCtrl.text.trim().isEmpty
                ? null
                : validUntilCtrl.text.trim(),
          },
        });
        if (!mounted) return;
        setState(() => _monthlyMembershipSettings = updated);
        _showSnack('Membership discount rules updated.');
      } catch (e) {
        _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _configureHospitalRedemptionSettings() async {
    final s = Map<String, dynamic>.from(_monthlyMembershipSettings);
    bool hospEnabled = s['hospital_redemption_enabled'] != false;
    bool allowOpd = s['allow_opd_coin_redemption'] != false;
    bool restoreOnRefund = s['refund_restore_coins'] != false;
    final cprCtrl = TextEditingController(
      text: (s['coins_per_rupee'] ?? 10).toString(),
    );
    final opdEarnPctCtrl = TextEditingController(
      text: (s['opd_earning_percentage'] ?? 2).toString(),
    );
    final memEarnPctCtrl = TextEditingController(
      text: (s['member_earning_percentage'] ?? 5).toString(),
    );
    final minCoinsCtrl = TextEditingController(
      text: (s['min_redeem_coins'] ?? 10).toString(),
    );
    final expiryCtrl = TextEditingController(
      text: (s['coin_expiry_days'] ?? '').toString(),
    );
    final promoTitleCtrl = TextEditingController(
      text: (s['promo_offer_title'] ?? '').toString(),
    );
    final promoMultCtrl = TextEditingController(
      text: (s['promo_bonus_multiplier'] ?? 1.0).toString(),
    );
    final excludedKeywordsCtrl = TextEditingController(
      text:
          (s['excluded_item_keywords'] ?? 'Registration Fee, Handling Charge')
              .toString(),
    );

    final rawRules = Map<String, dynamic>.from(
      (s['department_rules'] as Map?) ?? {},
    );
    final deptNames = [
      'Pharmacy',
      'Lab',
      'Consultation',
      'Radiology',
      'IPD',
      'Emergency',
      'OT',
      'Other',
    ];
    final Map<String, Map<String, dynamic>> rules = {
      for (final d in deptNames)
        d: Map<String, dynamic>.from(
          (rawRules[d] as Map?) ??
              {
                'enabled': d != 'Other',
                'opd_min_coins': 10,
                'opd_max_discount_pct': 20,
                'opd_max_discount_amount': 500,
                'member_min_coins': 10,
                'member_max_discount_pct': 100,
                'member_max_discount_amount': 0,
                'member_extra_discount_pct': 0,
                'eligible_categories': ['All'],
              },
        ),
    };

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Hospital-Wide Reward Redemption Settings'),
          content: SizedBox(
            width: 680,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Hospital-Wide Coin Redemption'),
                    value: hospEnabled,
                    onChanged: (v) => setDlg(() => hospEnabled = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Allow Regular OPD Patients to Redeem Coins',
                    ),
                    value: allowOpd,
                    onChanged: (v) => setDlg(() => allowOpd = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Restore Redeemed Coins on Refund / Cancellation',
                    ),
                    value: restoreOnRefund,
                    onChanged: (v) => setDlg(() => restoreOnRefund = v),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: opdEarnPctCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'OPD Earn %',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: memEarnPctCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Membership Earn %',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: cprCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Coins per ₹1 (e.g. 10)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: minCoinsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Default Min Coins',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: expiryCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Coin Expiry (Days, blank=never)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: promoTitleCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Promotional Offer Title (Optional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: promoMultCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Earn Multiplier (e.g. 1.0)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: excludedKeywordsCtrl,
                    decoration: const InputDecoration(
                      labelText:
                          'Excluded Charges (comma-separated, e.g. Registration Fee, Handling Charge)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Department Rules (OPD vs Membership)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  ...deptNames.map((dept) {
                    final r = rules[dept]!;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  dept,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Switch(
                                  value: r['enabled'] == true,
                                  onChanged: (v) =>
                                      setDlg(() => r['enabled'] = v),
                                ),
                              ],
                            ),
                            if (r['enabled'] == true) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: CustomDropdownSearch(
                                      label: 'OPD Limit Mode',
                                      hint: 'Select OPD Limit Mode',
                                      value: (r['opd_limit_mode'] ?? '') ==
                                              'no_limit'
                                          ? 'No Limit'
                                          : ((r['opd_limit_mode'] ?? '') ==
                                                    'percentage'
                                                ? 'Percentage Limit'
                                                : 'Percentage + Amount'),
                                      dropdownItems: const [
                                        'No Limit',
                                        'Percentage Limit',
                                        'Percentage + Amount',
                                      ],
                                      height: 44,
                                      fillColor: const Color(0xFFF1F5F9),
                                      borderColor: Colors.transparent,
                                      focusedBorderColor: AppTheme.primaryColor,
                                      popupBgColor: Colors.white,
                                      onChanged: (v) {
                                        if (v != null) {
                                          setDlg(
                                            () => r['opd_limit_mode'] =
                                                v == 'No Limit'
                                                ? 'no_limit'
                                                : (v == 'Percentage Limit'
                                                      ? 'percentage'
                                                      : 'percentage_and_amount'),
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: CustomDropdownSearch(
                                      label: 'Member Limit Mode',
                                      hint: 'Select Member Limit Mode',
                                      value: (r['member_limit_mode'] ??
                                                  'no_limit') ==
                                              'no_limit'
                                          ? 'No Limit'
                                          : ((r['member_limit_mode'] ?? '') ==
                                                    'percentage'
                                                ? 'Percentage Limit'
                                                : 'Percentage + Amount'),
                                      dropdownItems: const [
                                        'No Limit',
                                        'Percentage Limit',
                                        'Percentage + Amount',
                                      ],
                                      height: 44,
                                      fillColor: const Color(0xFFF1F5F9),
                                      borderColor: Colors.transparent,
                                      focusedBorderColor: AppTheme.primaryColor,
                                      popupBgColor: Colors.white,
                                      onChanged: (v) {
                                        if (v != null) {
                                          setDlg(
                                            () => r['member_limit_mode'] =
                                                v == 'No Limit'
                                                ? 'no_limit'
                                                : (v == 'Percentage Limit'
                                                      ? 'percentage'
                                                      : 'percentage_and_amount'),
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  if ((r['opd_limit_mode'] ?? '') != 'no_limit')
                                    Expanded(
                                      child: TextFormField(
                                        initialValue:
                                            '${r['opd_max_discount_pct'] ?? 20}',
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'OPD Max %',
                                          isDense: true,
                                        ),
                                        onChanged: (v) =>
                                            r['opd_max_discount_pct'] =
                                                double.tryParse(v) ?? 20,
                                      ),
                                    ),
                                  if ((r['opd_limit_mode'] ?? '') ==
                                      'percentage_and_amount') ...[
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextFormField(
                                        initialValue:
                                            '${r['opd_max_discount_amount'] ?? 500}',
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'OPD Max ₹',
                                          isDense: true,
                                        ),
                                        onChanged: (v) =>
                                            r['opd_max_discount_amount'] =
                                                double.tryParse(v) ?? 0,
                                      ),
                                    ),
                                  ],
                                  if ((r['member_limit_mode'] ?? '') !=
                                      'no_limit') ...[
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextFormField(
                                        initialValue:
                                            '${r['member_max_discount_pct'] ?? 100}',
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Member Max %',
                                          isDense: true,
                                        ),
                                        onChanged: (v) =>
                                            r['member_max_discount_pct'] =
                                                double.tryParse(v) ?? 100,
                                      ),
                                    ),
                                  ],
                                  if ((r['member_limit_mode'] ?? '') ==
                                      'percentage_and_amount') ...[
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextFormField(
                                        initialValue:
                                            '${r['member_max_discount_amount'] ?? 0}',
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Member Max ₹',
                                          isDense: true,
                                        ),
                                        onChanged: (v) =>
                                            r['member_max_discount_amount'] =
                                                double.tryParse(v) ?? 0,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      initialValue:
                                          '${r['opd_min_coins'] ?? 10}',
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'OPD Min Coins',
                                        isDense: true,
                                      ),
                                      onChanged: (v) => r['opd_min_coins'] =
                                          int.tryParse(v) ?? 10,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextFormField(
                                      initialValue:
                                          '${r['member_min_coins'] ?? 10}',
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Member Min Coins',
                                        isDense: true,
                                      ),
                                      onChanged: (v) => r['member_min_coins'] =
                                          int.tryParse(v) ?? 10,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: TextFormField(
                                      initialValue:
                                          ((r['eligible_categories']
                                                      as List?) ??
                                                  ['All'])
                                              .join(', '),
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Eligible Categories (comma-separated or All)',
                                        isDense: true,
                                      ),
                                      onChanged: (v) =>
                                          r['eligible_categories'] = v
                                              .split(',')
                                              .map((e) => e.trim())
                                              .where((e) => e.isNotEmpty)
                                              .toList(),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save Settings'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        final updated = await _monthlyMembershipCtrl.updateSettings({
          'hospital_redemption_enabled': hospEnabled,
          'allow_opd_coin_redemption': allowOpd,
          'refund_restore_coins': restoreOnRefund,
          'coins_per_rupee': int.tryParse(cprCtrl.text.trim()) ?? 10,
          'opd_earning_percentage':
              double.tryParse(opdEarnPctCtrl.text.trim()) ?? 2.0,
          'member_earning_percentage':
              double.tryParse(memEarnPctCtrl.text.trim()) ?? 5.0,
          'min_redeem_coins': int.tryParse(minCoinsCtrl.text.trim()) ?? 10,
          'coin_expiry_days': int.tryParse(expiryCtrl.text.trim()),
          'promo_offer_title': promoTitleCtrl.text.trim().isEmpty
              ? null
              : promoTitleCtrl.text.trim(),
          'promo_bonus_multiplier':
              double.tryParse(promoMultCtrl.text.trim()) ?? 1.0,
          'excluded_item_keywords': excludedKeywordsCtrl.text.trim(),
          'department_rules': rules,
        });
        if (!mounted) return;
        setState(() => _monthlyMembershipSettings = updated);
        _showSnack('Hospital-wide redemption settings updated.');
      } catch (e) {
        _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _configureConsultationRewards() async {
    final coinsCtrl = TextEditingController(
      text: (_monthlyMembershipSettings['consultation_required_coins'] ?? 500)
          .toString(),
    );
    final doctorsCtrl = TextEditingController(
      text: (_monthlyMembershipSettings['eligible_doctors'] ?? 'All')
          .toString(),
    );
    final typesCtrl = TextEditingController(
      text: (_monthlyMembershipSettings['eligible_consultation_types'] ?? 'OPD')
          .toString(),
    );

    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Consultation Reward Settings'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: coinsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Coins required per consultation',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: doctorsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Eligible doctor names',
                      helperText: 'Comma-separated names, or All',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: typesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Eligible consultation types',
                      helperText: 'Comma-separated, e.g. OPD, Follow-up',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final requiredCoins = int.tryParse(coinsCtrl.text.trim());
                if (requiredCoins == null || requiredCoins <= 0) {
                  _showSnack(
                    'Enter a positive whole number of coins.',
                    isError: true,
                  );
                  return;
                }
                if (doctorsCtrl.text.trim().isEmpty ||
                    typesCtrl.text.trim().isEmpty) {
                  _showSnack(
                    'Eligible doctors and consultation types are required.',
                    isError: true,
                  );
                  return;
                }
                try {
                  await _monthlyMembershipCtrl.updateSettings({
                    'consultation_required_coins': requiredCoins,
                    'eligible_doctors': doctorsCtrl.text.trim(),
                    'eligible_consultation_types': typesCtrl.text.trim(),
                  });
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext, true);
                  }
                } catch (e) {
                  _showSnack(
                    e.toString().replaceFirst('Exception: ', ''),
                    isError: true,
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (saved == true) {
        _showSnack('Consultation reward settings saved.');
        await _loadAll();
      }
    } finally {
      coinsCtrl.dispose();
      doctorsCtrl.dispose();
      typesCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile =
        widget.isMobile || MediaQuery.of(context).size.width < 900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: Colors.white,
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 24,
            16,
            isMobile ? 16 : 24,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.card_giftcard_rounded,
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
                          'Rewards & Loyalty Programmes',
                          style: TextStyle(
                            fontSize: isMobile ? 19 : 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text(
                          'Two separate programmes: OPD/IPD Patient Payment Rewards & Regular Pharmacy Membership',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondaryColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _loadAll,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.primaryColor,
                    ),
                    tooltip: 'Refresh',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TabBar(
                controller: _tabController,
                isScrollable: isMobile,
                labelColor: AppTheme.primaryColor,
                unselectedLabelColor: AppTheme.textSecondaryColor,
                indicatorColor: AppTheme.primaryColor,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                tabs: const [
                  Tab(
                    icon: Icon(Icons.local_hospital_outlined, size: 17),
                    text: 'OPD/IPD Patient Rewards',
                  ),
                  Tab(
                    icon: Icon(Icons.local_pharmacy_outlined, size: 17),
                    text: 'Regular Pharmacy Membership',
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildPatientRewardsTab(isMobile),
                    _buildPharmacyMembershipTab(isMobile),
                  ],
                ),
        ),
      ],
    );
  }

  // ─── PROGRAMME 1: OPD/IPD PATIENT REWARDS ──────────────────────────────────
  Widget _buildPatientRewardsTab(bool isMobile) {
    final s = Map<String, dynamic>.from(_ptDashboard['summary'] ?? {});
    final accounts = List<Map<String, dynamic>>.from(
      _ptDashboard['accounts'] ?? [],
    );

    final kpis = [
      (
        'Pharmacy Purchases',
        '₹${s['total_eligible_payments'] ?? 0}',
        Icons.payments_outlined,
        Colors.blue,
      ),
      (
        'Coins Earned',
        '${s['total_coins_earned'] ?? 0}',
        Icons.monetization_on_outlined,
        Colors.amber,
      ),
      (
        'Cashback Earned',
        '₹${s['total_cashback_credited'] ?? 0}',
        Icons.account_balance_wallet_outlined,
        Colors.green,
      ),
      (
        'Cashback Redeemed',
        '₹${s['total_cashback_redeemed'] ?? 0}',
        Icons.redeem_rounded,
        Colors.purple,
      ),
      (
        'Available Cashback',
        '₹${s['outstanding_cashback_balance'] ?? 0}',
        Icons.savings_outlined,
        AppTheme.primaryColor,
      ),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Compliance Notice
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: AppTheme.primaryColor,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'OPD/IPD cashback is earned as coins from eligible pharmacy medicine purchases after successful payment and is separate from Regular Pharmacy Membership.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _kpiGrid(kpis, isMobile),
          const SizedBox(height: 16),

          // Lookup Patient Reward Account
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Patient Reward Account Lookup',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _patientSearchCtrl,
                        decoration: InputDecoration(
                          hintText:
                              'Enter Patient ID (e.g. SPMC-PT-26-0001)...',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onSubmitted: (_) =>
                            _openPatientAccount(_patientSearchCtrl.text),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () =>
                          _openPatientAccount(_patientSearchCtrl.text),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Lookup'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Patient-wise Reward History
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Patient-wise Reward Accounts',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _showPtSettingsDialog,
                      icon: const Icon(Icons.settings_outlined, size: 15),
                      label: const Text('OPD/IPD Rules'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (accounts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No OPD/IPD payment rewards recorded yet.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ...accounts.map(
                    (a) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: () => _openPatientAccount(
                        (a['patient_display_id'] ?? a['patient_id']).toString(),
                      ),
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.primaryColor.withValues(
                          alpha: 0.1,
                        ),
                        child: Text(
                          (a['last_category'] ?? 'OP').toString(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                      title: Text(
                        '${a['patient_name']} (${a['patient_display_id']})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        'Pharmacy purchase: ₹${a['total_eligible_payments']} • Earned: ${a['coins_earned_total']} coins / ₹${a['cashback_earned_total']} • Redeemed: ₹${a['cashback_redeemed_total']}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '₹${a['cashback_balance']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF059669),
                            ),
                          ),
                          Text(
                            '${a['coin_balance']} coins',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Audit Trail
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'OPD/IPD Rewards Audit Trail',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                if (_ptAuditLogs.isEmpty)
                  const Text(
                    'No audit logs yet.',
                    style: TextStyle(color: Colors.grey),
                  )
                else
                  ..._ptAuditLogs
                      .take(15)
                      .map(
                        (l) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${l['action']} • ${l['patient_display_id'] ?? 'System'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          subtitle: Text(
                            '${l['reason']} (By ${l['performed_by']})',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── PROGRAMME 2: REGULAR PHARMACY MEMBERSHIP ──────────────────────────────
  Widget _buildPharmacyMembershipTab(bool isMobile) {
    final s = Map<String, dynamic>.from(_phDashboard['summary'] ?? {});
    final kpis = [
      (
        'Registered Members',
        '${_monthlyMemberships.length}',
        Icons.groups_outlined,
        Colors.blue,
      ),
      (
        'Monthly Active Customers',
        '${_monthlyMemberships.where((member) => member['live_status'] == 'Active').length}',
        Icons.person_pin_circle_outlined,
        Colors.green,
      ),
      (
        'Eligible Medicine Purchases',
        '₹${s['total_eligible_medicine_purchases'] ?? 0}',
        Icons.shopping_bag_outlined,
        Colors.teal,
      ),
      (
        'Monthly Points Credited',
        '${s['monthly_points_credited'] ?? 0}',
        Icons.stars_rounded,
        AppTheme.primaryColor,
      ),
      (
        'Points Redeemed',
        '${s['total_points_redeemed'] ?? 0}',
        Icons.redeem_rounded,
        Colors.purple,
      ),
      (
        'Consultation Vouchers (Issued/Used)',
        '${s['consultation_vouchers_issued'] ?? 0} / ${s['consultation_vouchers_used'] ?? 0}',
        Icons.confirmation_number_outlined,
        const Color(0xFFD97706),
      ),
      (
        'Programme Expenses',
        '₹${s['membership_programme_expenses'] ?? 0}',
        Icons.account_balance_outlined,
        Colors.redAccent,
      ),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: _exportCombinedCsv,
                icon: const Icon(Icons.table_view_rounded, size: 16),
                label: const Text('Export Excel (CSV)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  foregroundColor: Colors.white,
                ),
              ),
              OutlinedButton.icon(
                onPressed: _configureMembershipDiscounts,
                icon: const Icon(Icons.percent_rounded, size: 16),
                label: const Text('Membership Discounts'),
              ),
              OutlinedButton.icon(
                onPressed: _configureHospitalRedemptionSettings,
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text('Hospital Redemption Settings'),
              ),
              OutlinedButton.icon(
                onPressed: _showCreateBenefitDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Reward Benefit'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _kpiGrid(kpis, isMobile),
          const SizedBox(height: 16),
          _buildMonthlyMembershipSection(),
          const SizedBox(height: 16),

          // Benefits Catalog
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Configurable Reward Benefits & Consultation Vouchers',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                ..._phBenefits.map(
                  (b) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${b['title']} (${b['points_required']} pts)',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      '${b['benefit_type']} • Value ₹${b['discount_value']} • Valid ${b['validity_days']} days',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: Switch(
                      value: b['is_active'] == true,
                      onChanged: (_) async {
                        await _phCtrl.toggleBenefit(
                          int.parse(b['id'].toString()),
                        );
                        _loadAll();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Membership Discount Usage Report (Pharmacy & Lab)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Membership Discount Usage Report (Pharmacy & Lab)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                if (((_membershipDiscountReport['summary'] as List?) ?? [])
                    .isEmpty)
                  const Text(
                    'No membership discounts applied yet.',
                    style: TextStyle(color: Colors.grey),
                  )
                else
                  ...((_membershipDiscountReport['summary'] as List?) ?? [])
                      .map(
                        (m) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${m['department']} • ${m['applied_count']} discounted bills',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Original Total: ₹${m['original_total']} | Reversed: ${m['reversed_count'] ?? 0}',
                          ),
                          trailing: Text(
                            '-₹${m['total_discount_given']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.teal,
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Department-Wise Earning & Redemption Report
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Department-Wise Reward Coin Redemption Report',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                if (((_departmentReports['departments'] as List?) ?? [])
                    .isEmpty)
                  const Text(
                    'No department redemptions recorded yet.',
                    style: TextStyle(color: Colors.grey),
                  )
                else
                  ...((_departmentReports['departments'] as List?) ?? []).map(
                    (d) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${d['department']} • ${d['redemption_count']} redemptions',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Member: ${d['member_redemptions'] ?? 0} | OPD: ${d['opd_redemptions'] ?? 0} | Reversed: ${d['reversed_count'] ?? 0}',
                      ),
                      trailing: Text(
                        '${d['coins_redeemed']} Coins (₹${d['discount_rupees']})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Voucher Tracking
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Issued Vouchers Tracking (Issue, Book, Use, Cancel)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                if (_phVouchers.isEmpty)
                  const Text(
                    'No vouchers issued yet.',
                    style: TextStyle(color: Colors.grey),
                  )
                else
                  ..._phVouchers
                      .take(25)
                      .map(
                        (v) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${v['voucher_code']} • ${v['benefit_title']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                          subtitle: Text(
                            '${v['customer_name']} (${v['membership_id']}) • Status: ${v['status']}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          trailing:
                              (v['status'] == 'Issued' ||
                                  v['status'] == 'Booked')
                              ? PopupMenuButton<String>(
                                  onSelected: (st) async {
                                    await _phCtrl.updateVoucherStatus(
                                      int.parse(v['id'].toString()),
                                      status: st,
                                      performedBy: _adminName(),
                                    );
                                    _showSnack('Voucher marked $st');
                                    _loadAll();
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'Booked',
                                      child: Text('Mark Booked'),
                                    ),
                                    PopupMenuItem(
                                      value: 'Used',
                                      child: Text('Mark Used'),
                                    ),
                                    PopupMenuItem(
                                      value: 'Cancelled',
                                      child: Text('Cancel & Refund Points'),
                                    ),
                                  ],
                                )
                              : Chip(
                                  label: Text(
                                    v['status'].toString(),
                                    style: const TextStyle(fontSize: 10.5),
                                  ),
                                ),
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyMembershipSection() {
    final validity =
        _monthlyMembershipSettings['membership_validity_days'] ?? 30;

    String dateString(dynamic value) {
      final parsed = DateTime.tryParse(value?.toString() ?? '');
      return parsed == null
          ? '—'
          : DateFormat('dd MMM yyyy').format(parsed.toLocal());
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Monthly Pharmacy Membership',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              FilledButton.icon(
                onPressed: _registerMonthlyMember,
                icon: const Icon(Icons.person_add_alt_1, size: 17),
                label: const Text('Register Member'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('One free plan • $validity-day validity • No payment required'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _configureConsultationRewards,
            icon: const Icon(Icons.settings_outlined, size: 17),
            label: const Text('Configure consultation rewards'),
          ),
          const SizedBox(height: 8),
          Text(
            'Benefits: ${_monthlyMembershipSettings['earning_percentage'] ?? 2}% cashback coins on eligible paid medicine purchases; redeem coins on pharmacy purchases; eligible free consultations when enabled by Admin.',
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const Divider(height: 20),
          const Text(
            'Membership List',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          if (_monthlyMemberships.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No monthly members registered yet.'),
            )
          else
            ..._monthlyMemberships.map((member) {
              final active = member['live_status'] == 'Active';
              final membershipId = member['membership_code']?.toString() ?? '—';
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  active ? Icons.verified_user_outlined : Icons.schedule,
                  color: active
                      ? Colors.green.shade700
                      : Colors.orange.shade700,
                ),
                title: Text(
                  '${member['patient_name'] ?? 'Patient'} • $membershipId',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Patient ID: ${member['patient_display_id'] ?? member['patient_id']}'
                  ' • Mobile: ${member['patient_phone'] ?? '—'}'
                  ' • Start: ${dateString(member['activated_at'])}'
                  ' • Expiry: ${dateString(member['expires_at'])}'
                  ' • ${active ? 'Active' : 'Expired'}',
                ),
                trailing: active
                    ? const Chip(label: Text('Active'))
                    : const Chip(label: Text('Expired')),
              );
            }),
        ],
      ),
    );
  }

  Widget _kpiGrid(List<(String, String, IconData, Color)> kpis, bool isMobile) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final int cols = isMobile ? 2 : 4;
        final double w = (constraints.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: kpis.map((k) {
            return Container(
              width: w,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          k.$1,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(k.$3, size: 17, color: k.$4),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    k.$2,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Future<void> _openPatientAccount(String key) async {
    if (key.trim().isEmpty) return;
    try {
      final data = await _ptCtrl.fetchPatientAccount(key);
      if (!mounted) return;
      final a = Map<String, dynamic>.from(data['account'] ?? {});
      final history = List<Map<String, dynamic>>.from(data['history'] ?? []);
      final redeemCtrl = TextEditingController();

      showDialog(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text('${a['patient_name']} (${a['patient_display_id']})'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Chip(label: Text('Category: ${a['last_category']}')),
                      Chip(
                        label: Text('Paid: ₹${a['total_eligible_payments']}'),
                      ),
                      Chip(
                        label: Text(
                          'Cashback Earned: ₹${a['cashback_earned_total']}',
                        ),
                      ),
                      Chip(
                        label: Text('Coins Earned: ${a['coins_earned_total']}'),
                      ),
                      Chip(
                        label: Text(
                          'Available: ₹${a['cashback_balance']} (${a['coin_balance']} coins)',
                        ),
                      ),
                      Chip(
                        label: Text(
                          'Redeemed: ₹${a['cashback_redeemed_total']}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: redeemCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Redeem Cashback (₹)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () async {
                          final amt =
                              double.tryParse(redeemCtrl.text.trim()) ?? 0;
                          if (amt <= 0) return;
                          try {
                            await _ptCtrl.redeemCashback(
                              patientId: int.parse(a['patient_id'].toString()),
                              cashbackAmount: amt,
                              performedBy: _adminName(),
                            );
                            if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                            _showSnack('Cashback redeemed!');
                            _loadAll();
                          } catch (e) {
                            _showSnack(
                              e.toString().replaceAll('Exception: ', ''),
                              isError: true,
                            );
                          }
                        },
                        child: const Text('Redeem'),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  const Text(
                    'Transaction History',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (history.isEmpty)
                    const Text(
                      'No reward transactions yet.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    )
                  else
                    ...history.map(
                      (h) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${h['transaction_type']} (${h['category']}) • ₹${h['cashback_amount']} (${h['points']} pts)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          h['notes']?.toString() ?? '',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
    }
  }

  void _showPtSettingsDialog() {
    final pctCtrl = TextEditingController(
      text: (_ptSettings['cashback_percentage'] ?? 2.0).toString(),
    );
    final minPayCtrl = TextEditingController(
      text: (_ptSettings['min_payment_amount'] ?? 0).toString(),
    );
    final coinsPerRupeeCtrl = TextEditingController(
      text: (_ptSettings['coins_per_rupee'] ?? 10).toString(),
    );
    final maxRedemptionCtrl = TextEditingController(
      text: (_ptSettings['max_redemption_percentage'] ?? 50).toString(),
    );
    final expiryCtrl = TextEditingController(
      text: (_ptSettings['coin_expiry_days'] ?? '').toString(),
    );
    final rawEligible = _ptSettings['eligible_categories'];
    final eligible = rawEligible is List
        ? rawEligible.map((value) => value.toString().toUpperCase()).toSet()
        : <String>{'OP', 'IP'};
    bool opdEligible = eligible.contains('OP') || eligible.contains('OPD');
    bool ipdEligible = eligible.contains('IP') || eligible.contains('IPD');
    bool rewardsEnabled = _ptSettings['is_enabled'] ?? true;

    showDialog(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('OPD/IPD Coin Cashback Settings'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: pctCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Cashback earning percentage',
                    ),
                  ),
                  TextField(
                    controller: coinsPerRupeeCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Coins per ₹1',
                    ),
                  ),
                  TextField(
                    controller: minPayCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Minimum pharmacy purchase (₹)',
                    ),
                  ),
                  TextField(
                    controller: maxRedemptionCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Maximum redemption percentage of bill',
                    ),
                  ),
                  TextField(
                    controller: expiryCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Coin expiry in days (blank = never)',
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: opdEligible,
                    title: const Text('OPD patients eligible'),
                    onChanged: (v) => setDlg(() => opdEligible = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: ipdEligible,
                    title: const Text('IPD patients eligible'),
                    onChanged: (v) => setDlg(() => ipdEligible = v ?? false),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: rewardsEnabled,
                    title: const Text('Enable OPD/IPD rewards'),
                    onChanged: (v) => setDlg(() => rewardsEnabled = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!opdEligible && !ipdEligible) {
                  _showSnack(
                    'Select at least one eligible patient type.',
                    isError: true,
                  );
                  return;
                }
                final earningPercentage = double.tryParse(pctCtrl.text);
                final coinsPerRupee = int.tryParse(coinsPerRupeeCtrl.text);
                final minimumPurchase = double.tryParse(minPayCtrl.text);
                final maximumRedemption = double.tryParse(
                  maxRedemptionCtrl.text,
                );
                final expiryDays = expiryCtrl.text.trim().isEmpty
                    ? null
                    : int.tryParse(expiryCtrl.text.trim());
                if (earningPercentage == null ||
                    coinsPerRupee == null ||
                    minimumPurchase == null ||
                    maximumRedemption == null ||
                    (expiryCtrl.text.trim().isNotEmpty && expiryDays == null)) {
                  _showSnack(
                    'Enter valid numeric reward settings.',
                    isError: true,
                  );
                  return;
                }
                try {
                  await _ptCtrl.updateSettings({
                    'cashback_percentage': earningPercentage,
                    'coins_per_rupee': coinsPerRupee,
                    'min_payment_amount': minimumPurchase,
                    'max_redemption_percentage': maximumRedemption,
                    'coin_expiry_days': expiryDays,
                    'eligible_categories': [
                      if (opdEligible) 'OP',
                      if (ipdEligible) 'IP',
                    ],
                    'is_enabled': rewardsEnabled,
                    'updated_by': _adminName(),
                  });
                  if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                  _showSnack('OPD/IPD coin cashback settings saved!');
                  _loadAll();
                } catch (e) {
                  _showSnack(
                    e.toString().replaceAll('Exception: ', ''),
                    isError: true,
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateBenefitDialog() {
    final titleCtrl = TextEditingController();
    final ptsCtrl = TextEditingController(text: '250');
    final valCtrl = TextEditingController(text: '300');
    String type = 'FREE_CONSULTATION';

    showDialog(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Pharmacy Reward Benefit'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(label: AppTheme.requiredLabel('Benefit Title *')),
              ),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'Benefit Type'),
                items: const [
                  DropdownMenuItem(
                    value: 'PHARMACY_DISCOUNT',
                    child: Text('Pharmacy Discount'),
                  ),
                  DropdownMenuItem(
                    value: 'FREE_CONSULTATION',
                    child: Text('Free Doctor Consultation Voucher'),
                  ),
                  DropdownMenuItem(
                    value: 'SERVICE_DISCOUNT',
                    child: Text('Hospital Service Discount'),
                  ),
                  DropdownMenuItem(
                    value: 'OTHER',
                    child: Text('Other Benefit'),
                  ),
                ],
                onChanged: (v) => setDlg(() => type = v ?? 'OTHER'),
              ),
              TextField(
                controller: ptsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Points Required'),
              ),
              TextField(
                controller: valCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Benefit Value (₹)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                await _phCtrl.createBenefit({
                  'title': titleCtrl.text.trim(),
                  'benefit_type': type,
                  'points_required': int.tryParse(ptsCtrl.text) ?? 100,
                  'discount_value': double.tryParse(valCtrl.text) ?? 0,
                });
                if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                _showSnack('Benefit added!');
                _loadAll();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportCombinedCsv() async {
    final ptS = Map<String, dynamic>.from(_ptDashboard['summary'] ?? {});
    final phS = Map<String, dynamic>.from(_phDashboard['summary'] ?? {});
    final buf = StringBuffer();
    buf.writeln('Programme,Metric,Value');
    buf.writeln(
      'OPD/IPD Patient Rewards,Eligible Payments,"${ptS['total_eligible_payments'] ?? 0}"',
    );
    buf.writeln(
      'OPD/IPD Patient Rewards,Cashback Credited,"${ptS['total_cashback_credited'] ?? 0}"',
    );
    buf.writeln(
      'OPD/IPD Patient Rewards,Coins Earned,"${ptS['total_coins_earned'] ?? 0}"',
    );
    buf.writeln(
      'OPD/IPD Patient Rewards,Rewards Redeemed,"${ptS['total_cashback_redeemed'] ?? 0}"',
    );
    buf.writeln(
      'Regular Pharmacy Membership,Registered Members,"${phS['total_members'] ?? 0}"',
    );
    buf.writeln(
      'Regular Pharmacy Membership,Monthly Active Customers,"${phS['monthly_active_customers'] ?? 0}"',
    );
    buf.writeln(
      'Regular Pharmacy Membership,Eligible Medicine Purchases,"${phS['total_eligible_medicine_purchases'] ?? 0}"',
    );
    buf.writeln(
      'Regular Pharmacy Membership,Monthly Points Credited,"${phS['monthly_points_credited'] ?? 0}"',
    );
    buf.writeln(
      'Regular Pharmacy Membership,Points Redeemed,"${phS['total_points_redeemed'] ?? 0}"',
    );
    buf.writeln(
      'Regular Pharmacy Membership,Consultation Vouchers Issued/Used,"${phS['consultation_vouchers_issued'] ?? 0} / ${phS['consultation_vouchers_used'] ?? 0}"',
    );
    buf.writeln(
      'Regular Pharmacy Membership,Programme Expenses,"${phS['membership_programme_expenses'] ?? 0}"',
    );
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    _showSnack(
      'Combined Rewards Excel/CSV report copied to clipboard! (${DateFormat('dd MMM yyyy').format(DateTime.now())})',
    );
  }
}
