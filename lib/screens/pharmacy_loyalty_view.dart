import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../controllers/loyalty_coins_controller.dart';
import '../controllers/pharmacy_loyalty_controller.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/custom_dropdown_search.dart';
import '../widgets/monthly_membership_registration_dialog.dart';

class PharmacyLoyaltyView extends StatefulWidget {
  final bool isMobile;
  const PharmacyLoyaltyView({super.key, this.isMobile = false});

  @override
  State<PharmacyLoyaltyView> createState() => _PharmacyLoyaltyViewState();
}

class _PharmacyLoyaltyViewState extends State<PharmacyLoyaltyView>
    with SingleTickerProviderStateMixin {
  final LoyaltyCoinsController _coinsCtrl = LoyaltyCoinsController();
  final PharmacyLoyaltyController _rxCtrl = PharmacyLoyaltyController();
  late TabController _tabController;
  Timer? _balanceRefreshTimer;

  bool _isLoading = true;
  bool _isRefreshingBalances = false;
  String? _balanceRefreshError;
  List<Map<String, dynamic>> _memberships = [];
  Map<String, dynamic> _adminDashboard = {};
  Map<String, dynamic> _settings = {};
  List<Map<String, dynamic>> _consultationRedemptions = [];
  List<Map<String, dynamic>> _rxPurchases = [];

  final TextEditingController _searchCtrl = TextEditingController();

  // Settings controllers
  final TextEditingController _regFeeCtrl = TextEditingController();
  final TextEditingController _validityCtrl = TextEditingController();
  final TextEditingController _bonusCoinsCtrl = TextEditingController();
  final TextEditingController _consultCoinsCtrl = TextEditingController();
  final TextEditingController _consultRefundPctCtrl = TextEditingController();
  final TextEditingController _eligibleDoctorsCtrl = TextEditingController();
  final TextEditingController _eligibleTypesCtrl = TextEditingController();
  bool _isEnabled = true;

  // Hospital-wide Coin Earning & Redemption controls
  bool _hospRedemptionEnabled = true;
  bool _allowOpdRedemption = true;
  bool _refundRestoreCoins = true;
  final TextEditingController _opdEarnPctCtrl = TextEditingController();
  final TextEditingController _memEarnPctCtrl = TextEditingController();
  final TextEditingController _coinsPerRupeeCtrl = TextEditingController();
  final TextEditingController _minRedeemCoinsCtrl = TextEditingController();
  final TextEditingController _coinExpiryDaysCtrl = TextEditingController();
  final TextEditingController _promoTitleCtrl = TextEditingController();
  final TextEditingController _promoMultCtrl = TextEditingController();
  final TextEditingController _excludedKeywordsCtrl = TextEditingController();
  Map<String, Map<String, dynamic>> _departmentRules = {};

  // Membership-Based Discount controls (Pharmacy & Lab)
  bool _phDiscEnabled = true;
  bool _labDiscEnabled = true;
  bool _allowCoinStacking = true;
  final TextEditingController _phDiscPctCtrl = TextEditingController();
  final TextEditingController _phDiscMaxCtrl = TextEditingController();
  final TextEditingController _phMinBillCtrl = TextEditingController();
  final TextEditingController _phExclItemsCtrl = TextEditingController();
  final TextEditingController _phExclCatsCtrl = TextEditingController();
  final TextEditingController _labDiscPctCtrl = TextEditingController();
  final TextEditingController _labPkgDiscPctCtrl = TextEditingController();
  final TextEditingController _labDiscMaxCtrl = TextEditingController();
  final TextEditingController _labMinBillCtrl = TextEditingController();
  final TextEditingController _labExclItemsCtrl = TextEditingController();
  final TextEditingController _labExclCatsCtrl = TextEditingController();
  final TextEditingController _memPromoPctCtrl = TextEditingController();
  final TextEditingController _memValidFromCtrl = TextEditingController();
  final TextEditingController _memValidUntilCtrl = TextEditingController();

  bool _isAdminRole() {
    final role = Provider.of<AuthProvider>(context, listen: false).user?.role;
    return role == 'Admin' || role == 'Super Admin';
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _isAdminRole() ? 4 : 3, vsync: this);
    _loadAll();
    _balanceRefreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _refreshBalances(),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _balanceRefreshTimer?.cancel();
    _searchCtrl.dispose();
    _regFeeCtrl.dispose();
    _validityCtrl.dispose();
    _bonusCoinsCtrl.dispose();
    _consultCoinsCtrl.dispose();
    _consultRefundPctCtrl.dispose();
    _eligibleDoctorsCtrl.dispose();
    _eligibleTypesCtrl.dispose();
    _opdEarnPctCtrl.dispose();
    _memEarnPctCtrl.dispose();
    _coinsPerRupeeCtrl.dispose();
    _minRedeemCoinsCtrl.dispose();
    _coinExpiryDaysCtrl.dispose();
    _promoTitleCtrl.dispose();
    _promoMultCtrl.dispose();
    _excludedKeywordsCtrl.dispose();
    _phDiscPctCtrl.dispose();
    _phDiscMaxCtrl.dispose();
    _phMinBillCtrl.dispose();
    _phExclItemsCtrl.dispose();
    _phExclCatsCtrl.dispose();
    _labDiscPctCtrl.dispose();
    _labPkgDiscPctCtrl.dispose();
    _labDiscMaxCtrl.dispose();
    _labMinBillCtrl.dispose();
    _labExclItemsCtrl.dispose();
    _labExclCatsCtrl.dispose();
    _memPromoPctCtrl.dispose();
    _memValidFromCtrl.dispose();
    _memValidUntilCtrl.dispose();
    super.dispose();
  }

  String _staffName() {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    return user?.rawFullname ?? user?.fullname ?? 'Pharmacy Staff';
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.dangerColor : Colors.green.shade700,
      ),
    );
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _coinsCtrl.fetchMemberships(search: _searchCtrl.text),
        _coinsCtrl.fetchAdminDashboard(),
        _coinsCtrl.fetchSettings(),
        _coinsCtrl.fetchConsultationRedemptions(),
        _rxCtrl.fetchPrescriptionPurchases(),
      ]);
      if (!mounted) return;
      final s = results[2] as Map<String, dynamic>;
      setState(() {
        _memberships = results[0] as List<Map<String, dynamic>>;
        _adminDashboard = results[1] as Map<String, dynamic>;
        _settings = s;
        _consultationRedemptions = results[3] as List<Map<String, dynamic>>;
        _rxPurchases = results[4] as List<Map<String, dynamic>>;

        _regFeeCtrl.text = (s['membership_registration_fee'] ?? 0).toString();
        _validityCtrl.text = (s['membership_validity_days'] ?? 30).toString();
        _bonusCoinsCtrl.text = (s['consecutive_bonus_coins'] ?? 100).toString();
        _consultCoinsCtrl.text = (s['consultation_required_coins'] ?? 500)
            .toString();
        _consultRefundPctCtrl.text =
            (s['consultation_cancellation_refund_percentage'] ?? 100)
                .toString();
        _eligibleDoctorsCtrl.text = (s['eligible_doctors'] ?? 'All').toString();
        _eligibleTypesCtrl.text = (s['eligible_consultation_types'] ?? 'OPD')
            .toString();
        _isEnabled = s['is_enabled'] != false;

        _hospRedemptionEnabled = s['hospital_redemption_enabled'] != false;
        _allowOpdRedemption = s['allow_opd_coin_redemption'] != false;
        _refundRestoreCoins = s['refund_restore_coins'] != false;
        _opdEarnPctCtrl.text = (s['opd_earning_percentage'] ?? 2).toString();
        _memEarnPctCtrl.text = (s['member_earning_percentage'] ?? 5).toString();
        _coinsPerRupeeCtrl.text = (s['coins_per_rupee'] ?? 10).toString();
        _minRedeemCoinsCtrl.text = (s['min_redeem_coins'] ?? 10).toString();
        _coinExpiryDaysCtrl.text = (s['coin_expiry_days'] ?? '').toString();
        _promoTitleCtrl.text = (s['promo_offer_title'] ?? '').toString();
        _promoMultCtrl.text = (s['promo_bonus_multiplier'] ?? 1.0).toString();
        _excludedKeywordsCtrl.text =
            (s['excluded_item_keywords'] ??
                    'Registration Fee, Handling Charge')
                .toString();

        final rawRules = Map<String, dynamic>.from(
          (s['department_rules'] as Map?) ?? {},
        );
        const deptNames = [
          'Pharmacy',
          'Lab',
          'Consultation',
          'Radiology',
          'IPD',
          'Emergency',
          'OT',
          'Other',
        ];
        _departmentRules = {
          for (final d in deptNames)
            d: Map<String, dynamic>.from(
              (rawRules[d] as Map?) ??
                  {
                    'enabled': d != 'Other',
                    'opd_limit_mode': 'percentage_and_amount',
                    'member_limit_mode': 'no_limit',
                    'opd_min_coins': 10,
                    'opd_max_discount_pct': 20,
                    'opd_max_discount_amount': 500,
                    'member_min_coins': 10,
                    'member_max_discount_pct': 100,
                    'member_max_discount_amount': 0,
                    'eligible_categories': ['All'],
                  },
            ),
        };

        final mCfg = Map<String, dynamic>.from(
          (s['membership_discount_config'] as Map?) ?? {},
        );
        _phDiscEnabled = mCfg['pharmacy_enabled'] != false;
        _labDiscEnabled = mCfg['lab_enabled'] != false;
        _allowCoinStacking = mCfg['allow_stacking_with_coins'] != false;
        _phDiscPctCtrl.text = (mCfg['pharmacy_discount_pct'] ?? 5).toString();
        _phDiscMaxCtrl.text =
            (mCfg['pharmacy_max_discount_amount'] ?? 500).toString();
        _phMinBillCtrl.text =
            (mCfg['pharmacy_min_bill_amount'] ?? 100).toString();
        _phExclItemsCtrl.text =
            ((mCfg['pharmacy_excluded_items'] as List?) ?? []).join(', ');
        _phExclCatsCtrl.text =
            ((mCfg['pharmacy_excluded_categories'] as List?) ?? []).join(', ');
        _labDiscPctCtrl.text = (mCfg['lab_discount_pct'] ?? 10).toString();
        _labPkgDiscPctCtrl.text =
            (mCfg['lab_package_discount_pct'] ?? 10).toString();
        _labDiscMaxCtrl.text =
            (mCfg['lab_max_discount_amount'] ?? 1000).toString();
        _labMinBillCtrl.text = (mCfg['lab_min_bill_amount'] ?? 500).toString();
        _labExclItemsCtrl.text =
            ((mCfg['lab_excluded_items'] as List?) ?? []).join(', ');
        _labExclCatsCtrl.text =
            ((mCfg['lab_excluded_categories'] as List?) ?? []).join(', ');
        _memPromoPctCtrl.text = (mCfg['promo_discount_pct'] ?? 0).toString();
        _memValidFromCtrl.text = (mCfg['offer_valid_from'] ?? '').toString();
        _memValidUntilCtrl.text = (mCfg['offer_valid_until'] ?? '').toString();
      });
    } catch (e) {
      _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshBalances() async {
    if (!mounted || _isLoading || _isRefreshingBalances) return;
    _isRefreshingBalances = true;
    try {
      final results = await Future.wait([
        _coinsCtrl.fetchMemberships(search: _searchCtrl.text),
        _coinsCtrl.fetchAdminDashboard(),
        _coinsCtrl.fetchConsultationRedemptions(),
        _rxCtrl.fetchPrescriptionPurchases(),
      ]);
      if (!mounted) return;
      setState(() {
        _memberships = results[0] as List<Map<String, dynamic>>;
        _adminDashboard = results[1] as Map<String, dynamic>;
        _consultationRedemptions = results[2] as List<Map<String, dynamic>>;
        _rxPurchases = results[3] as List<Map<String, dynamic>>;
      });
      _balanceRefreshError = null;
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      if (mounted && _balanceRefreshError != message) {
        _balanceRefreshError = message;
        _showSnack(
          'Unable to refresh reward balances: $message',
          isError: true,
        );
      }
    } finally {
      _isRefreshingBalances = false;
    }
  }

  Future<void> _activateOrRenew(String patientMobile) async {
    await _showRegistrationDialog(initialPatientMobile: patientMobile);
  }

  Future<void> _showRegistrationDialog({String? initialPatientMobile}) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => MonthlyMembershipRegistrationDialog(
        controller: _coinsCtrl,
        settings: _settings,
        performedBy: _staffName(),
        initialPatientMobile: initialPatientMobile,
      ),
    );
    if (result == null) return;
    _showSnack('Membership ${result['membership_code']} is active.');
    await _loadAll();
  }

  Future<void> _saveSettings() async {
    try {
      List<String> splitCsv(String raw) => raw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      await _coinsCtrl.updateSettings({
        'membership_registration_fee':
            double.tryParse(_regFeeCtrl.text.trim()) ?? 0,
        'membership_validity_days':
            int.tryParse(_validityCtrl.text.trim()) ?? 30,
        'consecutive_bonus_coins':
            int.tryParse(_bonusCoinsCtrl.text.trim()) ?? 100,
        'consultation_required_coins':
            int.tryParse(_consultCoinsCtrl.text.trim()) ?? 500,
        'consultation_cancellation_refund_percentage':
            double.tryParse(_consultRefundPctCtrl.text.trim()) ?? 100,
        'eligible_doctors': _eligibleDoctorsCtrl.text.trim(),
        'eligible_consultation_types': _eligibleTypesCtrl.text.trim(),
        'is_enabled': _isEnabled,
        'hospital_redemption_enabled': _hospRedemptionEnabled,
        'allow_opd_coin_redemption': _allowOpdRedemption,
        'refund_restore_coins': _refundRestoreCoins,
        'opd_earning_percentage':
            double.tryParse(_opdEarnPctCtrl.text.trim()) ?? 2.0,
        'member_earning_percentage':
            double.tryParse(_memEarnPctCtrl.text.trim()) ?? 5.0,
        'coins_per_rupee': int.tryParse(_coinsPerRupeeCtrl.text.trim()) ?? 10,
        'min_redeem_coins':
            int.tryParse(_minRedeemCoinsCtrl.text.trim()) ?? 10,
        'coin_expiry_days': int.tryParse(_coinExpiryDaysCtrl.text.trim()),
        'promo_offer_title': _promoTitleCtrl.text.trim().isEmpty
            ? null
            : _promoTitleCtrl.text.trim(),
        'promo_bonus_multiplier':
            double.tryParse(_promoMultCtrl.text.trim()) ?? 1.0,
        'excluded_item_keywords': _excludedKeywordsCtrl.text.trim(),
        'department_rules': _departmentRules,
        'membership_discount_config': {
          'pharmacy_enabled': _phDiscEnabled,
          'pharmacy_discount_pct':
              double.tryParse(_phDiscPctCtrl.text.trim()) ?? 5,
          'pharmacy_max_discount_amount':
              double.tryParse(_phDiscMaxCtrl.text.trim()) ?? 500,
          'pharmacy_min_bill_amount':
              double.tryParse(_phMinBillCtrl.text.trim()) ?? 100,
          'pharmacy_apply_to_all': true,
          'pharmacy_excluded_items': splitCsv(_phExclItemsCtrl.text),
          'pharmacy_excluded_categories': splitCsv(_phExclCatsCtrl.text),
          'lab_enabled': _labDiscEnabled,
          'lab_discount_pct':
              double.tryParse(_labDiscPctCtrl.text.trim()) ?? 10,
          'lab_package_discount_pct':
              double.tryParse(_labPkgDiscPctCtrl.text.trim()) ?? 10,
          'lab_max_discount_amount':
              double.tryParse(_labDiscMaxCtrl.text.trim()) ?? 1000,
          'lab_min_bill_amount':
              double.tryParse(_labMinBillCtrl.text.trim()) ?? 500,
          'lab_apply_to_all': true,
          'lab_excluded_items': splitCsv(_labExclItemsCtrl.text),
          'lab_excluded_categories': splitCsv(_labExclCatsCtrl.text),
          'allow_stacking_with_coins': _allowCoinStacking,
          'promo_discount_pct':
              double.tryParse(_memPromoPctCtrl.text.trim()) ?? 0,
          'offer_valid_from': _memValidFromCtrl.text.trim().isEmpty
              ? null
              : _memValidFromCtrl.text.trim(),
          'offer_valid_until': _memValidUntilCtrl.text.trim().isEmpty
              ? null
              : _memValidUntilCtrl.text.trim(),
        },
      });
      _showSnack('All programme settings updated!');
      await _loadAll();
    } catch (e) {
      _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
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
            8,
            isMobile ? 16 : 24,
            0,
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: Colors.green.shade800,
            unselectedLabelColor: AppTheme.textSecondaryColor,
            indicatorColor: Colors.green.shade700,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
            tabs: [
              const Tab(
                icon: Icon(Icons.card_membership_outlined, size: 17),
                text: 'Members',
              ),
              const Tab(
                icon: Icon(Icons.receipt_long_outlined, size: 17),
                text: 'Purchase History',
              ),
              const Tab(
                icon: Icon(Icons.medical_services_outlined, size: 17),
                text: 'Free Consultations',
              ),
              if (_isAdminRole())
                const Tab(
                  icon: Icon(Icons.tune_outlined, size: 17),
                  text: 'Programme Settings',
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
                    _buildMembershipsTab(isMobile),
                    _buildMonthlyRewardsTab(isMobile),
                    _buildConsultationsTab(isMobile),
                    if (_isAdminRole()) _buildSettingsTab(isMobile),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildMembershipsTab(bool isMobile) {
    final summary = (_adminDashboard['summary'] as Map<String, dynamic>?) ?? {};
    final currencyFmt = NumberFormat.currency(symbol: '₹', decimalDigits: 2);
    final coinsPerRupee =
        int.tryParse((_settings['coins_per_rupee'] ?? 10).toString()) ?? 10;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final int cols = isMobile ? 2 : 4;
              final double cardW =
                  (constraints.maxWidth - (cols - 1) * 12) / cols;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _kpiCard(
                    'Active/Total Members',
                    '${_memberships.length}',
                    Icons.people_outline,
                    Colors.green,
                    width: cardW,
                  ),
                  _kpiCard(
                    'Total Coins Issued',
                    '${summary['total_coins_issued'] ?? 0}',
                    Icons.monetization_on_outlined,
                    Colors.teal,
                    width: cardW,
                  ),
                  _kpiCard(
                    'Total Coins Redeemed',
                    '${summary['total_coins_redeemed'] ?? 0}',
                    Icons.redeem_outlined,
                    Colors.indigo,
                    width: cardW,
                  ),
                  _kpiCard(
                    'Outstanding Liability',
                    currencyFmt.format(
                      double.tryParse(
                            (summary['outstanding_liability_rupees'] ?? 0)
                                .toString(),
                          ) ??
                          0,
                    ),
                    Icons.account_balance_wallet_outlined,
                    Colors.orange,
                    width: cardW,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Monthly membership registration and renewal
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Free Pharmacy Membership',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () => _showRegistrationDialog(),
                    icon: const Icon(Icons.person_add_alt_1, size: 18),
                    label: const Text('Register Member'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Search Members
          TextField(
            controller: _searchCtrl,
            onSubmitted: (_) => _loadAll(),
            decoration: InputDecoration(
              hintText: 'Search members by Patient ID, Name, or Phone...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _loadAll,
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),

          if (_memberships.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No Monthly Medicine Loyalty members registered yet.',
                  ),
                ),
              ),
            )
          else
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: MediaQuery.of(context).size.width - (isMobile ? 32 : 48),
                  ),
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(
                      const Color(0xFFF8FAFC),
                    ),
                    dataRowMinHeight: 52,
                    dataRowMaxHeight: 60,
                    columnSpacing: 24,
                    horizontalMargin: 16,
                    columns: const [
                      DataColumn(label: Text('Patient Name')),
                      DataColumn(label: Text('Patient ID')),
                      DataColumn(label: Text('Membership ID')),
                      DataColumn(label: Text('Mobile')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Coins Balance'), numeric: true),
                      DataColumn(label: Text('Coins Earned'), numeric: true),
                      DataColumn(label: Text('Coins Redeemed'), numeric: true),
                    ],
                    rows: _memberships.map((m) {
                      final isActive =
                          (m['live_status'] ?? 'Expired') == 'Active';
                      final coins =
                          int.tryParse((m['coin_balance'] ?? 0).toString()) ??
                          0;
                      final rupeeVal = coins / coinsPerRupee;
                      final earned = m['total_coins_earned'] ?? 0;
                      final redeemed = m['total_coins_redeemed'] ?? 0;

                      return DataRow(
                        cells: [
                          DataCell(
                            Text(
                              '${m['patient_name'] ?? 'Patient'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              '${m['patient_display_id'] ?? m['patient_id'] ?? '—'}',
                            ),
                          ),
                          DataCell(
                            Text('${m['membership_code'] ?? '—'}'),
                          ),
                          DataCell(
                            Text('${m['patient_phone'] ?? '—'}'),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? Colors.blue.shade50
                                    : Colors.red.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${m['live_status'] ?? (isActive ? 'Active' : 'Inactive')}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isActive
                                      ? Colors.blue.shade800
                                      : Colors.red.shade700,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              '$coins (${currencyFmt.format(rupeeVal)})',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade800,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              '$earned',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.green.shade700,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              '$redeemed',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.purple.shade700,
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMonthlyRewardsTab(bool isMobile) {
    final currencyFmt = NumberFormat.currency(symbol: '₹', decimalDigits: 2);
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Text(
              'Earning Rule: ${_settings['earning_percentage'] ?? 2}% cashback on eligible paid pharmacy bills (${_settings['coins_per_rupee'] ?? 10} Coins = ₹1) + ${_settings['consecutive_bonus_coins'] ?? 100} bonus coins for consecutive monthly purchases.',
              style: TextStyle(
                color: Colors.green.shade900,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Prescription & Pharmacy Purchases',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_rxPurchases.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text('No prescription pharmacy purchases found.'),
                ),
              ),
            )
          else
            ..._rxPurchases.map((item) {
              final prescribedList =
                  (item['prescribed_medicines'] as List?) ?? const [];
              final prescribed = prescribedList.join(', ');
              final purchasedList =
                  (item['purchased_medicines'] as List?) ?? const [];
              final total =
                  double.tryParse((item['total_amount'] ?? 0).toString()) ??
                  0.0;
              final billDate = DateTime.tryParse(
                (item['bill_date'] ?? '').toString(),
              )?.toLocal();
              final dateStr = billDate != null
                  ? DateFormat('dd MMM yyyy, hh:mm a').format(billDate)
                  : '—';
              final rxNum = (item['prescription_number'] ?? '')
                  .toString()
                  .trim();
              final doctorName = (item['doctor_name'] ?? '').toString().trim();
              final paymentMethod =
                  (item['payment_method'] ?? '').toString().trim();
              final paymentMethodLabel = paymentMethod.isNotEmpty
                  ? paymentMethod
                  : 'N/A';

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${item['patient_name']} (${item['patient_id']})'
                              '${rxNum.isNotEmpty ? ' • Rx: $rxNum' : ' • Direct Pharmacy Purchase'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(
                              '${item['payment_status'] ?? 'Unpaid'}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            backgroundColor:
                                (item['payment_status'] ?? '')
                                        .toString()
                                        .toLowerCase() ==
                                    'paid'
                                ? Colors.green.shade50
                                : Colors.orange.shade50,
                          ),
                        ],
                      ),
                      Text(
                        'Date: $dateStr • Bill #: ${item['bill_number']} • Payment: $paymentMethodLabel • Total: ${currencyFmt.format(total)}',
                      ),
                      if (doctorName.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text('Doctor: $doctorName'),
                      ],
                      if (prescribed.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Prescribed: $prescribed',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.teal,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      const Text(
                        'Purchased Medicines:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.indigo,
                        ),
                      ),
                      if (purchasedList.isEmpty)
                        const Text(
                          'No medicine items recorded.',
                          style: TextStyle(fontSize: 12),
                        )
                      else
                        ...purchasedList.map((m) {
                          final qty = m['quantity'] ?? 1;
                          final unitPrice =
                              double.tryParse(
                                (m['unit_price'] ?? 0).toString(),
                              ) ??
                              0.0;
                          final subtotal =
                              double.tryParse(
                                (m['subtotal'] ?? 0).toString(),
                              ) ??
                              0.0;
                          return Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '• ${m['name'] ?? 'Medicine'} × $qty (${currencyFmt.format(unitPrice)} each)',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.indigo,
                                    ),
                                  ),
                                ),
                                Text(
                                  currencyFmt.format(subtotal),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.indigo,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildConsultationsTab(bool isMobile) {
    final reqCoins = _settings['consultation_required_coins'] ?? 500;
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reward consultation bookings • $reqCoins coins per booking',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Eligible Doctors: ${_settings['eligible_doctors'] ?? 'All'} • Types: ${_settings['eligible_consultation_types'] ?? 'OPD'}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Patients choose an eligible doctor and appointment time in Patient Login. Coins are deducted only when the appointment is successfully booked.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Reward Consultation Bookings',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_consultationRedemptions.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: Text('No reward consultation bookings yet.'),
                ),
              ),
            )
          else
            ..._consultationRedemptions.map(
              (cr) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(
                    Icons.verified_outlined,
                    color: Colors.green,
                  ),
                  title: Text(
                    '${cr['patient_name']} (${cr['patient_display_id']}) • ${cr['consultation_type']}',
                  ),
                  subtitle: Text(
                    'Doctor: ${cr['doctor_name']} • Appointment #${cr['appointment_id'] ?? '—'} • '
                    '${cr['appointment_date'] ?? 'Date pending'} ${cr['appointment_time'] ?? ''} • '
                    '${cr['appointment_status'] ?? cr['status']}',
                  ),
                  trailing: Text(
                    '-${cr['coins_redeemed']} Coins',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.orange,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _limitModeLabel(String mode) {
    switch (mode) {
      case 'no_limit':
        return 'No Limit';
      case 'percentage':
        return 'Percentage Limit';
      default:
        return 'Percentage + Amount';
    }
  }

  static String _limitModeKey(String label) {
    switch (label) {
      case 'No Limit':
        return 'no_limit';
      case 'Percentage Limit':
        return 'percentage';
      default:
        return 'percentage_and_amount';
    }
  }

  Widget _settingsSectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _settingsCard({required bool isMobile, required Widget child}) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 20),
        child: child,
      ),
    );
  }

  Widget _responsiveFields(bool isMobile, List<Widget> fields) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: fields,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < fields.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: fields[i]),
        ],
      ],
    );
  }

  Widget _buildSettingsTab(bool isMobile) {
    return ListView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      children: [
        Container(
          padding: EdgeInsets.all(isMobile ? 16 : 18),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppTheme.primaryColor.withValues(alpha: 0.18),
            ),
          ),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _settingsSectionHeader(
                      icon: Icons.tune_rounded,
                      title: 'Programme Settings',
                      subtitle:
                          'Configure loyalty rules, coin earning & redemption limits, and membership discounts.',
                      color: AppTheme.primaryColor,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _saveSettings,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('Save Programme Settings'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: _settingsSectionHeader(
                        icon: Icons.tune_rounded,
                        title: 'Programme Settings',
                        subtitle:
                            'Configure loyalty rules, coin earning & redemption limits, and membership discounts.',
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      onPressed: _saveSettings,
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Save Programme Settings'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _settingsCard(
          isMobile: isMobile,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _settingsSectionHeader(
                icon: Icons.card_membership_outlined,
                title: 'Monthly Loyalty & Consultation',
                subtitle:
                    'Control membership validity, monthly purchase bonuses, and free consultation eligibility.',
                color: Colors.teal.shade700,
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Enable Monthly Medicine Loyalty Programme',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                value: _isEnabled,
                onChanged: (v) => setState(() => _isEnabled = v),
              ),
              const Divider(height: 20),
              _responsiveFields(isMobile, [
                _numField('Registration Fee (₹, 0=Free)', _regFeeCtrl),
                _numField('Membership Validity (Days)', _validityCtrl),
                _numField(
                  'Consecutive Monthly Purchase Bonus (Coins)',
                  _bonusCoinsCtrl,
                ),
              ]),
              _responsiveFields(isMobile, [
                _numField(
                  'Free Consultation Required Coins',
                  _consultCoinsCtrl,
                ),
                _numField(
                  'Cancelled Consultation Coin Refund (%)',
                  _consultRefundPctCtrl,
                ),
              ]),
              _responsiveFields(isMobile, [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: _eligibleDoctorsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Eligible Doctors',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: TextField(
                    controller: _eligibleTypesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Eligible Consultation Types',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _settingsCard(
          isMobile: isMobile,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _settingsSectionHeader(
                icon: Icons.restore_rounded,
                title: 'Restore Redeemed Coins',
                subtitle: 'Refund and cancellation coin restoration policy.',
                color: Colors.orange.shade700,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Restore Redeemed Coins on Refund / Cancellation',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  "When enabled, redeemed coins are automatically restored to the patient's wallet when an eligible bill is refunded or cancelled.",
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                ),
                value: _refundRestoreCoins,
                onChanged: (v) => setState(() => _refundRestoreCoins = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _settingsCard(
          isMobile: isMobile,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _settingsSectionHeader(
                icon: Icons.monetization_on_outlined,
                title: 'Coin Earning & Redemption Settings',
                subtitle:
                    'Set coin earning rates, conversion, expiry, promotional multipliers, and per-department redemption limits.',
                color: AppTheme.primaryColor,
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable Hospital-Wide Coin Redemption'),
                value: _hospRedemptionEnabled,
                onChanged: (v) => setState(() => _hospRedemptionEnabled = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Allow Regular OPD/IPD Patients to Redeem Coins',
                ),
                value: _allowOpdRedemption,
                onChanged: (v) => setState(() => _allowOpdRedemption = v),
              ),
              const Divider(height: 20),
              _responsiveFields(isMobile, [
                _numField(
                  'Regular OPD/IPD Earn %',
                  _opdEarnPctCtrl,
                  helperText: 'Coins earned per ₹100 paid by regular patients.',
                ),
                _numField(
                  'Membership Earn %',
                  _memEarnPctCtrl,
                  helperText: 'Coins earned per ₹100 paid by active members.',
                ),
                _numField(
                  'Coins per ₹1',
                  _coinsPerRupeeCtrl,
                  helperText: 'Coins equal to ₹1 discount (e.g. 10 coins = ₹1).',
                ),
              ]),
              _responsiveFields(isMobile, [
                _numField(
                  'Default Minimum Coins to Redeem',
                  _minRedeemCoinsCtrl,
                  helperText: 'Minimum wallet coins needed before redemption.',
                ),
                _numField(
                  'Coin Expiry (Days)',
                  _coinExpiryDaysCtrl,
                  helperText: 'Days before earned coins expire (blank = never).',
                ),
                _numField(
                  'Earn Multiplier',
                  _promoMultCtrl,
                  helperText: 'Bonus multiplier (1.0 = normal, 2.0 = double).',
                ),
              ]),
              _responsiveFields(isMobile, [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: _promoTitleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Promotional Offer Title',
                      helperText:
                          'Optional offer name displayed during bonus campaigns.',
                      helperMaxLines: 2,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: TextField(
                    controller: _excludedKeywordsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Excluded Charges',
                      helperText:
                          'Comma-separated item/fee keywords excluded from earning coins (e.g. Registration Fee).',
                      helperMaxLines: 2,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ]),
              const Divider(height: 24),
              const Text(
                'Department Redemption Rules',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                'Configure how much Regular Patients and Active Pharmacy Members can redeem per bill in each department.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              ..._departmentRules.entries.map((entry) {
                final dept = entry.key;
                final r = entry.value;
                final cpr = int.tryParse(_coinsPerRupeeCtrl.text.trim()) ?? 10;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade300),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  dept == 'Pharmacy'
                                      ? Icons.local_pharmacy_outlined
                                      : (dept == 'Lab'
                                            ? Icons.science_outlined
                                            : Icons.medical_services_outlined),
                                  size: 18,
                                  color: AppTheme.primaryColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  dept,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ],
                            ),
                            Switch(
                              value: r['enabled'] == true,
                              onChanged: (v) =>
                                  setState(() => r['enabled'] = v),
                            ),
                          ],
                        ),
                        if (r['enabled'] == true) ...[
                          const SizedBox(height: 8),
                          if (isMobile) ...[
                            _buildTierRedemptionPanel(
                              dept: dept,
                              rule: r,
                              isMemberTier: false,
                              coinsPerRupee: cpr,
                            ),
                            const SizedBox(height: 10),
                            _buildTierRedemptionPanel(
                              dept: dept,
                              rule: r,
                              isMemberTier: true,
                              coinsPerRupee: cpr,
                            ),
                          ] else
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _buildTierRedemptionPanel(
                                    dept: dept,
                                    rule: r,
                                    isMemberTier: false,
                                    coinsPerRupee: cpr,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTierRedemptionPanel(
                                    dept: dept,
                                    rule: r,
                                    isMemberTier: true,
                                    coinsPerRupee: cpr,
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 10),
                          TextFormField(
                            initialValue:
                                ((r['eligible_categories'] as List?) ?? ['All'])
                                    .join(', '),
                            decoration: const InputDecoration(
                              labelText:
                                  'Eligible Medicines / Tests / Categories',
                              helperText:
                                  'Enter "All" or comma-separated names/categories',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (v) => r['eligible_categories'] = v
                                .split(',')
                                .map((e) => e.trim())
                                .where((e) => e.isNotEmpty)
                                .toList(),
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
        const SizedBox(height: 16),
        _settingsCard(
          isMobile: isMobile,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _settingsSectionHeader(
                icon: Icons.discount_outlined,
                title: 'Membership-Based Discounts (Pharmacy & Laboratory)',
                subtitle:
                    'Configure automatic percentage discounts, bill minimums, exclusions, and coin stacking rules.',
                color: Colors.indigo.shade600,
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable Pharmacy Membership Discounts'),
                value: _phDiscEnabled,
                onChanged: (v) => setState(() => _phDiscEnabled = v),
              ),
              _responsiveFields(isMobile, [
                _numField('Pharmacy Discount %', _phDiscPctCtrl),
                _numField('Pharmacy Max ₹ (0=No Cap)', _phDiscMaxCtrl),
                _numField('Min Bill (> ₹)', _phMinBillCtrl),
              ]),
              _responsiveFields(isMobile, [
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _phExclItemsCtrl,
                    decoration: const InputDecoration(
                      labelText:
                          'Excluded Pharmacy Medicines (comma-separated)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: TextField(
                    controller: _phExclCatsCtrl,
                    decoration: const InputDecoration(
                      labelText:
                          'Excluded Pharmacy Categories (comma-separated)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ]),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable Laboratory Membership Discounts'),
                value: _labDiscEnabled,
                onChanged: (v) => setState(() => _labDiscEnabled = v),
              ),
              _responsiveFields(isMobile, [
                _numField('Lab Test %', _labDiscPctCtrl),
                _numField('Lab Package %', _labPkgDiscPctCtrl),
                _numField('Lab Max ₹ (0=No Cap)', _labDiscMaxCtrl),
                _numField('Min Bill (> ₹)', _labMinBillCtrl),
              ]),
              _responsiveFields(isMobile, [
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _labExclItemsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Excluded Lab Tests (comma-separated)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: TextField(
                    controller: _labExclCatsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Excluded Lab Categories (comma-separated)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ]),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Allow Stacking Membership Discount with Reward Coin Redemption',
                ),
                value: _allowCoinStacking,
                onChanged: (v) => setState(() => _allowCoinStacking = v),
              ),
              const SizedBox(height: 8),
              _responsiveFields(isMobile, [
                _numField('Extra Promo %', _memPromoPctCtrl),
                Padding(
                  padding: EdgeInsets.only(bottom: isMobile ? 10 : 0),
                  child: TextField(
                    controller: _memValidFromCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Valid From (YYYY-MM-DD)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                TextField(
                  controller: _memValidUntilCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Valid Until (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              SizedBox(
                width: isMobile ? double.infinity : null,
                child: ElevatedButton.icon(
                  onPressed: _saveSettings,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save Programme Settings'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTierRedemptionPanel({
    required String dept,
    required Map<String, dynamic> rule,
    required bool isMemberTier,
    required int coinsPerRupee,
  }) {
    final modeKey = isMemberTier ? 'member_limit_mode' : 'opd_limit_mode';
    final pctKey =
        isMemberTier ? 'member_max_discount_pct' : 'opd_max_discount_pct';
    final amtKey =
        isMemberTier ? 'member_max_discount_amount' : 'opd_max_discount_amount';
    final minKey = isMemberTier ? 'member_min_coins' : 'opd_min_coins';

    final String mode =
        (rule[modeKey] ??
                (isMemberTier ? 'no_limit' : 'percentage_and_amount'))
            .toString();
    final double pct =
        double.tryParse((rule[pctKey] ?? (isMemberTier ? 100 : 20)).toString()) ??
        (isMemberTier ? 100 : 20);
    final double amt =
        double.tryParse((rule[amtKey] ?? (isMemberTier ? 0 : 500)).toString()) ??
        (isMemberTier ? 0 : 500);
    final int minCoins = int.tryParse((rule[minKey] ?? 10).toString()) ?? 10;

    // Live calculation example on a ₹1,000 eligible bill
    const double sampleBill = 1000.0;
    double sampleMaxDiscount = sampleBill;
    if (mode == 'percentage') {
      sampleMaxDiscount = (sampleBill * pct / 100).clamp(0.0, sampleBill);
    } else if (mode == 'percentage_and_amount') {
      final byPct = sampleBill * pct / 100;
      sampleMaxDiscount = (amt > 0 && amt < byPct ? amt : byPct).clamp(
        0.0,
        sampleBill,
      );
    }
    final int sampleCoins = (sampleMaxDiscount * coinsPerRupee).floor();

    final Color accent = isMemberTier
        ? Colors.green.shade700
        : Colors.blueGrey.shade700;
    final Color bg = isMemberTier
        ? Colors.green.shade50.withValues(alpha: 0.55)
        : Colors.blueGrey.shade50.withValues(alpha: 0.55);
    final Color border = isMemberTier
        ? Colors.green.shade200
        : Colors.blueGrey.shade200;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isMemberTier
                    ? Icons.verified_user_outlined
                    : Icons.person_outline,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 6),
              Text(
                isMemberTier
                    ? 'Active Pharmacy Members'
                    : 'Regular Patients (OPD / IPD)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            isMemberTier
                ? 'For patients with an active Free Pharmacy Membership.'
                : 'For walk-in, OPD, and IPD patients without an active membership.',
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 10),
          CustomDropdownSearch(
            label: isMemberTier
                ? 'Active Member Redemption Limit'
                : 'Regular Patient Redemption Limit',
            hint: 'Select Limit Mode',
            value: _limitModeLabel(mode),
            dropdownItems: const [
              'No Limit',
              'Percentage Limit',
              'Percentage + Amount',
            ],
            height: 44,
            fillColor: Colors.white,
            borderColor: border,
            focusedBorderColor: accent,
            popupBgColor: Colors.white,
            onChanged: (v) {
              if (v != null) {
                setState(() => rule[modeKey] = _limitModeKey(v));
              }
            },
          ),
          if (mode != 'no_limit') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('${dept}_${pctKey}_$mode'),
                    initialValue: pct.toStringAsFixed(0),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Maximum Bill Percentage',
                      suffixText: '%',
                      helperText: 'Max % of bill paid with coins',
                      fillColor: Colors.white,
                      filled: true,
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() {
                      rule[pctKey] = double.tryParse(v) ?? 0;
                    }),
                  ),
                ),
                if (mode == 'percentage_and_amount') ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      key: ValueKey('${dept}_${amtKey}_$mode'),
                      initialValue: amt.toStringAsFixed(0),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Maximum Discount per Bill (₹)',
                        prefixText: '₹ ',
                        helperText: 'Cap per bill (0 = no cap)',
                        fillColor: Colors.white,
                        filled: true,
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() {
                        rule[amtKey] = double.tryParse(v) ?? 0;
                      }),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 10),
          TextFormField(
            initialValue: '$minCoins',
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Minimum Coins Required to Redeem',
              helperText: 'Minimum wallet coins needed to apply discount',
              fillColor: Colors.white,
              filled: true,
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() {
              rule[minKey] = int.tryParse(v) ?? 10;
            }),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: border),
            ),
            child: Text(
              mode == 'no_limit'
                  ? 'Example on ₹1,000 $dept bill: Redeem up to ₹1,000 ($sampleCoins coins) using available balance.'
                  : 'Example on ₹1,000 $dept bill: Max discount ₹${sampleMaxDiscount.toStringAsFixed(0)} ($sampleCoins coins).',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numField(
    String label,
    TextEditingController ctrl, {
    String? helperText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          helperMaxLines: 2,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _kpiCard(
    String title,
    String value,
    IconData icon,
    Color color, {
    double width = 210,
  }) {
    return Container(
      width: width,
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
                  title,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 18, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
