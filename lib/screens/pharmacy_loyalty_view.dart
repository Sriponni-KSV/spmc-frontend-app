import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../controllers/loyalty_coins_controller.dart';
import '../controllers/pharmacy_loyalty_controller.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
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
  final TextEditingController _validityCtrl = TextEditingController();
  final TextEditingController _bonusCoinsCtrl = TextEditingController();
  final TextEditingController _consultCoinsCtrl = TextEditingController();
  final TextEditingController _consultRefundPctCtrl = TextEditingController();
  final TextEditingController _eligibleDoctorsCtrl = TextEditingController();
  final TextEditingController _eligibleTypesCtrl = TextEditingController();
  bool _isEnabled = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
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
    _validityCtrl.dispose();
    _bonusCoinsCtrl.dispose();
    _consultCoinsCtrl.dispose();
    _consultRefundPctCtrl.dispose();
    _eligibleDoctorsCtrl.dispose();
    _eligibleTypesCtrl.dispose();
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
      await _coinsCtrl.updateSettings({
        'consecutive_bonus_coins':
            int.tryParse(_bonusCoinsCtrl.text.trim()) ?? 100,
        'consultation_required_coins':
            int.tryParse(_consultCoinsCtrl.text.trim()) ?? 500,
        'consultation_cancellation_refund_percentage':
            double.tryParse(_consultRefundPctCtrl.text.trim()) ?? 100,
        'eligible_doctors': _eligibleDoctorsCtrl.text.trim(),
        'eligible_consultation_types': _eligibleTypesCtrl.text.trim(),
        'is_enabled': _isEnabled,
      });
      _showSnack('Monthly Loyalty settings updated!');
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
            tabs: const [
              Tab(
                icon: Icon(Icons.card_membership_outlined, size: 17),
                text: 'Members',
              ),
              Tab(
                icon: Icon(Icons.receipt_long_outlined, size: 17),
                text: 'Rewards',
              ),
              Tab(
                icon: Icon(Icons.medical_services_outlined, size: 17),
                text: 'Free Consultations',
              ),
              Tab(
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
                    _buildSettingsTab(isMobile),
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
                      DataColumn(label: Text('Action')),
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
                          DataCell(
                            OutlinedButton(
                              onPressed: isActive
                                  ? null
                                  : () => _activateOrRenew(
                                      (m['patient_phone'] ?? '').toString(),
                                    ),
                              child: Text(isActive ? 'Active' : 'Activate'),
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

  Widget _buildSettingsTab(bool isMobile) {
    return ListView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Enable Monthly Medicine Loyalty Programme',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  value: _isEnabled,
                  onChanged: (v) => setState(() => _isEnabled = v),
                ),
                const Divider(),
                _numField('Membership Validity (Days)', _validityCtrl),
                _numField(
                  'Consecutive Monthly Purchase Bonus (Coins)',
                  _bonusCoinsCtrl,
                ),
                _numField(
                  'Free Consultation Required Coins',
                  _consultCoinsCtrl,
                ),
                _numField(
                  'Cancelled Consultation Coin Refund (%)',
                  _consultRefundPctCtrl,
                ),
                TextField(
                  controller: _eligibleDoctorsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Eligible Doctors',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _eligibleTypesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Eligible Consultation Types',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _saveSettings,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save Programme Settings'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _numField(String label, TextEditingController ctrl) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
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
