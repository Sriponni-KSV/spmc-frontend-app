import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/api_config.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../utils/app_theme.dart';
import '../models/home_visit_model.dart';
import '../models/patient_model.dart';
import '../controllers/home_visit_controller.dart';
import '../controllers/patient_controller.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../widgets/custom_dropdown_search.dart';
import '../utils/modal_history_helper.dart';
import '../utils/app_notification.dart';
import '../utils/app_localizations.dart';
import '../utils/home_visit_i18n.dart';
import '../utils/tamil_transliteration_helper.dart';
import '../providers/language_provider.dart';
import 'home_visit_report_screen.dart';
import 'home_visit_invoice_dialog.dart';
import '../services/home_visit_service.dart';

class HomeVisitListView extends StatefulWidget {
  final Function(int visitId)? onExecuteVisit;
  final Function(int visitId)? onViewSummary;
  final bool showScheduleButton;
  final bool showExecuteButton;
  final bool showHeader;

  const HomeVisitListView({
    super.key,
    this.onExecuteVisit,
    this.onViewSummary,
    this.showScheduleButton = true,
    this.showExecuteButton = true,
    this.showHeader = false,
  });

  @override
  State<HomeVisitListView> createState() => _HomeVisitListViewState();
}

class _HomeVisitListViewState extends State<HomeVisitListView> {
  String _selectedStatusFilter = 'All';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  String _dateFilterType = 'Today';
  DateTime? _selectedCustomDate;
  int _currentPage = 1;
  int _itemsPerPage = 10;
  List<PatientModel> _patientsList = [];
  bool _isLoadingPatients = false;
  Timer? _autoSyncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<HomeVisitController>(context, listen: false).fetchVisits();
      _fetchPatients();
    });
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      Provider.of<HomeVisitController>(
        context,
        listen: false,
      ).fetchVisits(silent: true);
    });
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchPatients() async {
    setState(() => _isLoadingPatients = true);
    try {
      final list = await PatientController().fetchPatients();
      if (mounted) {
        setState(() {
          _patientsList = list;
          _isLoadingPatients = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingPatients = false);
    }
  }

  Future<void> _openInvoiceDialog(HomeVisitModel visit) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final invoiceData = await HomeVisitService().getInvoiceForVisit(visit.id);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      final currentLocale = Provider.of<LanguageProvider>(context, listen: false).locale;
      showDialog(
        context: context,
        builder: (ctx) => Localizations.override(
          context: ctx,
          locale: currentLocale,
          child: HomeVisitInvoiceDialog(
            invoiceData: invoiceData,
            visit: visit,
            onCloseAndComplete: () {
              Provider.of<HomeVisitController>(context, listen: false).fetchVisits();
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      AppNotification.showError(
        context,
        'Failed to load invoice: ${e.toString().replaceAll("Exception: ", "")}',
      );
    }
  }

  Future<void> _generateAndOpenInvoiceDialog(HomeVisitModel visit) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final invoiceData = await HomeVisitService().generateInvoice(visit.id);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      final currentLocale2 = Provider.of<LanguageProvider>(context, listen: false).locale;
      showDialog(
        context: context,
        builder: (ctx) => Localizations.override(
          context: ctx,
          locale: currentLocale2,
          child: HomeVisitInvoiceDialog(
            invoiceData: invoiceData,
            visit: visit,
            onCloseAndComplete: () {
              Provider.of<HomeVisitController>(context, listen: false).fetchVisits();
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      AppNotification.showError(
        context,
        'Failed to generate invoice: ${e.toString().replaceAll("Exception: ", "")}',
      );
    }
  }

  String _normalizeDate(String dateStr) {
    if (dateStr.isEmpty) return '';
    final clean = dateStr.trim().split('T')[0].split(' ')[0];
    final parts = clean.split('-');
    if (parts.length == 3) {
      if (parts[0].length == 4) return clean;
      return "${parts[2]}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}";
    }
    return dateStr;
  }

  Widget _buildSummaryCards(List<HomeVisitModel> allVisits) {
    final totalCount = allVisits.length;
    final scheduledCount = allVisits
        .where((v) => v.status.trim().toLowerCase() == 'scheduled')
        .length;
    final inProgressCount = allVisits.where((v) {
      final s = v.status.trim().toLowerCase();
      return s == 'in-progress' || s == 'in progress';
    }).length;
    final completedCount = allVisits.where((v) {
      final s = v.status.trim().toLowerCase();
      return s == 'completed' || s == 'verified' || s == 'done';
    }).length;

    Widget buildStatCard(String title, int count, IconData icon, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 650;
        if (isNarrow) {
          Widget buildMobileCard(
            String label,
            int count,
            IconData icon,
            Color color,
          ) {
            return Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.025),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(icon, color: color, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$count',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              Row(
                children: [
                  buildMobileCard(
                    context.tr('total', fallback: 'Total'),
                    totalCount,
                    Icons.home_work_outlined,
                    AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 10),
                  buildMobileCard(
                    context.tr('scheduled', fallback: 'Scheduled'),
                    scheduledCount,
                    Icons.calendar_today_outlined,
                    Colors.orange.shade700,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  buildMobileCard(
                    context.tr('active', fallback: 'Active'),
                    inProgressCount,
                    Icons.hourglass_top_outlined,
                    const Color(0xFF0284C7),
                  ),
                  const SizedBox(width: 10),
                  buildMobileCard(
                    context.tr('completed_status', fallback: 'Completed'),
                    completedCount,
                    Icons.check_circle_outline,
                    const Color(0xFF16A34A),
                  ),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            buildStatCard(
              context.tr('total_visits', fallback: 'Total Visits'),
              totalCount,
              Icons.home_work_outlined,
              AppTheme.primaryColor,
            ),
            const SizedBox(width: 12),
            buildStatCard(
              context.tr('scheduled', fallback: 'Scheduled'),
              scheduledCount,
              Icons.calendar_today_outlined,
              Colors.orange,
            ),
            const SizedBox(width: 12),
            buildStatCard(
              context.tr('in_progress', fallback: 'In-Progress'),
              inProgressCount,
              Icons.hourglass_top_outlined,
              AppTheme.primaryColor,
            ),
            const SizedBox(width: 12),
            buildStatCard(
              context.tr('completed_status', fallback: 'Completed'),
              completedCount,
              Icons.check_circle_outline,
              const Color(0xFF16A34A),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchAndDateFilterBar() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 960;
        final authUser = Provider.of<AuthProvider>(context, listen: false).user;
        final isNurse = authUser != null &&
            (authUser.role == 'Nurse' || authUser.role == 'Home Care Nurse');
        final hintText = isNurse
            ? context.tr('search_patient_hint', fallback: 'Search patient, patient ID, visit #...')
            : context.tr('search_patient_admin_hint', fallback: 'Search patient, patient ID, nurse, visit #...');
        final double ctrlHeight = isMobile ? 38 : 42;
        final searchField = SizedBox(
          width: isMobile ? double.infinity : 340,
          height: ctrlHeight,
          child: TextField(
            controller: _searchController,
            style: TextStyle(fontSize: isMobile ? 12.5 : 13.5),
            onChanged: (val) {
              setState(() {
                _searchQuery = val;
                _currentPage = 1;
              });
            },
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                fontSize: isMobile ? 12 : 13,
                color: Colors.grey,
              ),
              prefixIcon: Icon(
                Icons.search,
                size: isMobile ? 17 : 18,
                color: Colors.grey,
              ),
              prefixIconConstraints: isMobile
                  ? const BoxConstraints(minWidth: 36, minHeight: 36)
                  : null,
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.clear,
                        size: 16,
                        color: Colors.grey,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _currentPage = 1;
                        });
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 0,
                horizontal: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppTheme.primaryColor),
              ),
            ),
          ),
        );

        final dateOptions = <String, String>{
          'Today': context.tr('today', fallback: 'Today'),
          'Tomorrow': context.tr('tomorrow', fallback: 'Tomorrow'),
          'All Dates': context.tr('all_dates', fallback: 'All Dates'),
          'Custom': _selectedCustomDate != null
              ? DateFormat('dd-MM-yyyy').format(_selectedCustomDate!)
              : context.tr('pick_date', fallback: 'Pick Date'),
        };

        final statusOptions = <String, String>{
          'All': context.tr('all', fallback: 'All'),
          'Scheduled': context.tr(
            'scheduled_status',
            fallback: context.tr('scheduled', fallback: 'Scheduled'),
          ),
          'In-Progress': context.tr('in_progress', fallback: 'In-Progress'),
          'Completed': context.tr('completed_status', fallback: 'Completed'),
          'Cancelled': context.tr('cancelled', fallback: 'Cancelled'),
        };

        final dateDropdown = CustomDropdownSearch(
          label: '',
          hint: context.tr('date_label', fallback: 'Date'),
          dropdownMap: dateOptions,
          value: _dateFilterType,
          allowFreeText: false,
          readOnly: true,
          height: ctrlHeight,
          fillColor: Colors.white,
          borderColor: AppTheme.primaryColor.withValues(alpha: 0.5),
          focusedBorderColor: AppTheme.primaryColor,
          popupBgColor: Colors.white,
          onChanged: (val) async {
            if (val == null || val.isEmpty) return;
            if (val == 'Custom') {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedCustomDate ?? DateTime.now(),
                firstDate: DateTime(2025),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                setState(() {
                  _dateFilterType = 'Custom';
                  _selectedCustomDate = picked;
                  _currentPage = 1;
                });
              }
            } else {
              setState(() {
                _dateFilterType = val;
                _selectedCustomDate = null;
                _currentPage = 1;
              });
            }
          },
        );

        final statusDropdown = CustomDropdownSearch(
          label: '',
          hint: context.tr('status', fallback: 'Status'),
          dropdownMap: statusOptions,
          value: _selectedStatusFilter,
          allowFreeText: false,
          readOnly: true,
          height: ctrlHeight,
          fillColor: Colors.white,
          borderColor: AppTheme.primaryColor.withValues(alpha: 0.5),
          focusedBorderColor: AppTheme.primaryColor,
          popupBgColor: Colors.white,
          onChanged: (val) {
            if (val == null || val.isEmpty) return;
            setState(() {
              _selectedStatusFilter = val;
              _currentPage = 1;
            });
          },
        );

        final refreshBtn = SizedBox(
          height: ctrlHeight,
          width: ctrlHeight,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: AppTheme.primaryColor.withValues(alpha: 0.5),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Provider.of<HomeVisitController>(
                context,
                listen: false,
              ).fetchVisits();
              _fetchPatients();
            },
            child: Icon(
              Icons.refresh_rounded,
              color: AppTheme.primaryColor,
              size: isMobile ? 18 : 20,
            ),
          ),
        );

        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchField,
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: dateDropdown),
                  const SizedBox(width: 6),
                  Expanded(child: statusDropdown),
                  const SizedBox(width: 6),
                  refreshBtn,
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(flex: 3, child: searchField),
            const SizedBox(width: 10),
            SizedBox(width: 165, child: dateDropdown),
            const SizedBox(width: 10),
            SizedBox(width: 165, child: statusDropdown),
            const SizedBox(width: 8),
            refreshBtn,
          ],
        );
      },
    );
  }

  Widget _buildPaginationBar(
    int totalVisits,
    int totalPages,
    int startIndex,
    int endIndex,
  ) {
    if (totalVisits == 0) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 650;
        return Container(
          margin: EdgeInsets.only(top: isNarrow ? 8 : 12),
          padding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 12 : 16,
            vertical: isNarrow ? 6 : 8,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: AppTheme.cardShadow,
          ),
          child: isNarrow
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        '${startIndex + 1}–$endIndex of $totalVisits',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          context.tr('rows', fallback: 'Rows: '),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey,
                          ),
                        ),
                        DropdownButton<int>(
                          value: _itemsPerPage,
                          isDense: true,
                          underline: const SizedBox.shrink(),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textPrimaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                          items: [5, 10, 20, 50].map((int val) {
                            return DropdownMenuItem<int>(
                              value: val,
                              child: Text('$val'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _itemsPerPage = val;
                                _currentPage = 1;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left, size: 18),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          onPressed: _currentPage > 1
                              ? () => setState(() => _currentPage--)
                              : null,
                        ),
                        Text(
                          '$_currentPage/$totalPages',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right, size: 18),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          onPressed: _currentPage < totalPages
                              ? () => setState(() => _currentPage++)
                              : null,
                        ),
                      ],
                    ),
                  ],
                )
              : SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  context.showingEntries(
                    start: startIndex + 1,
                    end: endIndex,
                    total: totalVisits,
                    itemType: 'visits',
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondaryColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr('rows_per_page', fallback: 'Rows per page: '),
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    DropdownButton<int>(
                      value: _itemsPerPage,
                      underline: const SizedBox.shrink(),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textPrimaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                      items: [5, 10, 20, 50].map((int val) {
                        return DropdownMenuItem<int>(
                          value: val,
                          child: Text('$val'),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _itemsPerPage = val;
                            _currentPage = 1;
                          });
                        }
                      },
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      tooltip: context.tr('previous', fallback: 'Previous'),
                      onPressed: _currentPage > 1
                          ? () => setState(() => _currentPage--)
                          : null,
                    ),
                    Text(
                      context.pageOfTotal(_currentPage, totalPages),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      tooltip: context.tr('next', fallback: 'Next'),
                      onPressed: _currentPage < totalPages
                          ? () => setState(() => _currentPage++)
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 700;
    return Consumer<HomeVisitController>(
      builder: (context, controller, child) {
        final authUser = Provider.of<AuthProvider>(context, listen: false).user;
        final isNurse = authUser != null &&
            (authUser.role == 'Nurse' || authUser.role == 'Home Care Nurse');

        List<HomeVisitModel> visits = controller.visits;
        if (isNurse) {
          visits = visits.where((v) {
            final isNurseIdMatch =
                v.nurseId != null && v.nurseId == authUser.id;
            final isNurseNameMatch =
                v.nurseName != null &&
                v.nurseName!.toLowerCase().contains(
                  authUser.fullname.toLowerCase(),
                );
            final isStartNurseNameMatch =
                v.startNurseName != null &&
                v.startNurseName!.toLowerCase().contains(
                  authUser.fullname.toLowerCase(),
                );
            return isNurseIdMatch || isNurseNameMatch || isStartNurseNameMatch;
          }).toList();
        }

        final List<HomeVisitModel> allVisits = List.from(visits);

        // 1. Search Query Filter
        if (_searchQuery.trim().isNotEmpty) {
          final query = _searchQuery.toLowerCase().trim();
          visits = visits.where((v) {
            final pName = (v.patientName ?? '').toLowerCase();
            final pDisplayId = (v.patientDisplayId ?? '').toLowerCase();
            final pId = v.patientId.toString().toLowerCase();
            final pIdFormatted = 'id: ${v.patientId}'.toLowerCase();
            final vNum = v.visitNumber.toLowerCase();
            final nName = (v.nurseName ?? '').toLowerCase();
            final addr = (v.visitAddress ?? '').toLowerCase();

            final matchesPatient =
                pName.contains(query) ||
                pDisplayId.contains(query) ||
                pId.contains(query) ||
                pIdFormatted.contains(query);
            final matchesVisit = vNum.contains(query) || addr.contains(query);

            if (isNurse) {
              return matchesPatient || matchesVisit;
            } else {
              final matchesNurse = nName.contains(query);
              return matchesPatient || matchesVisit || matchesNurse;
            }
          }).toList();
        }

        // 2. Status Filter
        if (_selectedStatusFilter != 'All') {
          if (_selectedStatusFilter == 'Completed') {
            visits = visits
                .where(
                  (v) =>
                      v.status.toLowerCase() == 'completed' ||
                      v.status.toLowerCase() == 'verified',
                )
                .toList();
          } else {
            visits = visits
                .where(
                  (v) =>
                      v.status.toLowerCase() ==
                      _selectedStatusFilter.toLowerCase(),
                )
                .toList();
          }
        }

        // 3. Date Filter
        final now = DateTime.now();
        final todayStr = DateFormat('yyyy-MM-dd').format(now);
        final tomorrowStr = DateFormat(
          'yyyy-MM-dd',
        ).format(now.add(const Duration(days: 1)));

        if (_dateFilterType == 'Today') {
          visits = visits
              .where((v) => _normalizeDate(v.scheduledDate) == todayStr)
              .toList();
        } else if (_dateFilterType == 'Tomorrow') {
          visits = visits
              .where((v) => _normalizeDate(v.scheduledDate) == tomorrowStr)
              .toList();
        } else if (_dateFilterType == 'Custom' && _selectedCustomDate != null) {
          final customStr = DateFormat(
            'yyyy-MM-dd',
          ).format(_selectedCustomDate!);
          visits = visits
              .where((v) => _normalizeDate(v.scheduledDate) == customStr)
              .toList();
        }

        // 4. Pagination
        final int totalVisits = visits.length;
        final int totalPages = totalVisits == 0
            ? 1
            : (totalVisits / _itemsPerPage).ceil();
        final int validCurrentPage = _currentPage > totalPages
            ? totalPages
            : (_currentPage < 1 ? 1 : _currentPage);
        final int startIndex = totalVisits == 0
            ? 0
            : (validCurrentPage - 1) * _itemsPerPage;
        final int endIndex = (startIndex + _itemsPerPage) > totalVisits
            ? totalVisits
            : (startIndex + _itemsPerPage);

        final List<HomeVisitModel> paginatedVisits = totalVisits == 0
            ? []
            : visits.sublist(startIndex, endIndex);

        return Container(
          color: AppTheme.backgroundColor,
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12.0 : 24.0,
            vertical: isMobile ? 12.0 : 20.0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Page Header — responsive (only if widget.showHeader is true)
              if (widget.showHeader) ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 600;
                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.home_work_outlined,
                                color: AppTheme.primaryColor,
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(context.tr('home_visit_care_title', fallback: 'Home Visit Care & Services'), style: AppTheme.pageTitleStyle(context, isMobile: true)), const SizedBox(height: 4), Text(context.tr('home_visit_care_sub', fallback: 'Manage patient home care & billing'), style: AppTheme.pageSubtitleStyle(context, isMobile: true)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.refresh,
                                  color: AppTheme.primaryColor,
                                ),
                                tooltip: 'Refresh visits',
                                onPressed: () {
                                  Provider.of<HomeVisitController>(
                                    context,
                                    listen: false,
                                  ).fetchVisits();
                                  _fetchPatients();
                                },
                              ),
                              if (widget.showScheduleButton) ...[
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 36,
                                  child: OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.assessment_outlined,
                                      size: 16,
                                      color: AppTheme.primaryColor,
                                    ),
                                    label: const Text(
                                      'Reports',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: AppTheme.primaryColor,
                                      ),
                                    ),
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const HomeVisitReportScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 36,
                                  child: ElevatedButton.icon(
                                    style: AppTheme.dangerButton,
                                    icon: const Icon(
                                      Icons.add,
                                      color: Colors.white,
                                      size: 15,
                                    ),
                                    label: Text(
                                      context.tr('schedule_home_visit', fallback: 'Schedule Home Visit'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                    onPressed: () =>
                                        _showScheduleVisitDialog(context),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      );
                    }
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            children: [
                              const Icon(
                                Icons.home_work_outlined,
                                color: AppTheme.primaryColor,
                                size: 28,
                              ),
                              const SizedBox(width: 14),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(context.tr('home_visit_care_title', fallback: 'Home Visit Care & Services'), style: AppTheme.pageTitleStyle(context, isMobile: false), overflow: TextOverflow.ellipsis), const SizedBox(height: 4), Text(context.tr('home_visit_care_sub', fallback: 'Manage patient home care, vitals, dressing & attender billing'), style: AppTheme.pageSubtitleStyle(context, isMobile: false), overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.refresh,
                                color: AppTheme.primaryColor,
                              ),
                              tooltip: 'Refresh visits',
                              onPressed: () {
                                Provider.of<HomeVisitController>(
                                  context,
                                  listen: false,
                                ).fetchVisits();
                                _fetchPatients();
                              },
                            ),
                            if (widget.showScheduleButton) ...[
                              const SizedBox(width: 8),
                              SizedBox(
                                height: 36,
                                child: OutlinedButton.icon(
                                  icon: const Icon(
                                    Icons.assessment_outlined,
                                    size: 16,
                                    color: AppTheme.primaryColor,
                                  ),
                                  label: const Text(
                                    'Reports',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const HomeVisitReportScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                height: 36,
                                child: ElevatedButton.icon(
                                  style: AppTheme.dangerButton,
                                  icon: const Icon(
                                    Icons.add,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                  label: Text(
                                    context.tr('schedule_home_visit', fallback: 'Schedule Home Visit'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                  onPressed: () =>
                                      _showScheduleVisitDialog(context),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],

              // Summary Stat Cards
              _buildSummaryCards(allVisits),
              const SizedBox(height: 14),

              // Search & Compact Date/Status Filter Bar
              _buildSearchAndDateFilterBar(),
              const SizedBox(height: 12),

              // Content Body
              Expanded(
                child: controller.isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.primaryColor,
                        ),
                      )
                    : controller.errorMessage != null
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 40,
                                color: AppTheme.dangerColor,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                controller.errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.dangerColor,
                                ),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton.icon(
                                style: AppTheme.primaryButton,
                                onPressed: () {
                                  Provider.of<HomeVisitController>(
                                    context,
                                    listen: false,
                                  ).fetchVisits();
                                  _fetchPatients();
                                },
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Retry Loading Visits'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : paginatedVisits.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 20,
                          ),
                          child: Builder(
                            builder: (ctx) {
                              final isTa =
                                  Localizations.localeOf(ctx).languageCode ==
                                      'ta';
                              final hasSearch = _searchQuery.trim().isNotEmpty;
                              final hasStatus =
                                  _selectedStatusFilter != 'All';
                              final isTodayFilter =
                                  _dateFilterType == 'Today';
                              final isTomorrowFilter =
                                  _dateFilterType == 'Tomorrow';
                              final isCustomDateFilter =
                                  _dateFilterType == 'Custom' &&
                                      _selectedCustomDate != null;
                              final hasAnyFilter = hasSearch ||
                                  hasStatus ||
                                  _dateFilterType != 'All Dates';

                              final String title;
                              final String subtitle;
                              final IconData emptyIcon;
                              if (hasSearch) {
                                emptyIcon = Icons.search_off_rounded;
                                title = isTa
                                    ? 'பொருத்தமான வருகைகள் இல்லை'
                                    : 'No Matching Home Visits';
                                subtitle = isTa
                                    ? '"${_searchQuery.trim()}" என்ற தேடலுக்கு எந்த வருகையும் இல்லை.'
                                    : 'No visits match "${_searchQuery.trim()}". Try a different name or clear the search.';
                              } else if (hasStatus) {
                                emptyIcon = Icons.event_busy_rounded;
                                final statusTa =
                                    _selectedStatusFilter == 'Scheduled'
                                        ? 'திட்டமிடப்பட்ட'
                                        : _selectedStatusFilter == 'In-Progress'
                                            ? 'நடைபெறும்'
                                            : _selectedStatusFilter ==
                                                    'Completed'
                                                ? 'நிறைவடைந்த'
                                                : 'ரத்து செய்யப்பட்ட';
                                title = isTa
                                    ? '$statusTa வீட்டு வருகைகள் இல்லை'
                                    : 'No $_selectedStatusFilter Home Visits';
                                subtitle = isTa
                                    ? 'தேர்ந்தெடுக்கப்பட்ட வடிப்பானில் வீட்டு வருகைகள் எதுவும் இல்லை.'
                                    : 'There are no ${_selectedStatusFilter.toLowerCase()} home visits for the selected date.';
                              } else if (isTodayFilter) {
                                emptyIcon = Icons.event_available_rounded;
                                title = isTa
                                    ? 'இன்று திட்டமிடப்பட்ட வீட்டு வருகைகள் இல்லை'
                                    : 'No Scheduled Home Visits Today';
                                subtitle = isNurse
                                    ? (isTa
                                          ? 'இன்று உங்களுக்கு எந்த வீட்டு வருகையும் ஒதுக்கப்படவில்லை. அனைத்து தேதிகளையும் பார்க்கவும் அல்லது புதுப்பி என்பதைத் தட்டவும்.'
                                          : 'You have no home visits scheduled for today. Check "All Dates" or tap Refresh to update.')
                                    : (isTa
                                          ? 'இன்று எந்த வீட்டு வருகையும் திட்டமிடப்படவில்லை. "அனைத்து தேதிகளும்" என்பதைப் பார்க்கவும்.'
                                          : 'No home visits are scheduled for today. Switch to "All Dates" to view other visits.');
                              } else if (isTomorrowFilter) {
                                emptyIcon = Icons.event_busy_rounded;
                                title = isTa
                                    ? 'நாளை திட்டமிடப்பட்ட வீட்டு வருகைகள் இல்லை'
                                    : 'No Scheduled Home Visits Tomorrow';
                                subtitle = isTa
                                    ? 'நாளைக்கு எந்த வீட்டு வருகையும் ஒதுக்கப்படவில்லை.'
                                    : 'No home visits are scheduled for tomorrow.';
                              } else if (isCustomDateFilter) {
                                emptyIcon = Icons.calendar_today_outlined;
                                final dStr = DateFormat('dd MMM yyyy')
                                    .format(_selectedCustomDate!);
                                title = isTa
                                    ? '$dStr அன்று வீட்டு வருகைகள் இல்லை'
                                    : 'No Home Visits on $dStr';
                                subtitle = isTa
                                    ? 'வேறு தேதியைத் தேர்ந்தெடுக்கவும் அல்லது அனைத்து தேதிகளையும் பார்க்கவும்.'
                                    : 'Select another date or switch to "All Dates".';
                              } else {
                                emptyIcon = Icons.home_work_outlined;
                                title = isTa
                                    ? 'திட்டமிடப்பட்ட வீட்டு வருகைகள் எதுவும் இல்லை'
                                    : 'No Scheduled Home Visits Available';
                                subtitle = isNurse
                                    ? (isTa
                                          ? 'தற்போது உங்களுக்கு எந்த வீட்டு வருகையும் ஒதுக்கப்படவில்லை. பின்னர் பார்க்கவும் அல்லது நிர்வாகியைத் தொடர்பு கொள்ளவும்.'
                                          : 'You currently have no home visits assigned. Tap Refresh to check again or contact the administrator.')
                                    : (isTa
                                          ? 'இன்னும் வீட்டு வருகைகள் எதுவும் திட்டமிடப்படவில்லை. "வருகையைத் திட்டமிடு" என்பதைப் பயன்படுத்தி ஒதுக்கவும்.'
                                          : 'No home visits have been scheduled yet. Use "Schedule Visit" to assign a Home Care Nurse and patient.');
                              }

                              return Container(
                                width: double.infinity,
                                constraints:
                                    const BoxConstraints(maxWidth: 460),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 32,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                  boxShadow: AppTheme.cardShadow,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE0F2FE),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        emptyIcon,
                                        size: 38,
                                        color: const Color(0xFF0284C7),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      title,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      subtitle,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 8,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        if (hasAnyFilter)
                                          OutlinedButton.icon(
                                            onPressed: () {
                                              setState(() {
                                                _selectedStatusFilter = 'All';
                                                _dateFilterType = 'All Dates';
                                                _selectedCustomDate = null;
                                                _searchQuery = '';
                                                _searchController.clear();
                                                _currentPage = 1;
                                              });
                                            },
                                            icon: const Icon(
                                              Icons.filter_alt_off_outlined,
                                              size: 16,
                                            ),
                                            label: Text(
                                              isTa
                                                  ? 'அனைத்து வருகைகள்'
                                                  : 'Show All Dates',
                                            ),
                                          ),
                                        ElevatedButton.icon(
                                          style: AppTheme.primaryButton,
                                          onPressed: () {
                                            Provider.of<HomeVisitController>(
                                              context,
                                              listen: false,
                                            ).fetchVisits();
                                            _fetchPatients();
                                          },
                                          icon: const Icon(
                                            Icons.refresh_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            isTa ? 'புதுப்பி' : 'Refresh',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: paginatedVisits.length,
                        itemBuilder: (context, idx) {
                          final visit = paginatedVisits[idx];
                          return _buildVisitCard(context, visit);
                        },
                      ),
              ),

              // Pagination Controls
              _buildPaginationBar(
                totalVisits,
                totalPages,
                startIndex,
                endIndex,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVisitCard(BuildContext context, HomeVisitModel visit) {
    final String lowStatus = visit.status.trim().toLowerCase();
    final bool isCompleted =
        lowStatus == 'completed' ||
        lowStatus == 'verified' ||
        lowStatus == 'done';

    final String effectiveStatus = isCompleted ? 'Completed' : visit.status;
    final String displayDate = visit.formattedScheduledDate;

    Color badgeBg = AppTheme.primaryLight;
    Color badgeText = AppTheme.primaryColor;

    if (effectiveStatus == 'In-Progress') {
      badgeBg = const Color(0xFFFEF3C7);
      badgeText = const Color(0xFF92400E);
    } else if (effectiveStatus == 'Verified' ||
        effectiveStatus == 'Completed') {
      badgeBg = const Color(0xFFDCFCE7);
      badgeText = const Color(0xFF166534);
    } else if (effectiveStatus == 'Cancelled') {
      badgeBg = const Color(0xFFFEE2E2);
      badgeText = const Color(0xFF991B1B);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 980;

          // Reusable execute button builder
          Widget buildExecuteBtn({bool expanded = false}) => Builder(
            builder: (context) {
              final bool canExecute = _isExecuteButtonEnabled(visit);
              final bool isInProgress =
                  visit.status.toLowerCase() == 'in-progress' ||
                  effectiveStatus.toLowerCase() == 'in-progress';
              final String btnText = isInProgress
                  ? context.tr('resume_visit', fallback: 'Resume Visit')
                  : context.tr('execute_visit', fallback: 'Execute Visit');
              final IconData btnIcon = isInProgress
                  ? Icons.play_arrow_outlined
                  : (canExecute
                        ? Icons.medical_services_outlined
                        : Icons.lock_clock_outlined);

              final btn = ElevatedButton.icon(
                style:
                    (canExecute
                            ? AppTheme.secondaryButton
                            : ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFCBD5E1),
                                foregroundColor: const Color(0xFF64748B),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ))
                        .copyWith(
                          padding: WidgetStateProperty.all(
                            const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 0,
                            ),
                          ),
                          shape: WidgetStateProperty.all(
                            RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                icon: Icon(btnIcon, size: 16),
                label: Text(
                  btnText,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: canExecute ? Colors.white : const Color(0xFF64748B),
                  ),
                ),
                onPressed: canExecute
                    ? () => _onExecuteVisitPressed(context, visit)
                    : () {
                        final String msg =
                            (visit.status == 'Verified' ||
                                visit.status == 'Completed')
                            ? 'This visit has already been ${visit.status.toLowerCase()}.'
                            : _isPastScheduledDate(visit)
                            ? 'Cannot execute a visit scheduled for a past date (${visit.formattedScheduledDate}).'
                            : 'This visit is scheduled for ${visit.formattedScheduledDate}.';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(msg),
                            backgroundColor: AppTheme.primaryColor,
                          ),
                        );
                      },
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 36,
                    child: expanded
                        ? SizedBox(width: double.infinity, child: btn)
                        : btn,
                  ),
                ],
              );
            },
          );

          // Wide-mode buttons (compact, natural size with perfect top-aligned baseline)
          final wideButtons = Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (visit.status != 'Cancelled') ...[
                Padding(
                  padding: const EdgeInsets.only(top: 2.0),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: const Icon(
                      Icons.do_not_disturb_on_outlined,
                      color: AppTheme.dangerColor,
                      size: 22,
                    ),
                    tooltip: context.tr('stop_discontinue_care', fallback: 'Stop / Discontinue Care'),
                    onPressed: () => _showDiscontinueDialog(context, visit),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              SizedBox(
                height: 36,
                child: ElevatedButton.icon(
                  style: AppTheme.primaryButton.copyWith(
                    padding: WidgetStateProperty.all(
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                    ),
                    shape: WidgetStateProperty.all(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: Text(
                    context.tr('view_summary', fallback: 'View Summary'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  onPressed: () {
                    if (widget.onViewSummary != null) {
                      widget.onViewSummary!(visit.id);
                    } else {
                      final user = Provider.of<AuthProvider>(
                        context,
                        listen: false,
                      ).user;
                      if (user?.role == 'Admin' ||
                          user?.role == 'Super Admin' ||
                          user?.role == 'Supervisor') {
                        context.go('/admin/home-visits/summary/${visit.id}');
                      } else {
                        context.go('/nurse/home-visits/summary/${visit.id}');
                      }
                    }
                  },
                ),
              ),
              if (visit.invoice != null || isCompleted) ...[
                const SizedBox(width: 8),
                SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    style: AppTheme.outlinedButton.copyWith(
                      padding: WidgetStateProperty.all(
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                      ),
                      shape: WidgetStateProperty.all(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.receipt_long, size: 16),
                    label: Text(
                      context.tr('view_invoice', fallback: 'View Invoice'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    onPressed: () => visit.invoice != null
                        ? _openInvoiceDialog(visit)
                        : _generateAndOpenInvoiceDialog(visit),
                  ),
                ),
              ],
              if (!isCompleted &&
                  visit.status != 'Cancelled' &&
                  widget.showExecuteButton) ...[
                const SizedBox(width: 8),
                buildExecuteBtn(),
              ],
            ],
          );

          final String pIdStr =
              (visit.patientDisplayId != null &&
                  visit.patientDisplayId!.trim().isNotEmpty)
              ? visit.patientDisplayId!
              : 'ID: ${visit.patientId}';

          // Patient info widget (shared)
          Widget buildPatientInfo(double maxW) {
            final avatarColors = AppTheme.getAvatarColors(
              visit.nurseName ?? visit.patientName ?? '',
            );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: avatarColors['bg'],
                  child: Icon(
                    Icons.person,
                    color: avatarColors['text'],
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Builder(
                        builder: (context) {
                          final isTamil = Provider.of<LanguageProvider>(context).isTamil;
                          final patientNameStr = visit.patientName ?? (isTamil ? 'நோயாளி' : 'Patient');
                          final formattedPatientName = TamilTransliterationHelper.formatName(
                            patientNameStr,
                            isTamil: isTamil,
                            showBoth: true,
                          );
                          String displayEffectiveStatus = effectiveStatus;
                          if (effectiveStatus == 'Scheduled') {
                            displayEffectiveStatus = context.tr('scheduled_status', fallback: context.tr('scheduled', fallback: 'Scheduled'));
                          } else if (effectiveStatus == 'In-Progress') {
                            displayEffectiveStatus = context.tr('in_progress', fallback: 'In-Progress');
                          } else if (effectiveStatus == 'Completed') {
                            displayEffectiveStatus = context.tr('completed_status', fallback: 'Completed');
                          } else if (effectiveStatus == 'Cancelled') {
                            displayEffectiveStatus = context.tr('cancelled', fallback: 'Cancelled');
                          }

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  formattedPatientName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimaryColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  displayEffectiveStatus,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: badgeText,
                                  ),
                                ),
                              ),
                              if (visit.invoice != null) ...[
                                const SizedBox(width: 6),
                                Builder(
                                  builder: (context) {
                                    final inv = visit.invoice!;
                                    final netAmt = double.tryParse((inv['net_amount'] ?? inv['total_amount'] ?? 0).toString()) ?? 0.0;
                                    final pStatus = (inv['payment_status'] ?? 'Unpaid').toString();
                                    final isPaid = pStatus == 'Paid' || pStatus == 'Settled';
                                    final displayPStatus = context.hvInvoiceStatus(pStatus);
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                      decoration: BoxDecoration(
                                        color: isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: isPaid ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.receipt_long, size: 11, color: isPaid ? const Color(0xFF166534) : const Color(0xFF92400E)),
                                          const SizedBox(width: 3),
                                          Text(
                                            '₹${netAmt.toStringAsFixed(0)} • $displayPStatus',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: isPaid ? const Color(0xFF166534) : const Color(0xFF92400E),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: AppTheme.primaryColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${context.tr('date_label', fallback: 'Date:')} ',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF475569),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            displayDate,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: Color(0xFF0369A1),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _formatShiftTiming(context, visit.scheduledTime),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0369A1),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (visit.nurseName != null &&
                          visit.nurseName!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.person_pin_outlined,
                              size: 14,
                              color: AppTheme.nurseColor,
                            ),
                            const SizedBox(width: 4),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${context.tr('nurse_label_prefix', fallback: 'Nurse:')} ',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.nurseColor,
                                    ),
                                  ),
                                  TextSpan(
                                    text: visit.nurseName ?? '',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.nurseColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (visit.visitAddress != null &&
                          visit.visitAddress!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                visit.visitAddress!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black87,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }

          if (isNarrow) {
            final bool canExecute = _isExecuteButtonEnabled(visit);
            final bool showExec = !isCompleted &&
                visit.status != 'Cancelled' &&
                widget.showExecuteButton;
            final bool showStop = visit.status != 'Cancelled';
            final bool hasInvoiceBtn = visit.invoice != null || isCompleted;

            final Widget? stopBtn = showStop
                ? OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.dangerColor,
                      side: const BorderSide(color: AppTheme.dangerColor),
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.do_not_disturb_on_outlined, size: 15),
                    label: Text(
                      context.tr('stop_care_short', fallback: 'Stop Care'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => _showDiscontinueDialog(context, visit),
                  )
                : null;

            final summaryBtn = ElevatedButton.icon(
              style: AppTheme.primaryButton.copyWith(
                minimumSize: WidgetStateProperty.all(const Size(0, 40)),
                padding: WidgetStateProperty.all(
                  const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
              icon: const Icon(Icons.visibility_outlined, size: 15),
              label: Text(
                context.tr('view_summary', fallback: 'View Summary'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onPressed: () {
                if (widget.onViewSummary != null) {
                  widget.onViewSummary!(visit.id);
                } else {
                  final user = Provider.of<AuthProvider>(
                    context,
                    listen: false,
                  ).user;
                  if (user?.role == 'Admin' ||
                      user?.role == 'Super Admin' ||
                      user?.role == 'Supervisor') {
                    context.go('/admin/home-visits/summary/${visit.id}');
                  } else {
                    context.go('/nurse/home-visits/summary/${visit.id}');
                  }
                }
              },
            );

            final Widget? invoiceBtn = (visit.invoice != null || isCompleted)
                ? OutlinedButton.icon(
                    style: AppTheme.outlinedButton.copyWith(
                      minimumSize: WidgetStateProperty.all(const Size(0, 40)),
                      padding: WidgetStateProperty.all(
                        const EdgeInsets.symmetric(horizontal: 10),
                      ),
                    ),
                    icon: const Icon(Icons.receipt_long, size: 15),
                    label: Text(
                      context.tr('view_invoice', fallback: 'View Invoice'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => visit.invoice != null
                        ? _openInvoiceDialog(visit)
                        : _generateAndOpenInvoiceDialog(visit),
                  )
                : null;

            final Widget? execBtn = showExec
                ? Builder(
                    builder: (context) {
                      final isInProgress =
                          visit.status.toLowerCase() == 'in-progress' ||
                          effectiveStatus.toLowerCase() == 'in-progress';
                      final baseStyle = canExecute
                          ? AppTheme.secondaryButton
                          : ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFCBD5E1),
                              foregroundColor: const Color(0xFF64748B),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            );
                      final btnStyle = baseStyle.copyWith(
                        minimumSize: WidgetStateProperty.all(const Size(0, 40)),
                        padding: WidgetStateProperty.all(
                          const EdgeInsets.symmetric(horizontal: 12),
                        ),
                      );
                      return ElevatedButton.icon(
                        style: btnStyle,
                        icon: Icon(
                          isInProgress
                              ? Icons.play_arrow_outlined
                              : (canExecute
                                    ? Icons.medical_services_outlined
                                    : Icons.lock_clock_outlined),
                          size: 15,
                        ),
                        label: Text(
                          isInProgress
                              ? context.tr(
                                  'resume_visit',
                                  fallback: 'Resume Visit',
                                )
                              : context.tr(
                                  'execute_visit',
                                  fallback: 'Execute Visit',
                                ),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                            color: canExecute
                                ? Colors.white
                                : const Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: canExecute
                            ? () => _onExecuteVisitPressed(context, visit)
                            : () {
                                final String msg =
                                    (visit.status == 'Verified' ||
                                        visit.status == 'Completed')
                                    ? 'This visit has already been ${visit.status.toLowerCase()}.'
                                    : 'This visit is scheduled for ${visit.formattedScheduledDate}.';
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(msg),
                                    backgroundColor: AppTheme.primaryColor,
                                  ),
                                );
                              },
                      );
                    },
                  )
                : null;

            final useTwoRows =
                constraints.maxWidth < 600 && (hasInvoiceBtn || showExec);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildPatientInfo(constraints.maxWidth),
                const SizedBox(height: 12),
                if (useTwoRows) ...[
                  Row(
                    children: [
                      Expanded(child: summaryBtn),
                      if (invoiceBtn != null) ...[
                        const SizedBox(width: 8),
                        Expanded(child: invoiceBtn),
                      ],
                    ],
                  ),
                  if (execBtn != null || stopBtn != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (stopBtn != null) Expanded(child: stopBtn),
                        if (stopBtn != null && execBtn != null)
                          const SizedBox(width: 8),
                        if (execBtn != null) Expanded(child: execBtn),
                      ],
                    ),
                  ],
                ] else
                  Row(
                    children: [
                      if (stopBtn != null) ...[
                        Expanded(child: stopBtn),
                        const SizedBox(width: 6),
                      ],
                      Expanded(child: summaryBtn),
                      if (invoiceBtn != null) ...[
                        const SizedBox(width: 6),
                        Expanded(child: invoiceBtn),
                      ],
                      if (execBtn != null) ...[
                        const SizedBox(width: 6),
                        Expanded(child: execBtn),
                      ],
                    ],
                  ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: buildPatientInfo(constraints.maxWidth)),
              const SizedBox(width: 12),
              wideButtons,
            ],
          );
        },
      ),
    );
  }

  Future<T?> _showLocalizedDialog<T>({
    BuildContext? context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    final ctx = (context != null && context.mounted)
        ? context
        : (mounted ? this.context : null);
    if (ctx == null) return Future.value(null);
    final langLocale = Provider.of<LanguageProvider>(ctx, listen: false).locale;
    return showDialog<T>(
      context: ctx,
      barrierDismissible: barrierDismissible,
      builder: (dialogCtx) => Localizations.override(
        context: dialogCtx,
        locale: langLocale,
        child: Builder(builder: (bCtx) => builder(bCtx)),
      ),
    );
  }

  void _showDiscontinueDialog(BuildContext context, HomeVisitModel visit) {
    String? selectedReason;
    final notesCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    _showLocalizedDialog(
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isTamil = Localizations.localeOf(context).languageCode == 'ta';
          final patientDisplayName = TamilTransliterationHelper.formatName(
            visit.patientName ?? '',
            isTamil: isTamil,
          );
          final statusDisplay = visit.status.toLowerCase() == 'completed'
              ? context.tr('completed_status', fallback: 'Completed')
              : visit.status;

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 40,
              vertical: 24,
            ),
            title: Row(
              children: [
                const Icon(
                  Icons.do_not_disturb_on_outlined,
                  color: AppTheme.dangerColor,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr(
                      'stop_discontinue_care_session_title',
                      fallback: 'Stop / Discontinue Care Session',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${context.tr('care_session_label', fallback: 'Care Session')}: ${visit.visitNumber}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${context.tr('patient_label', fallback: 'Patient')}: $patientDisplayName (${visit.patientDisplayId ?? ""})',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${context.tr('scheduled_date_label', fallback: 'Scheduled Date')}: ${visit.scheduledDate} | ${context.tr('status', fallback: 'Status')}: $statusDisplay',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        context.tr(
                          'stop_care_session_confirm_msg',
                          fallback:
                              'Are you sure you want to stop/discontinue care session ({session}) for {patient}?',
                          params: {
                            'session': visit.visitNumber,
                            'patient': patientDisplayName.isNotEmpty
                                ? patientDisplayName
                                : "Patient",
                          },
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        context.tr(
                          'select_discontinuation_reason',
                          fallback: 'Select Discontinuation Reason:',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CustomDropdownSearch(
                        label: '',
                        hint: context.tr(
                          'search_select_reason',
                          fallback: 'Search & Select Reason',
                        ),
                        allowFreeText: false,
                        dropdownMap: {
                          'Patient Cured / Fully Recovered': context.tr(
                            'discontinue_reason_cured',
                            fallback: 'Patient Cured / Fully Recovered',
                          ),
                          'Patient / Attender Requested Discontinuation': context
                              .tr(
                                'discontinue_reason_requested',
                                fallback:
                                    'Patient / Attender Requested Discontinuation',
                              ),
                          'Admitted to Hospital / IPD Care': context.tr(
                            'discontinue_reason_admitted',
                            fallback: 'Admitted to Hospital / IPD Care',
                          ),
                          'Doctor Advice / Care Plan Ended': context.tr(
                            'discontinue_reason_plan_ended',
                            fallback: 'Doctor Advice / Care Plan Ended',
                          ),
                          'Other Reason': context.tr(
                            'discontinue_reason_other',
                            fallback: 'Other Reason',
                          ),
                        },
                        value: selectedReason,
                        onChanged: (val) {
                          setDialogState(() => selectedReason = val);
                        },
                        validator: (val) {
                          const validReasons = [
                            'Patient Cured / Fully Recovered',
                            'Patient / Attender Requested Discontinuation',
                            'Admitted to Hospital / IPD Care',
                            'Doctor Advice / Care Plan Ended',
                            'Other Reason',
                          ];
                          if (val == null ||
                              val.trim().isEmpty ||
                              !validReasons.contains(val.trim())) {
                            return context.tr(
                              'select_valid_reason',
                              fallback:
                                  'Please select a valid discontinuation reason',
                            );
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        context.tr(
                          'additional_notes_remarks_optional',
                          fallback: 'Additional Notes / Remarks (Optional):',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: notesCtrl,
                        maxLines: 2,
                        maxLength: 250,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;%+]'),
                          ),
                          LengthLimitingTextInputFormatter(250),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          hintText: context.tr(
                            'reason_notes_hint',
                            fallback:
                                'Enter reason notes (e.g. Cured and recovered)...',
                          ),
                        ).copyWith(counterText: ''),
                        validator: (val) {
                          if (val != null && val.trim().isNotEmpty) {
                            final clean = val.trim();
                            if (clean.length > 250) {
                              return 'Notes cannot exceed 250 characters';
                            }
                            if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                              return 'Notes must contain alphabetical characters if provided';
                            }
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text(
                  context.tr('cancel', fallback: 'Cancel'),
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton.icon(
                style: AppTheme.dangerButton,
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: Text(
                  context.tr(
                    'stop_care_session_btn',
                    fallback: 'Stop Care Session',
                  ),
                ),
                onPressed: () async {
                  if (formKey.currentState != null &&
                      !formKey.currentState!.validate()) {
                    return;
                  }
                  final homeVisitCtrl = Provider.of<HomeVisitController>(
                    context,
                    listen: false,
                  );
                  final success = await homeVisitCtrl.cancelVisit(
                    visit.id,
                    selectedReason ?? '',
                    notesCtrl.text.trim(),
                  );
                  if (dialogCtx.mounted) {
                    ModalHistoryHelper.skipNextHistoryBack();
                    Navigator.of(dialogCtx).pop();
                  }

                  if (success && context.mounted) {
                    AppNotification.showSuccess(
                      context,
                      context.tr(
                        'care_session_stopped_success',
                        fallback:
                            'Care session ({session}) for {patient} stopped/discontinued successfully.',
                        params: {
                          'session': visit.visitNumber,
                          'patient': patientDisplayName.isNotEmpty
                              ? patientDisplayName
                              : "Patient",
                        },
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _showScheduleVisitDialog(BuildContext context) {
    final availablePatients = _patientsList
        .where((p) => p.id != null)
        .toList();

    PatientModel? selectedPatient;
    final addressCtrl = TextEditingController(text: '');
    final now = DateTime.now();
    final formattedNow =
        "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";
    final dateCtrl = TextEditingController(text: formattedNow);
    final timeCtrl = TextEditingController(text: '07:00 AM');
    String selectedShiftKey = 'morning_7';

    final langProviderForDialog = Provider.of<LanguageProvider>(context, listen: false);
    showDialog(
      context: context,
      builder: (dialogCtx) => Localizations.override(
        context: dialogCtx,
        locale: langProviderForDialog.locale,
        child: Consumer<LanguageProvider>(
          builder: (context, langProvider, child) => StatefulBuilder(
            builder: (context, setDialogState) {
              final bool isTamil = langProvider.isTamil;
              final Map<String, String> shiftLabels = {
              'morning_7': isTamil
                  ? 'காலை ஷிப்ட் (07:00 AM - 07:00 PM)'
                  : 'Morning Shift (07:00 AM - 07:00 PM)',
              'morning_8': isTamil
                  ? 'காலை ஷிப்ட் (08:00 AM - 08:00 PM)'
                  : 'Morning Shift (08:00 AM - 08:00 PM)',
              'evening_7': isTamil
                  ? 'மாலை / இரவு ஷிப்ட் (07:00 PM - 07:00 AM)'
                  : 'Evening / Night Shift (07:00 PM - 07:00 AM)',
              'evening_8': isTamil
                  ? 'மாலை / இரவு ஷிப்ட் (08:00 PM - 08:00 AM)'
                  : 'Evening / Night Shift (08:00 PM - 08:00 AM)',
              'custom': () {
                final baseLabel = context.tr('shift_custom', fallback: 'Custom Time');
                if (selectedShiftKey == 'custom' && timeCtrl.text.trim().isNotEmpty) {
                  try {
                    final startDt = DateFormat('hh:mm a').parse(timeCtrl.text.trim());
                    final endDt = startDt.add(const Duration(hours: 12));
                    return '$baseLabel (${DateFormat('hh:mm a').format(startDt)} - ${DateFormat('hh:mm a').format(endDt)})';
                  } catch (_) {
                    return '$baseLabel (${timeCtrl.text.trim()})';
                  }
                }
                return baseLabel;
              }(),
            };

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  const Icon(Icons.home_work, color: AppTheme.primaryColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr('schedule_new_home_visit', fallback: 'Schedule New Home Visit'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      final auth = Provider.of<AuthProvider>(context, listen: false);
                      langProvider.toggleLanguage(userId: auth.user?.id);
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppTheme.primaryColor.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.translate,
                            size: 15,
                            color: AppTheme.primaryColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isTamil ? 'தமிழ்' : 'English',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20, color: Colors.grey),
                    onPressed: () => Navigator.of(dialogCtx).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    splashRadius: 18,
                  ),
                ],
              ),
              content: SizedBox(
                width: MediaQuery.of(context).size.width < 520
                    ? MediaQuery.of(context).size.width * 0.9
                    : 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('select_patient_name_id', fallback: 'Select Patient (Name & ID):'),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    if (_isLoadingPatients)
                      Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              context.tr('loading_patients_list', fallback: 'Loading patients list...'),
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    else if (availablePatients.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          context.tr('no_patients_available', fallback: 'No patients available to schedule.'),
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      )
                    else
                      CustomDropdownSearch(
                        label: '',
                        hint: context.tr('select_patient_name_id_hint', fallback: 'Select Patient (Name & ID)'),
                        dropdownMap: {
                          for (var p in availablePatients)
                            p.id.toString():
                                '${TamilTransliterationHelper.formatName(p.name, isTamil: isTamil, showBoth: true)} (${(p.patientId != null && p.patientId!.isNotEmpty) ? p.patientId! : "ID: ${p.id}"})',
                        },
                        value: selectedPatient?.id.toString(),
                        onChanged: (val) {
                          if (val != null) {
                            final pId = int.tryParse(val);
                            final found = availablePatients.firstWhere(
                              (p) => p.id == pId,
                              orElse: () => availablePatients.first,
                            );
                            setDialogState(() {
                              selectedPatient = found;
                              addressCtrl.text = found.fullAddress.isNotEmpty
                                  ? found.fullAddress
                                  : found.address;
                            });
                          } else {
                            setDialogState(() {
                              selectedPatient = null;
                              addressCtrl.text = '';
                            });
                          }
                        },
                      ),
                    const SizedBox(height: 6),
                    // Single small gray line for Visit Address directly below patient field
                    Padding(
                      padding: const EdgeInsets.only(left: 2.0),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: Colors.grey,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              selectedPatient != null
                                  ? '${context.tr('visit_address_label', fallback: 'Visit Address:')} ${addressCtrl.text.isNotEmpty ? addressCtrl.text : context.tr('no_address_recorded', fallback: "No address recorded")}'
                                  : '${context.tr('visit_address_label', fallback: 'Visit Address:')} ${context.tr('select_patient_to_view_address', fallback: 'Select a patient to view address')}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('scheduled_date', fallback: 'Scheduled Date:'),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: dateCtrl,
                      readOnly: true,
                      decoration: AppTheme.standardInputDecoration(
                        suffixIcon: const Icon(
                          Icons.calendar_today,
                          size: 18,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      onTap: () async {
                        final DateTime? picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            dateCtrl.text =
                                "${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}";
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('shift_scheduled_time', fallback: 'Shift & Scheduled Time:'),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    CustomDropdownSearch(
                      label: '',
                      hint: context.tr('select_shift_time_hint', fallback: 'Select Shift / Time'),
                      dropdownMap: shiftLabels,
                      value: selectedShiftKey,
                      onChanged: (val) async {
                        if (val == null) return;
                        setDialogState(() => selectedShiftKey = val);
                        if (val == 'custom') {
                          final TimeOfDay initial = () {
                            try {
                              if (timeCtrl.text.trim().isNotEmpty) {
                                final parsed = DateFormat('hh:mm a').parse(timeCtrl.text.trim());
                                return TimeOfDay(hour: parsed.hour, minute: parsed.minute);
                              }
                            } catch (_) {}
                            return TimeOfDay.now();
                          }();
                          final TimeOfDay? customPicked = await showTimePicker(
                            context: dialogCtx,
                            initialTime: initial,
                            helpText: context.tr('select_custom_scheduled_time', fallback: 'Select Custom Scheduled Time'),
                          );
                          if (customPicked != null) {
                            final dt = DateTime(2026, 1, 1, customPicked.hour, customPicked.minute);
                            setDialogState(() {
                              timeCtrl.text = DateFormat('hh:mm a').format(dt);
                            });
                          }
                        } else if (val == 'morning_7') {
                          setDialogState(() => timeCtrl.text = '07:00 AM');
                        } else if (val == 'morning_8') {
                          setDialogState(() => timeCtrl.text = '08:00 AM');
                        } else if (val == 'evening_7') {
                          setDialogState(() => timeCtrl.text = '07:00 PM');
                        } else if (val == 'evening_8') {
                          setDialogState(() => timeCtrl.text = '08:00 PM');
                        }
                      },
                      height: 48,
                      borderColor: const Color(0xFFE2E8F0),
                      focusedBorderColor: AppTheme.primaryColor,
                      fillColor: AppTheme.backgroundColor,
                      popupBgColor: Colors.white,
                    ),
                    if (selectedShiftKey == 'custom') ...[
                      const SizedBox(height: 12),
                      Text(
                        context.tr('custom_visit_time_label', fallback: 'Custom Visit Time:'),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: timeCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          hintText: context.tr('select_custom_scheduled_time', fallback: 'Select Custom Scheduled Time'),
                          suffixIcon: const Icon(Icons.access_time_rounded, size: 18, color: AppTheme.primaryColor),
                          filled: true,
                          fillColor: AppTheme.backgroundColor,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        onTap: () async {
                          TimeOfDay initial = TimeOfDay.now();
                          try {
                            if (timeCtrl.text.trim().isNotEmpty) {
                              final parsed = DateFormat('hh:mm a').parse(timeCtrl.text.trim());
                              initial = TimeOfDay(hour: parsed.hour, minute: parsed.minute);
                            }
                          } catch (_) {}
                          final TimeOfDay? customPicked = await showTimePicker(
                            context: dialogCtx,
                            initialTime: initial,
                            helpText: context.tr('select_custom_scheduled_time', fallback: 'Select Custom Scheduled Time'),
                          );
                          if (customPicked != null) {
                            final dt = DateTime(2026, 1, 1, customPicked.hour, customPicked.minute);
                            setDialogState(() {
                              timeCtrl.text = DateFormat('hh:mm a').format(dt);
                            });
                          }
                        },
                      ),
                      if (timeCtrl.text.trim().isNotEmpty)
                        Builder(
                          builder: (_) {
                            try {
                              final startDt = DateFormat('hh:mm a').parse(timeCtrl.text.trim());
                              final endDt = startDt.add(const Duration(hours: 12));
                              final startLabel = DateFormat('hh:mm a').format(startDt);
                              final endLabel = DateFormat('hh:mm a').format(endDt);
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryColor.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppTheme.primaryColor.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.schedule_rounded, size: 14, color: AppTheme.primaryColor),
                                      const SizedBox(width: 6),
                                      Text(
                                        '$startLabel - $endLabel (12 hrs)',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.primaryColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            } catch (_) {
                              return const SizedBox.shrink();
                            }
                          },
                        ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: Text(
                    context.tr('cancel', fallback: 'Cancel'),
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: AppTheme.dangerButton,
                  onPressed: () async {
                    final targetPatient =
                        selectedPatient ??
                        (_patientsList.isNotEmpty ? _patientsList.first : null);
                    if (targetPatient == null || targetPatient.id == null) {
                      AppNotification.showError(
                        dialogCtx,
                        context.tr(
                          'select_valid_patient_error',
                          fallback: 'Please select a valid patient to schedule a home visit.',
                        ),
                      );
                      return;
                    }

                    String apiDateStr = dateCtrl.text;
                    final dateParts = dateCtrl.text.split('-');
                    if (dateParts.length == 3 && dateParts[2].length == 4) {
                      apiDateStr =
                          "${dateParts[2]}-${dateParts[1]}-${dateParts[0]}";
                    }

                    final homeVisitCtrl = Provider.of<HomeVisitController>(
                      context,
                      listen: false,
                    );

                    final String targetTime = timeCtrl.text.trim();

                    // Prevent scheduling duplicate visit for same patient on same date and same shift/time
                    final bool existingSameShift = homeVisitCtrl.visits.any(
                      (v) =>
                          v.patientId == targetPatient.id &&
                          v.scheduledDate == apiDateStr &&
                          (v.scheduledTime ?? '09:00 AM').trim().toLowerCase() == targetTime.toLowerCase() &&
                          v.status != 'Cancelled',
                    );

                    if (existingSameShift) {
                      AppNotification.showWarning(
                        dialogCtx,
                        context.tr(
                          'visit_already_scheduled_warning',
                          params: {
                            'patient': TamilTransliterationHelper.formatName(
                              targetPatient.name,
                              isTamil: isTamil,
                              showBoth: true,
                            ),
                            'date': dateCtrl.text,
                            'time': targetTime,
                          },
                          fallback: 'A home visit is already scheduled for ${targetPatient.name} on ${dateCtrl.text} at $targetTime. You can schedule another shift (e.g. Night Shift) at a different time.',
                        ),
                      );
                      return;
                    }
                    final String? resolvedShiftName = () {
                      if (selectedShiftKey == 'morning_7') {
                        return 'Morning Shift (7AM-7PM)';
                      }
                      if (selectedShiftKey == 'morning_8') {
                        return 'Morning Shift (8AM-8PM)';
                      }
                      if (selectedShiftKey == 'evening_7') {
                        return 'Evening / Night Shift (7PM-7AM)';
                      }
                      if (selectedShiftKey == 'evening_8') {
                        return 'Evening / Night Shift (8PM-8AM)';
                      }
                      if (selectedShiftKey == 'custom' && targetTime.trim().isNotEmpty) {
                        try {
                          final startDt = DateFormat('hh:mm a').parse(targetTime.trim());
                          final endDt = startDt.add(const Duration(hours: 12));
                          return 'Custom Shift (${DateFormat('hh:mm a').format(startDt)} - ${DateFormat('hh:mm a').format(endDt)})';
                        } catch (_) {
                          return 'Custom Shift ($targetTime)';
                        }
                      }
                      return null;
                    }();
                    final newVisit = await homeVisitCtrl.createVisit({
                      'patient_id': targetPatient.id,
                      'scheduled_date': apiDateStr,
                      'scheduled_time': targetTime,
                      'shift_name': resolvedShiftName,
                      'visit_address': addressCtrl.text,
                      'carried_items': [],
                    });

                    if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();

                    if (newVisit != null) {
                      await homeVisitCtrl.fetchVisits();
                      if (context.mounted) {
                        AppNotification.showSuccess(
                          context,
                          context.tr(
                            'home_visit_scheduled_success',
                            params: {
                              'visitNum': newVisit.visitNumber,
                              'time': targetTime,
                            },
                            fallback: 'Home visit ${newVisit.visitNumber} ($targetTime) scheduled successfully!',
                          ),
                        );
                      }
                    } else if (context.mounted) {
                      AppNotification.showError(
                        context,
                        homeVisitCtrl.errorMessage ??
                            context.tr(
                              'failed_to_schedule_visit',
                              fallback: 'Failed to schedule home visit.',
                            ),
                      );
                    }
                  },
                  child: Text(
                    context.tr('schedule_visit_action', fallback: 'Schedule Visit'),
                  ),
                ),
              ],
            );
          },
          ),
        ),
      ),
    );
  }

  String _formatShiftTiming(BuildContext context, String? scheduledTime) {
    final isTamil = Localizations.localeOf(context).languageCode == 'ta';
    final raw = (scheduledTime ?? '').trim();
    if (raw.isEmpty) {
      return isTamil
          ? 'காலை ஷிப்ட் (07:00 AM - 07:00 PM)'
          : 'Morning Shift (07:00 AM - 07:00 PM)';
    }
    final m = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)?', caseSensitive: false)
        .firstMatch(raw);
    if (m == null) return raw;
    int hour = int.tryParse(m.group(1) ?? '7') ?? 7;
    final int minute = int.tryParse(m.group(2) ?? '0') ?? 0;
    final mer = (m.group(3) ?? '').toUpperCase();
    if (mer == 'PM' && hour < 12) hour += 12;
    if (mer == 'AM' && hour == 12) hour = 0;

    if (hour == 7 && minute == 0) {
      return isTamil
          ? 'காலை ஷிப்ட் (07:00 AM - 07:00 PM)'
          : 'Morning Shift (07:00 AM - 07:00 PM)';
    }
    if (hour == 8 && minute == 0) {
      return isTamil
          ? 'காலை ஷிப்ட் (08:00 AM - 08:00 PM)'
          : 'Morning Shift (08:00 AM - 08:00 PM)';
    }
    if (hour == 19 && minute == 0) {
      return isTamil
          ? 'மாலை / இரவு ஷிப்ட் (07:00 PM - 07:00 AM)'
          : 'Evening / Night Shift (07:00 PM - 07:00 AM)';
    }
    if (hour == 20 && minute == 0) {
      return isTamil
          ? 'மாலை / இரவு ஷிப்ட் (08:00 PM - 08:00 AM)'
          : 'Evening / Night Shift (08:00 PM - 08:00 AM)';
    }
    final startDt = DateTime(2026, 1, 1, hour, minute);
    final endDt = startDt.add(const Duration(hours: 12));
    final startLabel = DateFormat('hh:mm a').format(startDt);
    final endLabel = DateFormat('hh:mm a').format(endDt);
    return isTamil
        ? 'தனிப்பயன் ஷிப்ட் ($startLabel - $endLabel)'
        : 'Custom Shift ($startLabel - $endLabel)';
  }

  bool _isPastScheduledDate(HomeVisitModel visit) {
    final clean = visit.scheduledDate.split('T')[0].trim();
    final parsed = DateTime.tryParse(clean);
    if (parsed == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final visitDay = DateTime(parsed.year, parsed.month, parsed.day);
    return visitDay.isBefore(today);
  }

  bool _isExecuteButtonEnabled(HomeVisitModel visit) {
    final status = visit.status.toLowerCase();
    // Completed/Verified 12-hour shifts stay closed; the next shift has its own visit assigned to a different nurse.
    if (status == 'verified' || status == 'completed' || status == 'cancelled') {
      return false;
    }
    if (status == 'scheduled' && _isPastScheduledDate(visit)) {
      return false;
    }
    return true;
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimaryColor,
        ),
      ),
    );
  }

  Future<void> _onExecuteVisitPressed(
    BuildContext itemContext,
    HomeVisitModel visit,
  ) async {
    final controller = Provider.of<HomeVisitController>(context, listen: false);
    final authUser = Provider.of<AuthProvider>(context, listen: false).user;

    // Always sync latest visits silently so the card/dialog context stays mounted
    await controller.fetchVisits(silent: true);
    if (!mounted) return;

    HomeVisitModel latestVisit = visit;
    for (final v in controller.visits) {
      if (v.id == visit.id) {
        latestVisit = v;
        break;
      }
    }

    final latestStatus = latestVisit.status.trim().toLowerCase();
    if (latestStatus == 'cancelled' || latestStatus == 'stopped') {
      AppNotification.showError(
        context,
        'This home visit has been cancelled and cannot be executed.',
      );
      return;
    }

    // Check if nurse already has an active in-progress visit for the same date (excluding the current one)
    final String todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final String targetDateKey = latestVisit.scheduledDate.isNotEmpty
        ? latestVisit.scheduledDate.split('T')[0]
        : todayKey;
    HomeVisitModel? activeVisit;
    for (final v in controller.visits) {
      final s = v.status.trim().toLowerCase();
      final vDateKey = v.scheduledDate.split('T')[0];
      if (v.id != latestVisit.id &&
          (s == 'in-progress' || s == 'in progress') &&
          (vDateKey == targetDateKey || vDateKey == todayKey)) {
        final bool isNurseMatch =
            (authUser != null &&
                v.nurseId != null &&
                v.nurseId == authUser.id) ||
            (v.nurseName != null &&
                v.nurseName!.trim().isNotEmpty &&
                authUser != null &&
                authUser.fullname.trim().isNotEmpty &&
                v.nurseName!.trim().toLowerCase() ==
                    authUser.fullname.trim().toLowerCase()) ||
            (v.startNurseName != null &&
                v.startNurseName!.trim().isNotEmpty &&
                authUser != null &&
                authUser.fullname.trim().isNotEmpty &&
                v.startNurseName!.trim().toLowerCase() ==
                    authUser.fullname.trim().toLowerCase());

        final bool isVisitNurseMatch =
            (latestVisit.nurseId != null &&
                v.nurseId != null &&
                latestVisit.nurseId == v.nurseId) ||
            (latestVisit.nurseName != null &&
                latestVisit.nurseName!.trim().isNotEmpty &&
                v.nurseName != null &&
                v.nurseName!.trim().isNotEmpty &&
                latestVisit.nurseName!.trim().toLowerCase() ==
                    v.nurseName!.trim().toLowerCase());

        final bool isSameNurse =
            isNurseMatch ||
            (authUser?.role != 'Nurse' &&
                authUser?.role != 'Home Care Nurse' &&
                authUser?.role != 'Head Nurse' &&
                isVisitNurseMatch);

        if (isSameNurse) {
          activeVisit = v;
          break;
        }
      }
    }

    if (activeVisit != null &&
        latestStatus != 'in-progress' &&
        latestStatus != 'in progress') {
      _showActiveVisitRestrictionDialog(context, activeVisit);
      return;
    }

    if (latestVisit.hasStartedToday) {
      _navigateToExecuteScreen(context, latestVisit.id);
    } else {
      _showStartHomeVisitDialog(context, latestVisit);
    }
  }

  void _showActiveVisitRestrictionDialog(
    BuildContext context,
    HomeVisitModel activeVisit,
  ) {
    final rawPatientName = activeVisit.patientName ?? 'Patient';
    final isTamil = Localizations.localeOf(context).languageCode == 'ta';
    final formattedPatientName = TamilTransliterationHelper.formatName(
      rawPatientName,
      isTamil: isTamil,
    );
    final patientDisplayId =
        (activeVisit.patientDisplayId != null &&
            activeVisit.patientDisplayId!.trim().isNotEmpty)
        ? activeVisit.patientDisplayId!
        : 'ID: ${activeVisit.patientId}';
    final visitNumber = activeVisit.visitNumber ?? 'HV-${activeVisit.id}';

    _showLocalizedDialog(
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.dangerColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.block_flipped,
                color: AppTheme.dangerColor,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                dialogCtx.tr(
                  'active_visit_in_progress',
                  fallback: 'Active Visit In-Progress',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                  color: AppTheme.textPrimaryColor,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dialogCtx.tr(
                  'active_visit_desc',
                  fallback:
                      'You currently have an active home visit in progress. Nurses cannot execute multiple active visits simultaneously.',
                ),
                style: const TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFF64748B),
                  height: 1.4,
                ),
                softWrap: true,
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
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
                        const Icon(
                          Icons.person_outline,
                          size: 15,
                          color: AppTheme.primaryColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${dialogCtx.tr('patient_label', fallback: 'Patient:')} $formattedPatientName ($patientDisplayId)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.confirmation_number_outlined,
                          size: 15,
                          color: AppTheme.secondaryColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${dialogCtx.tr('visit_number', fallback: 'Visit Number')}: $visitNumber',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                    if (activeVisit.startTime != null &&
                        activeVisit.startTime!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 15,
                            color: AppTheme.primaryColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${dialogCtx.tr('started_at', fallback: 'Started At')}: ${activeVisit.startTime}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                dialogCtx.tr(
                  'active_visit_note',
                  fallback:
                      'Please complete or resume your ongoing visit before starting another session.',
                ),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            style: AppTheme.cancelButton,
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(dialogCtx.tr('dismiss', fallback: 'Dismiss')),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: AppTheme.primaryButton,
            onPressed: () async {
              final controller = Provider.of<HomeVisitController>(
                context,
                listen: false,
              );
              await controller.fetchVisits(silent: true);
              if (!mounted) return;
              HomeVisitModel? refreshed;
              for (final v in controller.visits) {
                if (v.id == activeVisit.id) {
                  refreshed = v;
                  break;
                }
              }
              final refreshedStatus =
                  (refreshed?.status ?? '').trim().toLowerCase();
              ModalHistoryHelper.skipNextHistoryBack();
              if (dialogCtx.mounted) {
                Navigator.of(dialogCtx).pop();
              }
              if (refreshed == null ||
                  refreshedStatus == 'cancelled' ||
                  refreshedStatus == 'stopped') {
                if (mounted) {
                  AppNotification.showError(
                    context,
                    'This home visit has been cancelled and can no longer be resumed.',
                  );
                }
                return;
              }
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _navigateToExecuteScreen(context, activeVisit.id);
                }
              });
            },
            child: Text(
              dialogCtx.tr('resume_active_visit', fallback: 'Resume Active Visit'),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToExecuteScreen(BuildContext context, int visitId) {
    if (widget.onExecuteVisit != null) {
      widget.onExecuteVisit!(visitId);
    } else {
      context.go('/nurse/home-visits/execute/$visitId');
    }
  }

  void _showStartHomeVisitDialog(BuildContext context, HomeVisitModel visit) {
    final formKey = GlobalKey<FormState>();
    final executionClickTime = DateTime.now();
    final defaultTime = DateFormat('hh:mm a').format(executionClickTime);
    final minAllowedTime = executionClickTime.subtract(
      const Duration(hours: 1),
    );
    final maxAllowedTime = executionClickTime.add(const Duration(hours: 1));

    final authUser = Provider.of<AuthProvider>(context, listen: false).user;
    final String rawNurseName =
        (visit.startNurseName != null && visit.startNurseName!.isNotEmpty)
        ? visit.startNurseName!
        : ((visit.nurseName != null && visit.nurseName!.isNotEmpty)
              ? visit.nurseName!
              : (authUser?.fullname ?? 'Nurse'));
    final String nurseStaffId =
        (authUser != null &&
            authUser.staffUniqueId != null &&
            authUser.staffUniqueId!.isNotEmpty)
        ? authUser.staffUniqueId!
        : '';
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);
    final isTamil = langProvider.isTamil;
    final String formattedNurseName = TamilTransliterationHelper.formatName(
      rawNurseName,
      isTamil: isTamil,
    );
    final String nurseDisplayWithId = nurseStaffId.isNotEmpty
        ? '$formattedNurseName ($nurseStaffId)'
        : formattedNurseName;

    final String rawPatientName = visit.patientName ?? 'Patient';
    final String patientDisplayId =
        (visit.patientDisplayId != null &&
            visit.patientDisplayId!.trim().isNotEmpty)
        ? visit.patientDisplayId!
        : 'ID: ${visit.patientId}';
    final String formattedPatientName = TamilTransliterationHelper.formatName(
      rawPatientName,
      isTamil: isTamil,
    );
    final String patientDisplayWithId = '$formattedPatientName ($patientDisplayId)';

    final nurseCtrl = TextEditingController(text: rawNurseName);
    final timeCtrl = TextEditingController(text: defaultTime);
    bool isSubmitting = false;

    final bool isInProgress = visit.status.toLowerCase() == 'in-progress';
    final bool isSubsequentDay = (visit.startTime != null && visit.startTime!.trim().isNotEmpty) ||
        (visit.sessionStartTimes != null && visit.sessionStartTimes!.isNotEmpty);

    final String dialogTitle = isSubsequentDay
        ? context.tr('start_today_visit_session', fallback: "Start Today's Visit Session")
        : (isInProgress
            ? context.tr('resume_home_visit_session', fallback: 'Resume Home Visit Session')
            : context.tr('start_home_visit_session', fallback: 'Start Home Visit Session'));

    _showLocalizedDialog(
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            ModalHistoryHelper.skipNextHistoryBack();
            if (dialogCtx.mounted) {
              Navigator.of(dialogCtx).pop();
            }
          },
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                const Icon(
                  Icons.play_circle_fill_outlined,
                  color: AppTheme.primaryColor,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dialogTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: SizedBox(
                  width: 420,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSubsequentDay
                            ? context.tr('record_today_visit_start_time_desc', fallback: 'Record visit start time for today before entering patient vitals & care activities.')
                            : (isInProgress
                                ? context.tr('confirm_visit_resume_time_desc', fallback: 'Confirm visit resume time before managing patient vitals & care.')
                                : context.tr('record_visit_start_time_desc', fallback: 'Record visit start time before accessing patient vitals.')),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Patient & Nurse Info Box (Read-Only Styled Card)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Patient Details (Small text)
                            Row(
                              children: [
                                const Icon(
                                  Icons.person_outline,
                                  size: 15,
                                  color: AppTheme.primaryColor,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${context.tr('session_patient_label', fallback: 'Patient')}: $patientDisplayWithId',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // Executing Nurse Details (Non-editable, distinct logo blue badge style)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryLight,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppTheme.primaryColor.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.badge_outlined,
                                    size: 15,
                                    color: AppTheme.nurseColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: '${context.tr('executing_nurse_label', fallback: 'Executing Nurse')}: ',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.primaryColor,
                                            ),
                                          ),
                                          TextSpan(
                                            text: nurseDisplayWithId,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.nurseColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Icon(
                                    Icons.lock_outline,
                                    size: 13,
                                    color: AppTheme.primaryColor.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // READ-ONLY FIELD: Visit Start Time (auto-fetched from system time)
                      _buildLabel(
                        isInProgress
                            ? context.tr('visit_resume_time', fallback: 'Visit Resume Time')
                            : context.tr('visit_start_time', fallback: 'Visit Start Time'),
                      ),
                      TextFormField(
                        controller: timeCtrl,
                        readOnly: true,
                        enableInteractiveSelection: false,
                        decoration: AppTheme.standardInputDecoration(
                          hintText: context.tr(
                            'auto_fetched_start_time_hint',
                            fallback: 'Auto-fetched system time',
                          ),
                          prefixIcon: Icons.access_time,
                          suffixIcon: Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: AppTheme.primaryColor.withValues(alpha: 0.7),
                          ),
                        ).copyWith(
                          fillColor: const Color(0xFFF1F5F9),
                          filled: true,
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return context.tr('start_time_required', fallback: 'Start time is required');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 13,
                            color: AppTheme.primaryColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              context.tr(
                                'auto_fetched_start_time_info',
                                fallback:
                                    'Automatically fetched from system time and locked for accurate attendance tracking.',
                              ),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              SizedBox(
                height: 44,
                child: OutlinedButton(
                  style: AppTheme.cancelButton,
                  onPressed: isSubmitting
                      ? null
                      : () {
                          ModalHistoryHelper.skipNextHistoryBack();
                          if (dialogCtx.mounted) {
                            Navigator.of(dialogCtx).pop();
                          }
                        },
                  child: Text(context.tr('cancel', fallback: 'Cancel')),
                ),
              ),
              SizedBox(
                height: 44,
                child: ElevatedButton.icon(
                  style: AppTheme.primaryButton,
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.arrow_forward, size: 16),
                  label: Text(
                    isSubmitting
                        ? context.tr('saving', fallback: 'Saving...')
                        : (isSubsequentDay
                              ? context.tr('submit_start_today_session', fallback: "Submit & Start Today's Session")
                              : (isInProgress
                                    ? context.tr('submit_resume_visit', fallback: 'Submit & Resume Visit')
                                    : context.tr('submit_start_visit', fallback: 'Submit & Start Visit'))),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (formKey.currentState?.validate() == true) {
                            setDialogState(() => isSubmitting = true);
                            try {
                              final baseUrl = ApiEndpoints.baseUrl;
                              final payload = {
                                'start_time': timeCtrl.text.trim(),
                                'nurse_name': nurseCtrl.text.trim(),
                                'session_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                              };
                              var res = await ApiService.put(
                                '$baseUrl/home-visits/${visit.id}/start',
                                payload,
                              );
                              var body = ApiService.decodeJsonResponse(res);
                              if (body['success'] != true) {
                                res = await ApiService.post(
                                  '$baseUrl/home-visits/${visit.id}/start',
                                  payload,
                                );
                                body = ApiService.decodeJsonResponse(res);
                              }
                              if (body['success'] != true) {
                                res = await ApiService.post(
                                  '$baseUrl/home-visits/${visit.id}/vitals',
                                  {
                                    'is_start_only': true,
                                    'start_time': timeCtrl.text.trim(),
                                    'nurse_name': nurseCtrl.text.trim(),
                                    'bypass_schedule': true,
                                  },
                                );
                                body = ApiService.decodeJsonResponse(res);
                              }
                              if (body['success'] == true) {
                                if (mounted) {
                                  Provider.of<HomeVisitController>(
                                    context,
                                    listen: false,
                                  ).fetchVisits();
                                  ModalHistoryHelper.skipNextHistoryBack();
                                  Navigator.of(dialogCtx).pop();
                                  _navigateToExecuteScreen(context, visit.id);
                                }
                              } else {
                                setDialogState(() => isSubmitting = false);
                                if (dialogCtx.mounted) {
                                  AppNotification.showError(
                                    dialogCtx,
                                    body['message'] ??
                                        'Failed to record start time',
                                  );
                                }
                              }
                            } catch (e) {
                              setDialogState(() => isSubmitting = false);
                              if (dialogCtx.mounted) {
                                AppNotification.showError(
                                  dialogCtx,
                                  'Error starting visit: $e',
                                );
                              }
                            }
                          }
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
