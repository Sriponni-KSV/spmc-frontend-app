import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../config/api_config.dart';
import '../services/token_service.dart';

class AdminLabTestsCatalogView extends StatefulWidget {
  final bool isMobile;

  const AdminLabTestsCatalogView({super.key, this.isMobile = false});

  @override
  State<AdminLabTestsCatalogView> createState() => _AdminLabTestsCatalogViewState();
}

class _AdminLabTestsCatalogViewState extends State<AdminLabTestsCatalogView> {
  bool _isLoading = false;
  String? _errorMessage;
  List<Map<String, dynamic>> _tests = [];
  String _searchQuery = '';
  int _currentPage = 0;
  final int _itemsPerPage = 12;

  @override
  void initState() {
    super.initState();
    _fetchTests();
  }

  Future<void> _fetchTests() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = Provider.of<AuthProvider>(context, listen: false).token ?? await TokenService.getToken();
      final uri = Uri.parse('${ApiEndpoints.baseUrl}/lab/test-master');
      final res = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (data['success'] == true && data['data'] is List) {
          setState(() {
            _tests = List<Map<String, dynamic>>.from(data['data']);
            _isLoading = false;
          });
          return;
        }
      }
      throw Exception('Failed to load lab tests (${res.statusCode})');
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _filteredTests {
    if (_searchQuery.trim().isEmpty) return _tests;
    final q = _searchQuery.toLowerCase();
    return _tests.where((t) {
      final name = (t['test_name'] ?? '').toString().toLowerCase();
      final desc = (t['description'] ?? '').toString().toLowerCase();
      return name.contains(q) || desc.contains(q);
    }).toList();
  }

  Future<void> _showAddEditTestDialog([Map<String, dynamic>? item]) async {
    final bool isEdit = item != null;
    final nameCtrl = TextEditingController(text: item?['test_name']?.toString() ?? '');
    final tatCtrl = TextEditingController(
      text: item != null ? (item['target_tat_minutes']?.toString() ?? '30') : '30',
    );
    final durationCtrl = TextEditingController(
      text: item != null ? (item['processing_duration_minutes']?.toString() ?? '30') : '30',
    );
    final descCtrl = TextEditingController(text: item?['description']?.toString() ?? '');
    final sampleTypeCtrl = TextEditingController(text: item?['sample_type']?.toString() ?? '');
    const categories = [
      'Blood Tests',
      'Urine Tests',
      'Hematology',
      'Biochemistry',
      'Serology',
      'Hormone Tests',
      'Clinical Pathology',
      'Microbiology',
      'X-Ray',
      'Ultrasound Scan',
      'CT Scan',
      'MRI Scan',
    ];
    String selectedCategory = (item?['category'] ?? 'Blood Tests').toString();
    if (!categories.contains(selectedCategory)) {
      selectedCategory = 'Blood Tests';
    }

    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(
                isEdit ? Icons.edit_note : Icons.add_circle_outline,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 8),
              Text(
                isEdit ? 'Edit Lab Test' : 'Add Lab Test',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        label: AppTheme.requiredLabel('Test Name *'),
                        hintText: 'e.g. Complete Blood Count (CBC)',
                        prefixIcon: const Icon(Icons.science_outlined),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Test name is required' : null,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: tatCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              label: AppTheme.requiredLabel('Target TAT (mins) *'),
                              hintText: 'e.g. 30',
                              prefixIcon: const Icon(Icons.timer_outlined),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              final n = int.tryParse(v.trim());
                              if (n == null || n <= 0) return 'Valid minutes';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: durationCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              label: AppTheme.requiredLabel('Duration (mins) *'),
                              hintText: 'e.g. 20',
                              prefixIcon: const Icon(Icons.hourglass_bottom_outlined),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              final n = int.tryParse(v.trim());
                              if (n == null || n <= 0) return 'Valid minutes';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Investigation Category *',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: categories
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) selectedCategory = v;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: sampleTypeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Sample / Modality Type',
                        hintText: 'e.g. Whole Blood, Urine, Serum, Imaging',
                        prefixIcon: Icon(Icons.biotech_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description / Clinical Notes',
                        hintText: 'e.g. Platelets, Hemoglobin, WBC differential',
                        prefixIcon: Icon(Icons.info_outline),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.check, size: 18),
              label: Text(isEdit ? 'Update' : 'Create'),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(ctx);
                await _saveTest(
                  id: item?['id'],
                  testName: nameCtrl.text.trim(),
                  category: selectedCategory,
                  sampleType: sampleTypeCtrl.text.trim(),
                  targetTatMinutes: int.parse(tatCtrl.text.trim()),
                  processingDurationMinutes: int.parse(durationCtrl.text.trim()),
                  description: descCtrl.text.trim(),
                  isEdit: isEdit,
                );
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveTest({
    int? id,
    required String testName,
    required String category,
    required String sampleType,
    required int targetTatMinutes,
    required int processingDurationMinutes,
    required String description,
    required bool isEdit,
  }) async {
    setState(() => _isLoading = true);
    try {
      final token = Provider.of<AuthProvider>(context, listen: false).token ?? await TokenService.getToken();
      final uri = isEdit
          ? Uri.parse('${ApiEndpoints.baseUrl}/lab/test-master/$id')
          : Uri.parse('${ApiEndpoints.baseUrl}/lab/test-master');

      final body = json.encode({
        'test_name': testName,
        'category': category,
        'sample_type': sampleType.isEmpty ? null : sampleType,
        'target_tat_minutes': targetTatMinutes,
        'processing_duration_minutes': processingDurationMinutes,
        'description': description,
      });

      final res = isEdit
          ? await http.put(
              uri,
              headers: {
                'Content-Type': 'application/json',
                if (token != null) 'Authorization': 'Bearer $token',
              },
              body: body,
            )
          : await http.post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                if (token != null) 'Authorization': 'Bearer $token',
              },
              body: body,
            );

      final data = json.decode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && data['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isEdit ? 'Lab test updated!' : 'Lab test created!'),
              backgroundColor: Colors.green,
            ),
          );
        }
        await _fetchTests();
      } else {
        throw Exception(data['message'] ?? 'Failed to save lab test');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteTest(int id, String testName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('Confirm Delete'),
          ],
        ),
        content: Text('Are you sure you want to delete lab test "$testName"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    try {
      final token = Provider.of<AuthProvider>(context, listen: false).token ?? await TokenService.getToken();
      final uri = Uri.parse('${ApiEndpoints.baseUrl}/lab/test-master/$id');
      final res = await http.delete(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      final data = json.decode(res.body);
      if (res.statusCode == 200 && data['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Lab test deleted!'), backgroundColor: Colors.green),
          );
        }
        await _fetchTests();
      } else {
        throw Exception(data['message'] ?? 'Failed to delete lab test');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTests;
    final totalItems = filtered.length;
    final totalPages = (totalItems / _itemsPerPage).ceil();
    if (_currentPage >= totalPages && totalPages > 0) {
      _currentPage = totalPages - 1;
    }
    if (_currentPage < 0) _currentPage = 0;

    final paginated = filtered.skip(_currentPage * _itemsPerPage).take(_itemsPerPage).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Controls
        Container(
          padding: EdgeInsets.fromLTRB(
            widget.isMobile ? 16 : 24,
            widget.isMobile ? 16 : 20,
            widget.isMobile ? 16 : 24,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              widget.isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.teal.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.biotech_outlined, color: Colors.teal, size: 22),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Lab Tests Master Catalog',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Total: $totalItems tests configured for doctor lab orders & technician scheduling',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 42,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add Lab Test', style: TextStyle(fontWeight: FontWeight.w600)),
                            onPressed: () => _showAddEditTestDialog(),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.teal.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(Icons.biotech_outlined, color: Colors.teal, size: 22),
                                  ),
                                  const SizedBox(width: 12),
                                  const Flexible(
                                    child: Text(
                                      'Lab Tests Master Catalog',
                                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Total: $totalItems tests configured for doctor lab orders & technician scheduling',
                                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add Lab Test'),
                          onPressed: () => _showAddEditTestDialog(),
                        ),
                      ],
                    ),
              const SizedBox(height: 16),
              // Search Input
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: TextField(
                        onChanged: (val) => setState(() {
                          _searchQuery = val;
                          _currentPage = 0;
                        }),
                        decoration: const InputDecoration(
                          hintText: 'Search test name or description...',
                          hintStyle: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor),
                          prefixIcon: Icon(Icons.search, size: 20, color: AppTheme.textSecondaryColor),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: AppTheme.primaryColor),
                    tooltip: 'Refresh',
                    onPressed: _fetchTests,
                  ),
                ],
              ),
            ],
          ),
        ),

        // Main Table / Mobile Cards Area
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: widget.isMobile ? 16 : 24),
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                            const SizedBox(height: 12),
                            Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent)),
                            const SizedBox(height: 12),
                            ElevatedButton(onPressed: _fetchTests, child: const Text('Retry')),
                          ],
                        ),
                      )
                    : filtered.isEmpty
                        ? const Center(
                            child: Text('No lab tests found matching your search.',
                                style: TextStyle(color: AppTheme.textSecondaryColor)),
                          )
                        : LayoutBuilder(
                            builder: (ctx, box) {
                              if (widget.isMobile || box.maxWidth < 720) {
                                return _buildMobileList(paginated, totalPages, totalItems);
                              }
                              return _buildTable(paginated, totalPages, totalItems);
                            },
                          ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaginationFooter(int totalPages, int totalItems) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: widget.isMobile ? 14 : 20, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.getTableHeadingRowColor(context),
        border: Border(top: BorderSide(color: AppTheme.getBorderColor(context))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Page ${_currentPage + 1} of $totalPages ($totalItems items)',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: _currentPage > 0 ? () => setState(() => _currentPage--) : null,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: _currentPage < totalPages - 1
                    ? () => setState(() => _currentPage++)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobileList(List<Map<String, dynamic>> items, int totalPages, int totalItems) {
    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (ctx, idx) {
              final item = items[idx];
              final sNo = (_currentPage * _itemsPerPage) + idx + 1;
              final tat = item['target_tat_minutes']?.toString() ?? '30';
              final dur = item['processing_duration_minutes']?.toString() ?? '30';
              final desc = item['description']?.toString().trim() ?? '';

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.teal.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            '$sNo',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              color: Colors.teal,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['test_name']?.toString() ?? '--',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              if (desc.isNotEmpty && desc != '--') ...[
                                const SizedBox(height: 3),
                                Text(
                                  desc,
                                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: AppTheme.borderColor),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.blueAccent.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'TAT: $tat mins',
                                style: const TextStyle(
                                  color: Colors.blueAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.teal.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Proc: $dur mins',
                                style: const TextStyle(
                                  color: Colors.teal,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blueAccent),
                              tooltip: 'Edit',
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(6),
                              onPressed: () => _showAddEditTestDialog(item),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                              tooltip: 'Delete',
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(6),
                              onPressed: () => _deleteTest(
                                item['id'],
                                item['test_name']?.toString() ?? 'Lab Test',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (totalPages > 1) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _buildPaginationFooter(totalPages, totalItems),
          ),
        ],
      ],
    );
  }

  Widget _buildTable(List<Map<String, dynamic>> items, int totalPages, int totalItems) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppTheme.borderColor),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            // Standardized Table Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: AppTheme.tableHeaderDecoration(context),
              child: Row(
                children: [
                  SizedBox(
                    width: 60,
                    child: AppTheme.tableHeaderCell(
                      context: context,
                      label: 'S.No',
                      flex: 0,
                    ),
                  ),
                  AppTheme.tableHeaderCell(
                    context: context,
                    label: 'Test Name',
                    flex: 4,
                  ),
                  AppTheme.tableHeaderCell(
                    context: context,
                    label: 'Target TAT',
                    flex: 2,
                    textAlign: TextAlign.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                  ),
                  AppTheme.tableHeaderCell(
                    context: context,
                    label: 'Processing Time',
                    flex: 2,
                    textAlign: TextAlign.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                  ),
                  AppTheme.tableHeaderCell(
                    context: context,
                    label: 'Description',
                    flex: 4,
                  ),
                  SizedBox(
                    width: 96,
                    child: AppTheme.tableHeaderCell(
                      context: context,
                      label: 'Actions',
                      flex: 0,
                      textAlign: TextAlign.center,
                      mainAxisAlignment: MainAxisAlignment.center,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppTheme.borderColor),

            // Rows
            Expanded(
              child: ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1, color: AppTheme.borderColor),
                itemBuilder: (ctx, idx) {
                  final item = items[idx];
                  final sNo = (_currentPage * _itemsPerPage) + idx + 1;
                  final tat = item['target_tat_minutes']?.toString() ?? '30';
                  final dur = item['processing_duration_minutes']?.toString() ?? '30';

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 60,
                          child: Text(
                            '$sNo',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            item['test_name']?.toString() ?? '--',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            '$tat mins',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blueAccent),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            '$dur mins',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.teal),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                            child: Text(
                              item['description']?.toString() ?? '--',
                              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 96,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blueAccent),
                                tooltip: 'Edit',
                                onPressed: () => _showAddEditTestDialog(item),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                tooltip: 'Delete',
                                onPressed: () => _deleteTest(
                                  item['id'],
                                  item['test_name']?.toString() ?? 'Lab Test',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Pagination Footer
            if (totalPages > 1) _buildPaginationFooter(totalPages, totalItems),
          ],
        ),
      ),
    );
  }
}
