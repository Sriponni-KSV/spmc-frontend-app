import 'package:flutter/material.dart';
import '../controllers/lab_controller.dart';
import '../utils/app_theme.dart';
import 'custom_dropdown_search.dart';

class LabResourcesManagementWidget extends StatefulWidget {
  final bool isMobile;
  const LabResourcesManagementWidget({super.key, this.isMobile = false});

  @override
  State<LabResourcesManagementWidget> createState() =>
      _LabResourcesManagementWidgetState();
}

class _LabResourcesManagementWidgetState
    extends State<LabResourcesManagementWidget>
    with SingleTickerProviderStateMixin {
  final LabController _ctrl = LabController();
  late TabController _tabCtrl;

  bool _loading = true;
  String? _error;
  String _search = '';

  List<Map<String, dynamic>> _technicians = [];
  List<Map<String, dynamic>> _machines = [];
  List<Map<String, dynamic>> _tests = [];
  List<Map<String, dynamic>> _techMappings = [];

  int? _mapTechId;
  int? _mapTechTestId;
  bool _mapTechPrimary = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([
        _ctrl.fetchTechnicians(),
        _ctrl.fetchMachines(),
        _ctrl.fetchTestMaster(),
        _ctrl.fetchTechnicianTestMappings(),
      ]);
      if (!mounted) return;
      setState(() {
        _technicians = res[0];
        _machines = res[1];
        _tests = res[2];
        _techMappings = res[3];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.dangerColor : Colors.green.shade700,
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Available':
      case 'Active':
      case 'Completed':
      case 'Approved':
        return Colors.green.shade700;
      case 'Busy':
      case 'In Use':
      case 'In Progress':
      case 'Scheduled':
        return Colors.orange.shade700;
      case 'On Leave':
      case 'Sick Leave':
      case 'Under Maintenance':
      case 'Maintenance':
      case 'Calibration Due':
      case 'Calibration':
        return Colors.amber.shade800;
      case 'Out of Service':
      case 'Breakdown':
        return Colors.red.shade700;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _loadAll, child: const Text('Retry')),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            widget.isMobile ? 16 : 24,
            widget.isMobile ? 16 : 20,
            widget.isMobile ? 16 : 24,
            8,
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lab Resources Management',
                    style: Theme.of(context).textTheme.displayLarge,
                  ),
                  const Text(
                    'Manage technicians, analyzer equipment, test mappings, leaves, and maintenance.',
                    style: TextStyle(
                      color: AppTheme.textSecondaryColor,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _openTechnicianDialog(),
                    icon: const Icon(Icons.person_add_alt_1, size: 17),
                    label: const Text('Add Technician'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openEquipmentDialog(),
                    icon: const Icon(
                      Icons.precision_manufacturing_outlined,
                      size: 17,
                    ),
                    label: const Text('Add Equipment'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal.shade700,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _loadAll,
                    icon: const Icon(Icons.refresh, size: 17),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.isMobile ? 16 : 24),
          child: TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: AppTheme.primaryColor,
            unselectedLabelColor: AppTheme.textSecondaryColor,
            indicatorColor: AppTheme.primaryColor,
            tabs: [
              Tab(
                text:
                    'Technicians & Equipment (${_technicians.length}/${_machines.length})',
              ),
              Tab(text: 'Technician-Test Mapping (${_techMappings.length})'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              _buildOverviewTab(),
              _buildTechMappingTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewTab() {
    final q = _search.trim().toLowerCase();
    final filteredTechs = _technicians.where((t) {
      if (q.isEmpty) return true;
      return '${t['name']} ${t['employee_id']} ${t['technician_code']} ${t['department']} ${t['qualification']}'
          .toLowerCase()
          .contains(q);
    }).toList();
    final filteredEq = _machines.where((m) {
      if (q.isEmpty) return true;
      return '${m['name']} ${m['machine_type']} ${m['equipment_code']} ${m['department']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return ListView(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText:
                'Search technicians or equipment by name, ID, code, or department...',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
            isDense: true,
            filled: true,
            fillColor: Colors.white,
          ),
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: 16),
        if (widget.isMobile) ...[
          _buildTechniciansCard(filteredTechs),
          const SizedBox(height: 16),
          _buildEquipmentCard(filteredEq),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildTechniciansCard(filteredTechs)),
              const SizedBox(width: 20),
              Expanded(child: _buildEquipmentCard(filteredEq)),
            ],
          ),
      ],
    );
  }

  Widget _buildTechniciansCard(List<Map<String, dynamic>> techs) {
    return _panelCard(
      icon: Icons.people_outline,
      title: 'Technicians Shift & Workload (${techs.length})',
      child: techs.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('No technicians registered yet.')),
            )
          : ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: techs.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (_, i) {
                final t = techs[i];
                final status = (t['status'] ?? 'Available').toString();
                final col = _statusColor(status);
                final isActive = t['is_active'] != false;
                final mapped = (t['mapped_tests'] as List?) ?? [];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${t['name'] ?? ''} (${t['technician_code'] ?? ''})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Emp: ${t['employee_id'] ?? '--'} • ${t['department'] ?? 'General Lab'} • ${t['qualification'] ?? 'Qualified'}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                              Text(
                                'Shift: ${t['shift_start'] ?? '08:00'}-${t['shift_end'] ?? '18:00'} • Workload: ${t['active_workload'] ?? 0} active',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _statusDropdownBadge(
                              currentValue: isActive ? status : 'Inactive',
                              color: isActive ? col : Colors.grey,
                              options: const [
                                'Available',
                                'Busy',
                                'On Leave',
                                'Sick Leave',
                                'Training',
                                'Inactive',
                              ],
                              enabled: true,
                              onSelected: (next) async {
                                try {
                                  await _ctrl.updateTechnicianProfile(
                                    t['id'] as int,
                                    {
                                      'status': next,
                                      'is_active': next != 'Inactive',
                                    },
                                  );
                                  _snack('${t['name']} marked as $next.');
                                  await _loadAll();
                                } catch (e) {
                                  _snack(
                                    e.toString().replaceAll('Exception: ', ''),
                                    isError: true,
                                  );
                                }
                              },
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'Edit Technician',
                              onPressed: () =>
                                  _openTechnicianDialog(existing: t),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 17,
                                color: AppTheme.primaryColor,
                              ),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (mapped.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: mapped
                            .map<Widget>(
                              (m) => Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  (m['test_name'] ?? '').toString(),
                                  style: const TextStyle(fontSize: 10.5),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }

  Widget _buildEquipmentCard(List<Map<String, dynamic>> eqList) {
    return _panelCard(
      icon: Icons.precision_manufacturing_outlined,
      title: 'Analyzer Equipment Operating Status (${eqList.length})',
      child: eqList.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('No equipment registered yet.')),
            )
          : ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: eqList.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (_, i) {
                final m = eqList[i];
                final status = (m['status'] ?? 'Active').toString();
                final col = _statusColor(status);
                final isActive = m['is_active'] != false;
                final mapped = (m['mapped_tests'] as List?) ?? [];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${m['name'] ?? ''} (${m['equipment_code'] ?? ''})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                '${m['machine_type'] ?? ''} • ${m['department'] ?? 'General Lab'}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                              Text(
                                'Capacity: ${m['today_usage'] ?? 0}/${m['daily_capacity'] ?? 50} today'
                                '${m['next_maintenance_date'] != null ? ' • Next Maint: ${m['next_maintenance_date'].toString().split('T').first}' : ''}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _statusDropdownBadge(
                              currentValue: isActive
                                  ? status
                                  : 'Out of Service',
                              color: isActive ? col : Colors.red,
                              options: const [
                                'Active',
                                'In Use',
                                'Under Maintenance',
                                'Calibration Due',
                                'Out of Service',
                              ],
                              enabled: true,
                              onSelected: (next) async {
                                try {
                                  await _ctrl.updateEquipment(m['id'] as int, {
                                    'status': next,
                                    'is_active': next != 'Out of Service',
                                  });
                                  _snack('${m['name']} marked as $next.');
                                  await _loadAll();
                                } catch (e) {
                                  _snack(
                                    e.toString().replaceAll('Exception: ', ''),
                                    isError: true,
                                  );
                                }
                              },
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'Edit Equipment',
                              onPressed: () =>
                                  _openEquipmentDialog(existing: m),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 17,
                                color: AppTheme.primaryColor,
                              ),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (mapped.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: mapped
                            .map<Widget>(
                              (mp) => Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  (mp['test_name'] ?? '').toString(),
                                  style: const TextStyle(fontSize: 10.5),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }

  Widget _buildTechMappingTab() {
    final testItems = _tests
        .map((t) => '${t['id']} - ${t['test_name']}')
        .toList();
    final techItems = _technicians
        .where((t) => t['is_active'] != false)
        .map(
          (t) => '${t['id']} - ${t['name']} (${t['qualification'] ?? 'Tech'})',
        )
        .toList();

    return ListView(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      children: [
        _panelCard(
          icon: Icons.link_rounded,
          title: 'Map Qualified Technician to Lab Test',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomDropdownSearch(
                label: 'Select Lab Test (from Admin Catalogue)',
                hint: 'Choose a test',
                dropdownItems: testItems,
                value: _mapTechTestId == null
                    ? null
                    : testItems.firstWhere(
                        (e) => e.startsWith('$_mapTechTestId - '),
                        orElse: () => '',
                      ),
                onChanged: (v) {
                  if (v != null && v.contains(' - ')) {
                    setState(
                      () => _mapTechTestId = int.tryParse(v.split(' - ').first),
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
              CustomDropdownSearch(
                label: 'Select Technician',
                hint: 'Choose a qualified technician',
                dropdownItems: techItems,
                value: _mapTechId == null
                    ? null
                    : techItems.firstWhere(
                        (e) => e.startsWith('$_mapTechId - '),
                        orElse: () => '',
                      ),
                onChanged: (v) {
                  if (v != null && v.contains(' - ')) {
                    setState(
                      () => _mapTechId = int.tryParse(v.split(' - ').first),
                    );
                  }
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Primary Assigned Technician'),
                value: _mapTechPrimary,
                onChanged: (v) => setState(() => _mapTechPrimary = v),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (_mapTechTestId == null || _mapTechId == null) {
                    _snack(
                      'Select both a test and a technician.',
                      isError: true,
                    );
                    return;
                  }
                  try {
                    await _ctrl.assignTechnicianToTest(
                      _mapTechId!,
                      _mapTechTestId!,
                      isPrimary: _mapTechPrimary,
                    );
                    _snack('Technician mapped to test.');
                    await _loadAll();
                  } catch (e) {
                    _snack(
                      e.toString().replaceAll('Exception: ', ''),
                      isError: true,
                    );
                  }
                },
                icon: const Icon(Icons.add_link),
                label: const Text('Save Mapping'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _panelCard(
          icon: Icons.list_alt,
          title: 'Active Technician-Test Mappings (${_techMappings.length})',
          child: _techMappings.isEmpty
              ? const Text('No technician-test mappings yet.')
              : Column(
                  children: _techMappings.map((m) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${m['test_name']} → ${m['technician_name']}',
                      ),
                      subtitle: Text(
                        '${m['technician_code']} • ${m['department'] ?? 'Lab'} • ${m['is_primary'] == true ? 'Primary' : 'Backup'}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        onPressed: () async {
                          await _ctrl.removeTechnicianTestMapping(
                            m['id'] as int,
                          );
                          await _loadAll();
                        },
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  Widget _statusDropdownBadge({
    required String currentValue,
    required Color color,
    required List<String> options,
    required bool enabled,
    required ValueChanged<String> onSelected,
  }) {
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            currentValue,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          if (enabled) ...[
            const SizedBox(width: 3),
            Icon(Icons.arrow_drop_down, size: 15, color: color),
          ],
        ],
      ),
    );
    if (!enabled) return badge;
    return PopupMenuButton<String>(
      tooltip: 'Change status',
      padding: EdgeInsets.zero,
      onSelected: onSelected,
      itemBuilder: (_) => options
          .map(
            (opt) => PopupMenuItem<String>(
              value: opt,
              child: Row(
                children: [
                  Icon(Icons.circle, size: 9, color: _statusColor(opt)),
                  const SizedBox(width: 8),
                  Text(
                    opt,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: opt == currentValue
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
      child: badge,
    );
  }

  Widget _panelCard({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withValues(alpha: 0.5)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppTheme.primaryColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 18),
          child,
        ],
      ),
    );
  }

  void _openTechnicianDialog({Map<String, dynamic>? existing}) {
    final nameCtrl = TextEditingController(
      text: (existing?['name'] ?? '').toString(),
    );
    final empCtrl = TextEditingController(
      text: (existing?['employee_id'] ?? '').toString(),
    );
    final phoneCtrl = TextEditingController(
      text: (existing?['contact_number'] ?? '').toString(),
    );
    final emailCtrl = TextEditingController(
      text: (existing?['email'] ?? '').toString(),
    );
    final qualCtrl = TextEditingController(
      text: (existing?['qualification'] ?? 'DMLT').toString(),
    );
    final desigCtrl = TextEditingController(
      text: (existing?['designation'] ?? 'Lab Technician').toString(),
    );
    final deptCtrl = TextEditingController(
      text: (existing?['department'] ?? 'General Laboratory').toString(),
    );
    final sStartCtrl = TextEditingController(
      text: (existing?['shift_start'] ?? '08:00').toString(),
    );
    final sEndCtrl = TextEditingController(
      text: (existing?['shift_end'] ?? '18:00').toString(),
    );
    String status = (existing?['status'] ?? 'Available').toString();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            existing == null ? 'Add Lab Technician' : 'Edit Technician',
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Technician Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: empCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Employee ID *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Contact Number',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Qualification (e.g. DMLT, B.Sc MLT)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: desigCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Designation',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: deptCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Laboratory Department',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: sStartCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Shift Start',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: sEndCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Shift End',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (existing == null) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue:
                          [
                            'Available',
                            'Busy',
                            'On Leave',
                            'Sick Leave',
                            'Training',
                          ].contains(status)
                          ? status
                          : 'Available',
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items:
                          const [
                                'Available',
                                'Busy',
                                'On Leave',
                                'Sick Leave',
                                'Training',
                              ]
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                      onChanged: (v) {
                        if (v != null) setDlg(() => status = v);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final payload = <String, dynamic>{
                  'name': nameCtrl.text.trim(),
                  'employee_id': empCtrl.text.trim(),
                  'contact_number': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'qualification': qualCtrl.text.trim(),
                  'designation': desigCtrl.text.trim(),
                  'department': deptCtrl.text.trim(),
                  'shift_start': sStartCtrl.text.trim(),
                  'shift_end': sEndCtrl.text.trim(),
                  if (existing == null) 'status': status,
                };
                try {
                  if (existing == null) {
                    await _ctrl.createTechnician(payload);
                  } else {
                    await _ctrl.updateTechnicianProfile(
                      existing['id'] as int,
                      payload,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack(
                    existing == null
                        ? 'Technician added.'
                        : 'Technician updated.',
                  );
                  await _loadAll();
                } catch (e) {
                  _snack(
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

  void _openEquipmentDialog({Map<String, dynamic>? existing}) {
    final nameCtrl = TextEditingController(
      text: (existing?['name'] ?? '').toString(),
    );
    final typeCtrl = TextEditingController(
      text: (existing?['machine_type'] ?? '').toString(),
    );
    final mfgCtrl = TextEditingController(
      text: (existing?['manufacturer'] ?? '').toString(),
    );
    final modelCtrl = TextEditingController(
      text: (existing?['model_number'] ?? '').toString(),
    );
    final serialCtrl = TextEditingController(
      text: (existing?['serial_number'] ?? '').toString(),
    );
    final deptCtrl = TextEditingController(
      text: (existing?['department'] ?? 'General Laboratory').toString(),
    );
    final capCtrl = TextEditingController(
      text: (existing?['daily_capacity'] ?? 50).toString(),
    );
    String status = (existing?['status'] ?? 'Active').toString();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            existing == null ? 'Add Lab Equipment' : 'Edit Equipment',
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Equipment Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: typeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Equipment Type * (e.g. Hematology Analyzer)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: mfgCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Manufacturer',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: modelCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Model No.',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: serialCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Serial No.',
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
                          controller: deptCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Department',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: capCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Daily Capacity',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (existing == null) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue:
                          [
                            'Active',
                            'In Use',
                            'Under Maintenance',
                            'Calibration Due',
                            'Out of Service',
                          ].contains(status)
                          ? status
                          : 'Active',
                      decoration: const InputDecoration(
                        labelText: 'Operating Status',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items:
                          const [
                                'Active',
                                'In Use',
                                'Under Maintenance',
                                'Calibration Due',
                                'Out of Service',
                              ]
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                      onChanged: (v) {
                        if (v != null) setDlg(() => status = v);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final payload = <String, dynamic>{
                  'name': nameCtrl.text.trim(),
                  'machine_type': typeCtrl.text.trim(),
                  'manufacturer': mfgCtrl.text.trim(),
                  'model_number': modelCtrl.text.trim(),
                  'serial_number': serialCtrl.text.trim(),
                  'department': deptCtrl.text.trim(),
                  'daily_capacity': int.tryParse(capCtrl.text.trim()) ?? 50,
                  if (existing == null) 'status': status,
                };
                try {
                  if (existing == null) {
                    await _ctrl.createEquipment(payload);
                  } else {
                    await _ctrl.updateEquipment(existing['id'] as int, payload);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack(
                    existing == null
                        ? 'Equipment added.'
                        : 'Equipment updated.',
                  );
                  await _loadAll();
                } catch (e) {
                  _snack(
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
