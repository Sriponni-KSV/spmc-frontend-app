import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../utils/app_theme.dart';
import '../utils/app_localizations.dart';
import '../widgets/custom_dropdown_search.dart';
import '../controllers/ipd_controller.dart';
import '../services/bed_sync_service.dart';
import '../widgets/interactive_ward_bed_grid.dart';

class IpdBedsCatalogView extends StatefulWidget {
  final bool isMobile;

  const IpdBedsCatalogView({
    Key? key,
    this.isMobile = false,
  }) : super(key: key);

  @override
  State<IpdBedsCatalogView> createState() => _IpdBedsCatalogViewState();
}

class _IpdBedsCatalogViewState extends State<IpdBedsCatalogView> {
  final IpdController _ipdController = IpdController();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _beds = [];
  bool _isLoading = false;
  String? _errorMessage;

  String _searchQuery = '';
  String _selectedWardFilter = 'All';
  String _selectedStatusFilter = 'All';
  int _currentPage = 0;
  final int _itemsPerPage = 10;
  bool _isGridView = false;

  @override
  void initState() {
    super.initState();
    BedSyncService.instance.acquire();
    BedSyncService.instance.bedsNotifier.addListener(_onLiveBedsChanged);
    _loadBeds();
  }

  @override
  void dispose() {
    BedSyncService.instance.bedsNotifier.removeListener(_onLiveBedsChanged);
    BedSyncService.instance.release();
    _searchController.dispose();
    super.dispose();
  }

  void _onLiveBedsChanged() {
    if (!mounted) return;
    final live = BedSyncService.instance.beds;
    if (live.isNotEmpty) {
      setState(() => _beds = live);
    }
  }

