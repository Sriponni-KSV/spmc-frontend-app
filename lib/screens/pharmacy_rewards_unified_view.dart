import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/patient_rewards_controller.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import 'pharmacy_loyalty_view.dart';

class PharmacyRewardsUnifiedView extends StatefulWidget {
  final bool isMobile;
  const PharmacyRewardsUnifiedView({super.key, this.isMobile = false});

  @override
  State<PharmacyRewardsUnifiedView> createState() =>
      _PharmacyRewardsUnifiedViewState();
}

class _PharmacyRewardsUnifiedViewState extends State<PharmacyRewardsUnifiedView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
            14,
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
                          'Membership & Rewards',
                          style: TextStyle(
                            fontSize: isMobile ? 18 : 22,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryColor,
                          ),
                        ),
                        const Text(
                          'Manage OPD/IPD Patient Rewards & Regular Pharmacy Membership in one place',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondaryColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TabBar(
                controller: _tabController,
                isScrollable: isMobile,
                labelColor: AppTheme.primaryColor,
                unselectedLabelColor: AppTheme.textSecondaryColor,
                indicatorColor: AppTheme.primaryColor,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
                tabs: const [
                  Tab(
                    icon: Icon(Icons.local_hospital_outlined, size: 18),
                    text: 'OPD/IPD Patient Rewards',
                  ),
                  Tab(
                    icon: Icon(Icons.loyalty_outlined, size: 18),
                    text: 'Regular Pharmacy Membership',
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _OpdIpdPatientRewardsTab(isMobile: isMobile),
              PharmacyLoyaltyView(isMobile: isMobile),
            ],
          ),
        ),
      ],
    );
  }
}

class _OpdIpdPatientRewardsTab extends StatefulWidget {
  final bool isMobile;
  const _OpdIpdPatientRewardsTab({required this.isMobile});

  @override
  State<_OpdIpdPatientRewardsTab> createState() =>
      _OpdIpdPatientRewardsTabState();
}

class _OpdIpdPatientRewardsTabState extends State<_OpdIpdPatientRewardsTab> {
  final PatientRewardsController _ptCtrl = PatientRewardsController();
  final TextEditingController _patientSearchCtrl = TextEditingController();