  Future<void> _loadBeds({bool showFeedback = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final bedsList = await _ipdController.fetchBeds();
      if (mounted) {
        setState(() {
          _beds = bedsList;
          _isLoading = false;
        });
        if (showFeedback) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('IPD bed records, statuses, and dashboard counts refreshed successfully.'),
              duration: Duration(seconds: 2),
              backgroundColor: AppTheme.secondaryColor,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
        if (showFeedback) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to refresh beds: $e'),
              duration: const Duration(seconds: 3),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    }
  }

  // ─── Filtered Data ─────────────────────────────────────────────────────────

  List<Map<String, dynamic>> get _filteredBeds {
    return _beds.where((bed) {
      final bedNum = (bed['bed_number'] ?? '').toString().toLowerCase();
      final ward = (bed['ward_type'] ?? '').toString().toLowerCase();
      final status = (bed['status'] ?? '').toString().toLowerCase();
      final q = _searchQuery.toLowerCase().trim();

      final matchesQuery = q.isEmpty || bedNum.contains(q) || ward.contains(q);
      final matchesWard = _selectedWardFilter == 'All' ||
          ward == _selectedWardFilter.toLowerCase();
      final matchesStatus = _selectedStatusFilter == 'All' ||
          status == _selectedStatusFilter.toLowerCase();

      return matchesQuery && matchesWard && matchesStatus;
    }).toList();
  }

  List<String> get _availableWards {
    final Set<String> wards = {'General', 'Semi-Private', 'Private', 'ICU', 'Recovery Room'};
    for (final b in _beds) {
      final w = (b['ward_type'] ?? '').toString();
      if (w.isNotEmpty) wards.add(w);
    }
    return wards.toList();
  }

  // ─── Add Bed Dialog ────────────────────────────────────────────────────────

  void _showAddBedDialog() {
    final formKey = GlobalKey<FormState>();
    final bedNumController = TextEditingController();
    String? selectedWard;
    String? selectedStatus;
    bool isSaving = false;
    String? dialogError;

    final wards = List<String>.from(_availableWards);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (modalCtx, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 480,
              padding: const EdgeInsets.all(24),
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title Bar
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.hotel_outlined,
                            color: AppTheme.primaryColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            context.tr('add_new_bed', fallback: 'Add New IPD Bed'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: isSaving ? null : () => Navigator.of(dialogCtx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(height: 1),
                    const SizedBox(height: 18),

                    // Inline Error Notice (if any)
                    if (dialogError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.dangerColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.dangerColor.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline, color: AppTheme.dangerColor, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: const TextStyle(
                                  color: AppTheme.dangerColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Bed Number Field
                    _buildLabel('Bed Number *'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: bedNumController,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\-\s]')),
                        LengthLimitingTextInputFormatter(20),
                      ],
                      decoration: InputDecoration(
                        hintText: 'e.g. G-109, SP-205, ICU-406',
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppTheme.dangerColor),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Bed number is required';
                        }
                        if (val.trim().length < 2) {
                          return 'Minimum 2 characters required';
                        }
                        if (!RegExp(r'[0-9]').hasMatch(val.trim())) {
                          return 'Bed number cannot contain only alphabets. Must include numbers (e.g. G-101, B-12)';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Ward Category Dropdown
                    _buildLabel('Ward Category *'),
                    const SizedBox(height: 6),
                    CustomDropdownSearch(
                      label: '',
                      hint: 'Select Ward Category',
                      value: selectedWard,
                      dropdownItems: wards,
                      isEnabled: !isSaving,
                      onChanged: (val) {
                        setDialogState(() => selectedWard = val);
                      },
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Ward category is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Initial Status Dropdown
                    _buildLabel('Initial Status *'),
                    const SizedBox(height: 6),
                    CustomDropdownSearch(
                      label: '',
                      hint: 'Select Initial Status',
                      value: selectedStatus,
                      dropdownMap: const {
                        'Available': 'Available (Ready for admission)',
                        'Reserved': 'Reserved (Patient Hold / Scheduled)',
                        'Maintenance': 'Under Maintenance',
                        'Cleaning': 'Cleaning / Sanitizing',
                      },
                      isEnabled: !isSaving,
                      onChanged: (val) {
                        setDialogState(() => selectedStatus = val);
                      },
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Initial status is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: isSaving ? null : () => Navigator.of(dialogCtx).pop(),
                          style: AppTheme.cancelButton,
                          child: Text(context.tr('cancel', fallback: 'Cancel')),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  if (selectedWard == null || selectedWard!.trim().isEmpty) {
                                    setDialogState(() => dialogError = 'Please select a ward category');
                                    return;
                                  }
                                  if (selectedStatus == null || selectedStatus!.trim().isEmpty) {
                                    setDialogState(() => dialogError = 'Please select an initial status');
                                    return;
                                  }
                                  setDialogState(() {
                                    isSaving = true;
                                    dialogError = null;
                                  });
                                  final nav = Navigator.of(dialogCtx);
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    final newBedNum = bedNumController.text.trim().toUpperCase();
                                    await _ipdController.createBed(
                                      bedNumber: newBedNum,
                                      wardType: selectedWard!,
                                      status: selectedStatus!,
                                    );
                                    if (mounted) {
                                      nav.pop();
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text('Bed $newBedNum added successfully'),
                                          backgroundColor: AppTheme.secondaryColor,
                                        ),
                                      );
                                      _loadBeds();
                                    }
                                  } catch (e) {
                                    setDialogState(() {
                                      isSaving = false;
                                      dialogError = e.toString().replaceAll('Exception: ', '');
                                    });
                                  }
                                },
                          style: AppTheme.primaryButton,
                          child: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(context.tr('save', fallback: 'Save Bed')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ─── Edit Bed Dialog ───────────────────────────────────────────────────────

  void _showEditBedDialog(Map<String, dynamic> bed) {
    final formKey = GlobalKey<FormState>();
    final bedNumController =
        TextEditingController(text: bed['bed_number']?.toString() ?? '');

    String selectedWard = (bed['ward_type']?.toString() ?? 'General').trim();
    if (selectedWard.isEmpty) selectedWard = 'General';
    final initialWard = selectedWard;
    final wards = List<String>.from(_availableWards);
    if (!wards.contains(selectedWard)) {
      wards.add(selectedWard);
    }

    String selectedStatus = (bed['status']?.toString() ?? 'Available').trim();
    const validStatuses = ['Available', 'Occupied', 'Maintenance', 'Cleaning'];
    if (!validStatuses.contains(selectedStatus)) {
      selectedStatus = 'Available';
    }

    final bool isCurrentlyOccupied = selectedStatus == 'Occupied' || bed['admission_id'] != null;
    bool isSaving = false;
    String? dialogError;

    final rawId = bed['id'];
    final int bedId = rawId is int ? rawId : (int.tryParse(rawId?.toString() ?? '') ?? 0);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (modalCtx, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 480,
              padding: const EdgeInsets.all(24),
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title Bar
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.edit_outlined,
                            color: AppTheme.primaryColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${context.tr('edit_bed', fallback: 'Edit Bed')}: ${bed['bed_number']}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: isSaving ? null : () => Navigator.of(dialogCtx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(height: 1),
                    const SizedBox(height: 18),

                    // Inline Error Notice (if any)
                    if (dialogError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.dangerColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.dangerColor.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline, color: AppTheme.dangerColor, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: const TextStyle(
                                  color: AppTheme.dangerColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    if (isCurrentlyOccupied) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309), size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'This bed is currently occupied${bed['patient_name'] != null ? ' by patient ${bed['patient_name']}' : ''}. Direct changes to its ward location ($initialWard) or status are restricted. Any patient relocation must be handled through the proper IPD patient transfer workflow.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF92400E),
                                  height: 1.3,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Bed Number Field
                    _buildLabel('Bed Number *'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: bedNumController,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\-\s]')),
                        LengthLimitingTextInputFormatter(20),
                      ],
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppTheme.dangerColor),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Bed number is required';
                        }
                        if (val.trim().length < 2) {
                          return 'Minimum 2 characters required';
                        }
                        if (!RegExp(r'[0-9]').hasMatch(val.trim())) {
                          return 'Bed number cannot contain only alphabets. Must include numbers (e.g. G-101, B-12)';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Ward Category Dropdown
                    _buildLabel('Ward Category *'),
                    const SizedBox(height: 6),
                    CustomDropdownSearch(
                      label: '',
                      hint: 'Select Ward Category',
                      value: selectedWard,
                      dropdownItems: wards,
                      isEnabled: !isSaving && !isCurrentlyOccupied,
                      onChanged: (val) {
                        if (val != null && val.isNotEmpty) {
                          setDialogState(() => selectedWard = val);
                        }
                      },
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Ward category is required';
                        }
                        if (isCurrentlyOccupied && val.trim().toLowerCase() != initialWard.toLowerCase()) {
                          return 'Cannot change ward of occupied bed directly. Use IPD patient transfer.';
                        }
                        return null;
                      },
                    ),
                    if (isCurrentlyOccupied) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Location cannot be changed while bed is occupied. Use IPD Patient Transfer.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.amber.shade900,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Status Dropdown
                    _buildLabel('Status *'),
                    const SizedBox(height: 6),
                    CustomDropdownSearch(
                      label: '',
                      hint: 'Select Status',
                      value: selectedStatus,
                      dropdownMap: const {
                        'Available': 'Available (Ready for admission)',
                        'Occupied': 'Occupied (Patient Admitted)',
                        'Reserved': 'Reserved (Patient Hold / Scheduled)',
                        'Maintenance': 'Under Maintenance',
                        'Cleaning': 'Cleaning / Sanitizing',
                      },
                      isEnabled: !isSaving && !isCurrentlyOccupied,
                      onChanged: (val) {
                        if (val != null && val.isNotEmpty) {
                          setDialogState(() => selectedStatus = val);
                        }
                      },
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Status is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: isSaving ? null : () => Navigator.of(dialogCtx).pop(),
                          style: AppTheme.cancelButton,
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  if (isCurrentlyOccupied && selectedWard.trim().toLowerCase() != initialWard.toLowerCase()) {
                                    setDialogState(() {
                                      dialogError = 'Cannot change the ward/location of an occupied bed directly. Please use the IPD patient transfer workflow.';
                                    });
                                    return;
                                  }
                                  setDialogState(() {
                                    isSaving = true;
                                    dialogError = null;
                                  });
                                  final nav = Navigator.of(dialogCtx);
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    final updatedBedNum = bedNumController.text.trim().toUpperCase();
                                    await _ipdController.updateBed(
                                      id: bedId,
                                      bedNumber: updatedBedNum,
                                      wardType: selectedWard,
                                      status: selectedStatus,
                                    );
                                    if (mounted) {
                                      nav.pop();
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text('Bed $updatedBedNum updated successfully'),
                                          backgroundColor: AppTheme.secondaryColor,
                                        ),
                                      );
                                      _loadBeds();
                                    }
                                  } catch (e) {
                                    setDialogState(() {
                                      isSaving = false;
                                      dialogError = e.toString().replaceAll('Exception: ', '');
                                    });
                                  }
                                },
                          style: AppTheme.primaryButton,
                          child: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Update Bed'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ─── Delete Bed Dialog ─────────────────────────────────────────────────────

  void _showDeleteBedConfirmation(Map<String, dynamic> bed) {
    final bool isOccupied = bed['status'] == 'Occupied';
    final bedNumber = bed['bed_number']?.toString() ?? '';
    final rawId = bed['id'];
    final int bedId = rawId is int ? rawId : (int.tryParse(rawId?.toString() ?? '') ?? 0);
    bool isDeleting = false;
    String? deleteError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (modalCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.dangerColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: AppTheme.dangerColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isOccupied ? 'Cannot Delete Bed' : 'Delete Bed Confirmation',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (deleteError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.dangerColor.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.error_outline, color: AppTheme.dangerColor, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            deleteError!,
                            style: const TextStyle(
                              color: AppTheme.dangerColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (isOccupied)
                  Text(
                    'Bed "$bedNumber" is currently occupied by an admitted patient.\n\nPlease discharge or transfer the patient before attempting to delete this bed from the catalog.',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textPrimaryColor,
                      height: 1.4,
                    ),
                  )
                else
                  Text(
                    'Are you sure you want to permanently delete bed "$bedNumber" from the Master Catalog?\n\nThis will remove it from future admissions.',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textPrimaryColor,
                      height: 1.4,
                    ),
                  ),
              ],
            ),
            actions: [
              OutlinedButton(
                onPressed: isDeleting ? null : () => Navigator.of(dialogCtx).pop(),
                style: AppTheme.cancelButton,
                child: Text(isOccupied ? 'Close' : 'Cancel'),
              ),
              if (!isOccupied && bedId > 0)
                ElevatedButton(
                  onPressed: isDeleting
                      ? null
                      : () async {
                          setDialogState(() {
                            isDeleting = true;
                            deleteError = null;
                          });
                          final nav = Navigator.of(dialogCtx);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await _ipdController.deleteBed(bedId);
                            if (mounted) {
                              nav.pop();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('Bed "$bedNumber" deleted successfully'),
                                  backgroundColor: AppTheme.secondaryColor,
                                ),
                              );
                              _loadBeds();
                            }
                          } catch (e) {
                            setDialogState(() {
                              isDeleting = false;
                              deleteError = e.toString().replaceAll('Exception: ', '');
                            });
                          }
                        },
                  style: AppTheme.dangerButton,
                  child: isDeleting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Delete Bed'),
                ),
            ],
          );
        },
      ),
    );
  }

  // ─── Main UI Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredBeds;
    final totalItems = filtered.length;
    final totalPages = (totalItems / _itemsPerPage).ceil();

    if (_currentPage >= totalPages && totalPages > 0) {
      _currentPage = totalPages - 1;
    }
    if (_currentPage < 0) _currentPage = 0;

    final paginatedItems = filtered
        .skip(_currentPage * _itemsPerPage)
        .take(_itemsPerPage)
        .toList();

    return SingleChildScrollView(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          _buildHeaderBar(),
          const SizedBox(height: 20),

          if (_isGridView) ...[
            InteractiveWardBedGrid(
              beds: _beds,
              isMobile: widget.isMobile,
              onRefresh: _loadBeds,
              onStatusChanged: (bed, newStatus) async {
                final bedId = bed['id'];
                if (bedId == null) return;
                final bool hasActivePatient = bed['admission_id'] != null ||
                    (bed['patient_name'] != null && bed['patient_name'].toString().trim().isNotEmpty) ||
                    (bed['status']?.toString().toLowerCase() == 'occupied');
                if (hasActivePatient && newStatus == 'Available') {
                  final pName = bed['patient_name'] ?? 'admitted patient';
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Cannot mark bed ${bed['bed_number']} as Available. Active patient "$pName" is assigned to this bed. Complete the discharge process first.'),
                      backgroundColor: AppTheme.dangerColor,
                    ),
                  );
                  return;
                }
                try {
                  await _ipdController.updateBedStatus(id: bedId, status: newStatus);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Bed ${bed['bed_number']} status changed to $newStatus'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                  _loadBeds();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error updating bed: $e'),
                        backgroundColor: AppTheme.dangerColor,
                      ),
                    );
                  }
                }
              },
            ),
          ] else ...[
            // KPI Stats Row
            _buildKpiStatsRow(),
            const SizedBox(height: 20),

            // Filter Controls
            _buildFilterControls(),
            const SizedBox(height: 16),

            // Bed List / Table Card
            _buildBedsTableCard(paginatedItems, totalItems, totalPages),
          ],
        ],
      ),
    );
  }

  Widget _buildHeaderBar() {
    return Container(
      padding: EdgeInsets.all(widget.isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.cardShadow,
      ),
      child: widget.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeaderTitle(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _buildSearchBar()),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: _isGridView ? 'Switch to Table View' : 'Switch to Graphical Ward Grid',
                      icon: Icon(
                        _isGridView ? Icons.table_chart_outlined : Icons.grid_view_rounded,
                        color: AppTheme.primaryColor,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      onPressed: () => setState(() => _isGridView = !_isGridView),
                    ),
                    const SizedBox(width: 6),
                    _buildAddButton(),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Refresh Beds',
                      icon: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryColor),
                            )
                          : const Icon(Icons.refresh, color: AppTheme.primaryColor),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      onPressed: _isLoading ? null : () => _loadBeds(showFeedback: true),
                    ),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: _buildHeaderTitle()),
                const SizedBox(width: 16),
                SizedBox(width: 280, child: _buildSearchBar()),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: _isGridView ? 'Switch to Table View' : 'Switch to Graphical Ward Grid',
                  icon: Icon(
                    _isGridView ? Icons.table_chart_outlined : Icons.grid_view_rounded,
                    color: AppTheme.primaryColor,
                  ),
                  onPressed: () => setState(() => _isGridView = !_isGridView),
                ),
                const SizedBox(width: 8),
                _buildAddButton(),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Refresh Beds',
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryColor),
                        )
                      : const Icon(Icons.refresh, color: AppTheme.primaryColor),
                  onPressed: _isLoading ? null : () => _loadBeds(showFeedback: true),
                ),
              ],
            ),
    );
  }

  Widget _buildHeaderTitle() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.hotel_outlined,
            color: AppTheme.primaryColor,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('ipd_bed_catalog', fallback: 'IPD Beds Master Catalog'),
                style: TextStyle(
                  fontSize: widget.isMobile ? 16.5 : 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                context.tr('manage_ipd_beds_subtitle', fallback: 'Configure hospital beds, wards, and admission availability'),
                style: TextStyle(
                  fontSize: widget.isMobile ? 11.5 : 12,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (val) {
        setState(() {
          _searchQuery = val;
          _currentPage = 0;
        });
      },
      decoration: InputDecoration(
        hintText: 'Search bed number or ward...',
        prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.textSecondaryColor),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _currentPage = 0;
                  });
                },
              )
            : null,
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return ElevatedButton.icon(
      onPressed: _showAddBedDialog,
      icon: const Icon(Icons.add, size: 18),
      label: Text(context.tr('add_bed', fallback: 'Add Bed')),
      style: widget.isMobile
          ? AppTheme.primaryButton.copyWith(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            )
          : AppTheme.primaryButton,
    );
  }

  // ─── KPI Stats Row ─────────────────────────────────────────────────────────

  Widget _buildKpiStatsRow() {
    final total = _beds.length;
    final available = _beds.where((b) => b['status'] == 'Available').length;
    final occupied = _beds.where((b) => b['status'] == 'Occupied').length;
    final maintenance = _beds.where((b) => b['status'] != 'Available' && b['status'] != 'Occupied').length;

    if (widget.isMobile) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = math.max(0.0, (constraints.maxWidth - 12) / 2);
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: cardWidth,
                child: _buildKpiCard('Total Beds', '$total', Icons.hotel_outlined, AppTheme.primaryColor),
              ),
              SizedBox(
                width: cardWidth,
                child: _buildKpiCard('Available', '$available', Icons.check_circle_outline, AppTheme.secondaryColor),
              ),
              SizedBox(
                width: cardWidth,
                child: _buildKpiCard('Occupied', '$occupied', Icons.personal_injury_outlined, AppTheme.logoRed),
              ),
              SizedBox(
                width: cardWidth,
                child: _buildKpiCard('Maintenance', '$maintenance', Icons.build_outlined, AppTheme.warningColor),
              ),
            ],
          );
        },
      );
    }

    return Row(
      children: [
        Expanded(
          child: _buildKpiCard('Total Beds', '$total', Icons.hotel_outlined, AppTheme.primaryColor),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildKpiCard('Available Beds', '$available', Icons.check_circle_outline, AppTheme.secondaryColor),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildKpiCard('Occupied Beds', '$occupied', Icons.personal_injury_outlined, AppTheme.logoRed),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildKpiCard('Under Maintenance', '$maintenance', Icons.build_outlined, AppTheme.warningColor),
        ),
      ],
    );
  }

  Widget _buildKpiCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.isMobile ? 12 : 18,
        vertical: widget.isMobile ? 12 : 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor.withValues(alpha: 0.6)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(widget.isMobile ? 8 : 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: widget.isMobile ? 18 : 22),
          ),
          SizedBox(width: widget.isMobile ? 10 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: widget.isMobile ? 20 : 22,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: widget.isMobile ? 11.5 : 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textSecondaryColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Filter Controls ───────────────────────────────────────────────────────

  Widget _buildFilterControls() {
    final wards = ['All', ..._availableWards];
    final statuses = ['All', 'Available', 'Occupied', 'Reserved', 'Cleaning', 'Maintenance'];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: widget.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildWardChips(wards),
                const SizedBox(height: 10),
                _buildStatusDropdown(statuses),
              ],
            )
          : Row(
              children: [
                const Text(
                  'Ward Category:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _buildWardChips(wards)),
                const SizedBox(width: 16),
                _buildStatusDropdown(statuses),
              ],
            ),
    );
  }

  Widget _buildWardChips(List<String> wards) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: wards.map((w) {
          final isSelected = _selectedWardFilter == w;
          final count = w == 'All'
              ? _beds.length
              : _beds.where((b) => b['ward_type'] == w).length;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('$w ($count)'),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _selectedWardFilter = w;
                    _currentPage = 0;
                  });
                }
              },
              selectedColor: AppTheme.primaryColor,
              backgroundColor: const Color(0xFFF1F5F9),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : AppTheme.textPrimaryColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(
                  color: isSelected ? AppTheme.primaryColor : Colors.transparent,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStatusDropdown(List<String> statuses) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedStatusFilter,
          icon: const Icon(Icons.arrow_drop_down, size: 20),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimaryColor,
          ),
          items: statuses.map((s) {
            return DropdownMenuItem<String>(
              value: s,
              child: Text('Status: $s'),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _selectedStatusFilter = val;
                _currentPage = 0;
              });
            }
          },
        ),
      ),
    );
  }

  // ─── Beds Table Card ───────────────────────────────────────────────────────

  Widget _buildBedsTableCard(
    List<Map<String, dynamic>> paginatedItems,
    int totalItems,
    int totalPages,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Table header info
          Padding(
            padding: EdgeInsets.fromLTRB(
              widget.isMobile ? 16 : 20,
              16,
              widget.isMobile ? 16 : 20,
              12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Hospital Beds ($totalItems beds found)',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
                if (_isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),

          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.error_outline, size: 36, color: AppTheme.dangerColor),
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage!,
                      style: const TextStyle(color: AppTheme.dangerColor),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _loadBeds,
                      style: AppTheme.primaryButton,
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          else if (_isLoading && _beds.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (paginatedItems.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.hotel_outlined,
                      size: 48,
                      color: AppTheme.textSecondaryColor.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No beds match your filter criteria.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _showAddBedDialog,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Bed'),
                      style: AppTheme.outlinedButton,
                    ),
                  ],
                ),
              ),
            )
          else if (widget.isMobile)
            // Mobile Card View
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: paginatedItems.length,
              separatorBuilder: (context, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final bed = paginatedItems[index];
                return _buildMobileBedCard(bed, index);
              },
            )
          else
            // Desktop Table View
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.resolveWith(
                        (states) => AppTheme.getTableHeadingRowColor(context),
                      ),
                      headingTextStyle: AppTheme.tableHeadingTextStyle(context),
                      dataTextStyle: TextStyle(
                        fontSize: 13,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                      columns: [
                        AppTheme.dataColumnHeader(context: context, label: 'S.No', icon: Icons.tag),
                        AppTheme.dataColumnHeader(context: context, label: 'Bed Number', icon: Icons.single_bed_outlined),
                        AppTheme.dataColumnHeader(context: context, label: 'Ward Category', icon: Icons.meeting_room_outlined),
                        AppTheme.dataColumnHeader(context: context, label: 'Status', icon: Icons.verified_outlined),
                        AppTheme.dataColumnHeader(context: context, label: 'Last Updated', icon: Icons.update_outlined),
                        AppTheme.dataColumnHeader(context: context, label: 'Actions', icon: Icons.settings_outlined),
                      ],
                      rows: List.generate(paginatedItems.length, (index) {
                        final bed = paginatedItems[index];
                        final sNo = (_currentPage * _itemsPerPage) + index + 1;
                        final bedNum = (bed['bed_number'] ?? '--').toString();
                        final ward = (bed['ward_type'] ?? '--').toString();
                        final status = (bed['status'] ?? 'Available').toString();
                        final updated = _formatDate(bed['updated_at']?.toString());
                        final bool isOccupied = status == 'Occupied';

                        return DataRow(
                          cells: [
                            DataCell(Text('$sNo')),
                            DataCell(_buildBedBadge(bedNum)),
                            DataCell(_buildWardBadge(ward)),
                            DataCell(_buildStatusBadge(status)),
                            DataCell(Text(updated, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor))),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Tooltip(
                                    message: 'Edit Bed Details',
                                    child: InkWell(
                                      onTap: () => _showEditBedDialog(bed),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryColor.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: AppTheme.primaryColor.withValues(alpha: 0.25),
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.edit_outlined, size: 14, color: AppTheme.primaryColor),
                                            SizedBox(width: 4),
                                            Text(
                                              'Edit',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppTheme.primaryColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Tooltip(
                                    message: isOccupied
                                        ? 'Cannot delete bed while occupied by an admitted patient'
                                        : 'Delete Bed',
                                    child: InkWell(
                                      onTap: () => _showDeleteBedConfirmation(bed),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: isOccupied
                                              ? Colors.grey.shade100
                                              : AppTheme.dangerColor.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: isOccupied
                                                ? Colors.grey.shade300
                                                : AppTheme.dangerColor.withValues(alpha: 0.25),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.delete_outline,
                                              size: 14,
                                              color: isOccupied ? Colors.grey.shade500 : AppTheme.dangerColor,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Delete',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: isOccupied ? Colors.grey.shade500 : AppTheme.dangerColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                );
              },
            ),

          // Pagination Footer
          if (totalPages > 1) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Page ${_currentPage + 1} of $totalPages ($totalItems total)',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: _currentPage > 0
                            ? () => setState(() => _currentPage--)
                            : null,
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
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileBedCard(Map<String, dynamic> bed, int index) {
    final sNo = (_currentPage * _itemsPerPage) + index + 1;
    final bedNum = (bed['bed_number'] ?? '--').toString();
    final ward = (bed['ward_type'] ?? '--').toString();
    final status = (bed['status'] ?? 'Available').toString();
    final updated = _formatDate(bed['updated_at']?.toString());

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    '#$sNo',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildBedBadge(bedNum),
                ],
              ),
              _buildStatusBadge(status),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildWardBadge(ward),
              Text(
                'Updated: $updated',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showEditBedDialog(bed),
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: const Text('Edit'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryColor,
                  side: const BorderSide(color: AppTheme.borderColor),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => _showDeleteBedConfirmation(bed),
                icon: const Icon(Icons.delete_outline, size: 15),
                label: const Text('Delete'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: status == 'Occupied' ? Colors.grey : AppTheme.dangerColor,
                  side: BorderSide(
                    color: status == 'Occupied' ? Colors.grey.shade300 : AppTheme.dangerColor.withValues(alpha: 0.5),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  Widget _buildLabel(String label) {
    final bool hasStar = label.endsWith(' *') || label.endsWith('*');
    final String baseText = hasStar
        ? label.replaceAll('*', '').trim()
        : label;

    return RichText(
      text: TextSpan(
        text: baseText,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimaryColor,
        ),
        children: [
          if (hasStar)
            const TextSpan(
              text: ' *',
              style: TextStyle(
                color: AppTheme.dangerColor,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBedBadge(String bedNum) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Text(
        bedNum,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
          color: AppTheme.textPrimaryColor,
        ),
      ),
    );
  }

  Widget _buildWardBadge(String ward) {
    Color color;
    switch (ward.toLowerCase()) {
      case 'general':
        color = const Color(0xFF2563EB); // Blue
        break;
      case 'semi-private':
        color = const Color(0xFF7C3AED); // Purple
        break;
      case 'private':
        color = const Color(0xFF059669); // Emerald
        break;
      case 'icu':
        color = const Color(0xFFDC2626); // Red
        break;
      default:
        color = AppTheme.primaryColor;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        ward,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg;
    Color fg;
    IconData icon;

    switch (status.toLowerCase()) {
      case 'available':
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF166534);
        icon = Icons.check_circle_outline;
        break;
      case 'occupied':
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFF991B1B);
        icon = Icons.personal_injury_outlined;
        break;
      case 'maintenance':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFF92400E);
        icon = Icons.build_outlined;
        break;
      case 'cleaning':
        bg = const Color(0xFFE0F2FE);
        fg = const Color(0xFF0369A1);
        icon = Icons.cleaning_services_outlined;
        break;
      default:
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        icon = Icons.info_outline;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            status,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '--';
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
    } catch (_) {
      return dateStr;
    }
  }
}