  bool _isLoading = true;
  Map<String, dynamic> _ptDashboard = {};
  Map<String, dynamic> _ptSettings = {};
  List<Map<String, dynamic>> _ptAuditLogs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _patientSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final role = Provider.of<AuthProvider>(context, listen: false).user?.role;
      final isAdmin = role == 'Admin' || role == 'Super Admin';
      final res = await Future.wait([
        _ptCtrl.fetchDashboard(),
        _ptCtrl.fetchSettings(),
        if (isAdmin) _ptCtrl.fetchAuditLogs(),
      ]);
      if (!mounted) return;
      setState(() {
        _ptDashboard = res[0] as Map<String, dynamic>;
        _ptSettings = res[1] as Map<String, dynamic>;
        _ptAuditLogs = isAdmin ? (res[2] as List<Map<String, dynamic>>) : [];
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

  String _userName() {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    return user?.rawFullname ?? user?.fullname ?? 'Pharmacy';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());

    final s = Map<String, dynamic>.from(_ptDashboard['summary'] ?? {});
    final accounts = List<Map<String, dynamic>>.from(
      _ptDashboard['accounts'] ?? [],
    );
    final recentTx = List<Map<String, dynamic>>.from(
      _ptDashboard['recent_transactions'] ?? [],
    );

    final kpis = [
      (
        'Total Patients',
        '${s['total_accounts'] ?? 0}',
        Icons.people_outline,
        Colors.indigo,
      ),
      (
        'Total Pharmacy Purchases',
        '₹${s['total_eligible_payments'] ?? 0}',
        Icons.local_pharmacy_outlined,
        Colors.blue,
      ),
      (
        'Total Coins Earned',
        '${s['total_coins_earned'] ?? 0}',
        Icons.monetization_on_outlined,
        Colors.amber.shade800,
      ),
      (
        'Total Cashback Earned',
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
        'Available Cashback Balance',
        '₹${s['outstanding_cashback_balance'] ?? 0}',
        Icons.savings_outlined,
        AppTheme.primaryColor,
      ),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                    'OPD/IPD Patient Rewards are generated strictly from eligible hospital pharmacy medicine purchases (not consultation fees) and maintained separately from Regular Pharmacy Membership.',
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

          LayoutBuilder(
            builder: (context, constraints) {
              final int cols = widget.isMobile ? 2 : 3;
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
          ),
          const SizedBox(height: 16),

          // Lookup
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
                  'Patient Reward Account Lookup (Mobile Number)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _patientSearchCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          hintText:
                              'Enter Mobile Phone Number (e.g. 9876543210)...',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onChanged: (val) {
                          final digits = val.replaceAll(RegExp(r'\D'), '');
                          if (digits.length == 10) {
                            _openPatientAccount(digits);
                          }
                        },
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

          // Patient-wise Reward Accounts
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
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      const Text(
                        'Patient-wise Reward Accounts',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (Provider.of<AuthProvider>(
                            context,
                            listen: false,
                          ).user?.role ==
                          'Admin' ||
                          Provider.of<AuthProvider>(
                            context,
                            listen: false,
                          ).user?.role ==
                          'Super Admin')
                        OutlinedButton.icon(
                          onPressed: _showPtSettingsDialog,
                          icon: const Icon(Icons.settings_outlined, size: 15),
                          label: const Text('OPD/IPD Rules'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (accounts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No OPD/IPD pharmacy medicine rewards recorded yet.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else if (widget.isMobile)
                  ...accounts.map((a) {
                    final cat = (a['last_category'] ?? 'OP').toString();
                    final typeLabel = cat.toUpperCase() == 'IP' ? 'IPD' : 'OPD';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _openPatientAccount(
                          (a['patient_display_id'] ?? a['patient_id'])
                              .toString(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${a['patient_name'] ?? 'Patient'} (${a['patient_display_id'] ?? a['patient_id']})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryColor.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      typeLabel,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Pharmacy Purchase',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '₹${a['total_eligible_payments'] ?? 0}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Coins Earned',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${a['coins_earned_total'] ?? 0}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.amber.shade800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Cashback Earned',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '₹${a['cashback_earned_total'] ?? 0}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.green.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Cashback Redeemed',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '₹${a['cashback_redeemed_total'] ?? 0}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.purple.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Available: ${a['coin_balance'] ?? 0} coins',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.orange.shade800,
                                      ),
                                    ),
                                    Text(
                                      '₹${a['cashback_balance'] ?? 0}',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF059669),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  })
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(
                        Colors.grey.shade50,
                      ),
                      columns: const [
                        DataColumn(
                          label: Text(
                            'Patient Name',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Patient ID',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Type',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Total Pharmacy Purchase',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          numeric: true,
                        ),
                        DataColumn(
                          label: Text(
                            'Total Coins Earned',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          numeric: true,
                        ),
                        DataColumn(
                          label: Text(
                            'Cashback Earned',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          numeric: true,
                        ),
                        DataColumn(
                          label: Text(
                            'Cashback Redeemed',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          numeric: true,
                        ),
                        DataColumn(
                          label: Text(
                            'Available Coins',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          numeric: true,
                        ),
                        DataColumn(
                          label: Text(
                            'Available Cashback Balance',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          numeric: true,
                        ),
                      ],
                      rows: accounts.map((a) {
                        final cat = (a['last_category'] ?? 'OP').toString();
                        final typeLabel = cat.toUpperCase() == 'IP'
                            ? 'IPD'
                            : 'OPD';
                        return DataRow(
                          onSelectChanged: (_) => _openPatientAccount(
                            (a['patient_display_id'] ?? a['patient_id'])
                                .toString(),
                          ),
                          cells: [
                            DataCell(
                              Text(
                                (a['patient_name'] ?? 'Patient').toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                (a['patient_display_id'] ?? a['patient_id'])
                                    .toString(),
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  typeLabel,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Text('₹${a['total_eligible_payments'] ?? 0}'),
                            ),
                            DataCell(
                              Text(
                                '${a['coins_earned_total'] ?? 0}',
                                style: const TextStyle(
                                  color: Colors.amber,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                '₹${a['cashback_earned_total'] ?? 0}',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                '₹${a['cashback_redeemed_total'] ?? 0}',
                                style: const TextStyle(color: Colors.purple),
                              ),
                            ),
                            DataCell(
                              Text(
                                '${a['coin_balance'] ?? 0}',
                                style: const TextStyle(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                '₹${a['cashback_balance'] ?? 0}',
                                style: const TextStyle(
                                  color: Color(0xFF059669),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Transaction History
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
                  'Transaction History',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 10),
                if (recentTx.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'No OPD/IPD coin cashback transactions recorded yet.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ...recentTx.map((tx) {
                    final rawType = (tx['transaction_type'] ?? 'EARN')
                        .toString()
                        .toUpperCase();
                    final isEarn = rawType == 'EARN' || rawType == 'EARNED';
                    final isRedeem =
                        rawType == 'REDEEM' || rawType == 'REDEEMED';
                    final isExpired =
                        rawType == 'EXPIRE' || rawType == 'EXPIRED';
                    final typeLabel = isEarn
                        ? 'EARNED'
                        : (isRedeem
                              ? 'REDEEMED'
                              : (isExpired ? 'EXPIRED' : 'REVERSED'));
                    final color = isEarn
                        ? Colors.green.shade700
                        : (isRedeem
                              ? Colors.purple.shade700
                              : (isExpired
                                    ? Colors.orange.shade700
                                    : Colors.red.shade700));
                    final icon = isEarn
                        ? Icons.add_circle_outline
                        : (isRedeem
                              ? Icons.redeem_rounded
                              : (isExpired
                                    ? Icons.schedule_outlined
                                    : Icons.undo_rounded));
                    final cat =
                        (tx['category'] ?? 'OP').toString().toUpperCase() ==
                            'IP'
                        ? 'IPD'
                        : 'OPD';
                    final coins =
                        int.tryParse((tx['points'] ?? 0).toString()) ?? 0;
                    final cashback =
                        double.tryParse(
                          (tx['cashback_amount'] ?? 0).toString(),
                        ) ??
                        0;
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Colors.grey.shade100),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: color.withValues(alpha: 0.12),
                            child: Icon(icon, color: color, size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment:
                                      WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      '${tx['patient_name'] ?? 'Patient'} (${tx['patient_display_id'] ?? tx['patient_id']}) • $cat',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        typeLabel,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: color,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${tx['bill_number'] != null ? 'Bill #${tx['bill_number']} • ' : ''}${tx['notes'] ?? typeLabel}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.08),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${coins > 0 ? '+' : ''}$coins coins • ${cashback >= 0 ? '+' : '-'}₹${cashback.abs().toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: color,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Bal: ${tx['balance_after_points'] ?? 0} coins',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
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
                        label: Text(
                          'Coins Earned: ${a['coins_earned_total'] ?? 0}',
                        ),
                      ),
                      Chip(
                        label: Text(
                          'Available Coins: ${a['coin_balance'] ?? 0}',
                        ),
                      ),
                      Chip(
                        label: Text(
                          'Eligible Purchases: ₹${a['total_eligible_payments']}',
                        ),
                      ),
                      Chip(
                        label: Text(
                          'Cashback Credited: ₹${a['cashback_earned_total']}',
                        ),
                      ),
                      Chip(
                        label: Text(
                          'Available Balance: ₹${a['cashback_balance']}',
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
                              performedBy: _userName(),
                            );
                            if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                            _showSnack('Cashback redeemed!');
                            _load();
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
                          '${h['transaction_type']} (${h['category']}) • ${h['points'] ?? 0} coins • ₹${h['cashback_amount'] ?? 0}',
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
                    'updated_by': _userName(),
                  });
                  if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                  _showSnack('OPD/IPD coin cashback settings saved!');
                  _load();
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
}
