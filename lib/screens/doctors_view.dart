import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/custom_dropdown_search.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../utils/app_theme.dart';
import '../controllers/admin_controller.dart';
import '../controllers/appointment_controller.dart';
import '../models/user_model.dart';
import '../models/appointment_model.dart';
import '../providers/auth_provider.dart';
import '../utils/capitalize_formatter.dart';
import '../utils/app_localizations.dart';
import '../utils/discard_dialog_helper.dart';

enum DoctorViewMode { list, accordion }

class DoctorsView extends StatefulWidget {
  final Function(UserModel)? onBookAppointment;
  final List<UserModel>? initialDoctors;

  const DoctorsView({
    Key? key,
    this.onBookAppointment,
    this.initialDoctors,
  }) : super(key: key);

  @override
  State<DoctorsView> createState() => _DoctorsViewState();
}

class _DoctorsViewState extends State<DoctorsView> {
  final AdminController _adminController = AdminController();
  final AppointmentController _appointmentController = AppointmentController();
  Future<List<UserModel>>? _doctorsFuture;
  List<AppointmentModel> _appointments = [];
  String _searchQuery = '';
  String _selectedDepartment = 'All';
  DoctorViewMode _viewMode = DoctorViewMode.list;
  final Set<String> _expandedDoctorKeys = {};
  final TextEditingController _searchCtrl = TextEditingController();

  final ScrollController _deptScrollController = ScrollController();
  bool _showRightArrow = false;
  bool _showLeftArrow = false;

  @override
  void initState() {
    super.initState();
    _loadDoctors();
    _deptScrollController.addListener(_scrollListener);
    _searchCtrl.addListener(() => setState(() {}));
    // Delay check to see if content is scrollable initially
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollListener());
  }

  @override
  void dispose() {
    _deptScrollController.removeListener(_scrollListener);
    _deptScrollController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _scrollListener() {
    if (_deptScrollController.hasClients) {
      final bool canScrollLeft = _deptScrollController.offset > 10;
      final bool canScrollRight =
          _deptScrollController.offset <
          _deptScrollController.position.maxScrollExtent - 10;

      if (canScrollLeft != _showLeftArrow ||
          canScrollRight != _showRightArrow) {
        setState(() {
          _showLeftArrow = canScrollLeft;
          _showRightArrow = canScrollRight;
        });
      }
    }
  }

  void _loadDoctors() async {
    if (widget.initialDoctors != null) {
      if (mounted) {
        setState(() {
          _doctorsFuture = Future.value(widget.initialDoctors);
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _doctorsFuture = _adminController.fetchStaff(role: 'Doctor');
      });
    }
    try {
      final appts = await _appointmentController.fetchAppointments();
      if (mounted) {
        setState(() {
          _appointments = appts;
        });
      }
    } catch (e) {
      debugPrint('Error loading appointments in DoctorsView: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Section
        Container(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 24,
            isMobile ? 16 : 24,
            isMobile ? 16 : 24,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('doctor_directory', fallback: 'Doctors'),
                style: AppTheme.pageTitleStyle(context, isMobile: isMobile),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'doctor_directory_subtitle',
                  fallback: 'Manage doctor profiles and schedules',
                ),
                style: AppTheme.pageSubtitleStyle(context, isMobile: isMobile),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Search Bar with Compact View Mode Icon Toggle on the Right
        Padding(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.getCardColor(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.getBorderColor(context)),
                    boxShadow: AppTheme.isDark(context)
                        ? []
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    style: TextStyle(
                      color: AppTheme.getTextPrimaryColor(context),
                      fontSize: 14,
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                    decoration: InputDecoration(
                      hintText: context.tr(
                        'search_doctors_hint',
                        fallback: 'Search doctors by name or specialization...',
                      ),
                      hintStyle: TextStyle(
                        color: AppTheme.getTextSecondaryColor(context),
                        fontSize: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.search,
                        size: 20,
                        color: AppTheme.getTextSecondaryColor(context),
                      ),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                                child: const Icon(
                                  Icons.close,
                                  size: 18,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _buildViewModeToggle(context),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Body Content
        Expanded(
          child: FutureBuilder<List<UserModel>>(
            future: _doctorsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40.0),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              final doctors = (snapshot.data ?? [])
                  .where((d) => d.status.toLowerCase() == 'active')
                  .toList();

              // Calculate dynamic departments from registered doctors
              final Map<String, int> deptCounts = {};
              for (var doc in doctors) {
                final spec = doc.specialization ?? 'General Medicine';
                deptCounts[spec] = (deptCounts[spec] ?? 0) + 1;
              }

              final List<Map<String, dynamic>> dynamicDepartments = deptCounts
                  .entries
                  .map<Map<String, dynamic>>((e) {
                    IconData icon;
                    switch (e.key.toLowerCase()) {
                      case 'cardiology':
                        icon = Icons.favorite_outline;
                        break;
                      case 'endocrinology':
                        icon = Icons.monitor_heart_outlined;
                        break;
                      case 'orthopedics':
                        icon = Icons.airline_seat_legroom_extra_outlined;
                        break;
                      case 'pediatrics':
                        icon = Icons.child_care;
                        break;
                      case 'neurology':
                        icon = Icons.psychology_outlined;
                        break;
                      default:
                        icon = Icons.medical_services_outlined;
                        break;
                    }
                    return <String, dynamic>{
                      'name': e.key,
                      'icon': icon,
                      'count': e.value,
                    };
                  })
                  .toList();

              // Sort departments alphabetically
              dynamicDepartments.sort(
                (a, b) => (a['name'] as String).compareTo(b['name'] as String),
              );

              // Add "All" option to the beginning
              dynamicDepartments.insert(0, <String, dynamic>{
                'name': 'All',
                'icon': Icons.apps_outlined,
                'count': doctors.length,
              });

              final filteredDoctors = doctors.where((doc) {
                final matchesSearch =
                    doc.fullname.toLowerCase().contains(
                      _searchQuery.toLowerCase(),
                    ) ||
                    (doc.specialization ?? '').toLowerCase().contains(
                      _searchQuery.toLowerCase(),
                    );
                final matchesDept =
                    _selectedDepartment == 'All' ||
                    doc.specialization == _selectedDepartment;
                return matchesSearch && matchesDept;
              }).toList();

              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Departments Section
                    if (dynamicDepartments.isNotEmpty) ...[
                      Text(
                        context.tr('departments', fallback: 'Departments'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildDepartmentList(isMobile, dynamicDepartments),
                      const SizedBox(height: 32),
                    ],

                    // Doctors List / Accordion View
                    if (filteredDoctors.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(40.0),
                          child: Text(
                            context.tr(
                              'no_doctors_found',
                              fallback:
                                  'No doctors found matching your criteria.',
                            ),
                          ),
                        ),
                      )
                    else if (_viewMode == DoctorViewMode.list)
                      _buildDoctorListView(filteredDoctors, isMobile)
                    else
                      _buildDoctorAccordionView(filteredDoctors, isMobile),
                    const SizedBox(height: 40),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDepartmentList(
    bool isMobile,
    List<Map<String, dynamic>> dynamicDepartments,
  ) {
    return Stack(
      children: [
        SingleChildScrollView(
          controller: _deptScrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: dynamicDepartments.map((dept) {
              final isSelected = _selectedDepartment == dept['name'];
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedDepartment = isSelected ? 'All' : dept['name'];
                    });
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: isMobile ? 180 : 260,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.primaryColor.withOpacity(0.05)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppTheme.primaryColor
                            : AppTheme.borderColor.withOpacity(0.5),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            dept['icon'] as IconData,
                            color: AppTheme.primaryColor,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dept['name'] as String,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              Text(
                                '${dept['count']} doctor${dept['count'] == 1 ? '' : 's'}',
                                style: const TextStyle(
                                  color: AppTheme.textSecondaryColor,
                                  fontSize: 12,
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
            }).toList(),
          ),
        ),
        if (_showLeftArrow && dynamicDepartments.length > 4)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: _buildGradientArrow(isLeft: true),
          ),
        if (_showRightArrow && dynamicDepartments.length > 4)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: _buildGradientArrow(isLeft: false),
          ),
      ],
    );
  }

  Widget _buildGradientArrow({required bool isLeft}) {
    return Container(
      width: 60,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: isLeft ? Alignment.centerLeft : Alignment.centerRight,
          end: isLeft ? Alignment.centerRight : Alignment.centerLeft,
          colors: [
            Colors.white.withOpacity(0.9),
            Colors.white.withOpacity(0.0),
          ],
        ),
      ),
      child: Center(
        child: InkWell(
          onTap: () {
            final double offset = isLeft
                ? _deptScrollController.offset - 300
                : _deptScrollController.offset + 300;
            _deptScrollController.animateTo(
              offset.clamp(0, _deptScrollController.position.maxScrollExtent),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          },
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryColor.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              isLeft ? Icons.chevron_left : Icons.chevron_right,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }

  String _doctorKey(UserModel doctor) {
    return doctor.id.toString();
  }

  String _doctorInitials(String fullname) {
    final trimmed = fullname.trim();
    if (trimmed.isEmpty) return 'DR';
    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed.length >= 2
        ? trimmed.substring(0, 2).toUpperCase()
        : trimmed.toUpperCase();
  }

  _DoctorDisplayInfo _extractDoctorInfo(UserModel doctor) {
    final String experience =
        (doctor.experience != null && doctor.experience!.isNotEmpty)
        ? (doctor.experience!.toLowerCase().contains('year')
              ? doctor.experience!
              : '${doctor.experience} years')
        : '-';
    final String patients =
        (doctor.numberPatientsAttended != null &&
            doctor.numberPatientsAttended! > 0)
        ? doctor.numberPatientsAttended.toString()
        : '-';
    const String rating = '4.9';
    const List<String> weekDaysOrder = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
    final List<String> availabilityList =
        List<String>.from(doctor.availableDays ?? [])..sort(
          (a, b) =>
              weekDaysOrder.indexOf(a).compareTo(weekDaysOrder.indexOf(b)),
        );
    final String availability = availabilityList.isNotEmpty
        ? availabilityList.join(', ')
        : '-';
    final String nextAvailable = _getNextAvailable(doctor);
    final List<String> shifts = [];
    if (doctor.morningStartTime != null &&
        doctor.morningStartTime!.isNotEmpty &&
        doctor.morningEndTime != null &&
        doctor.morningEndTime!.isNotEmpty) {
      shifts.add(
        '☀️ Morning: ${doctor.morningStartTime} - ${doctor.morningEndTime}',
      );
    }
    if (doctor.eveningStartTime != null &&
        doctor.eveningStartTime!.isNotEmpty &&
        doctor.eveningEndTime != null &&
        doctor.eveningEndTime!.isNotEmpty) {
      shifts.add(
        '🌙 Evening: ${doctor.eveningStartTime} - ${doctor.eveningEndTime}',
      );
    }
    final String shiftTime = shifts.isNotEmpty
        ? shifts.join('\n')
        : (doctor.slotStartTime != null && doctor.slotEndTime != null)
        ? '${doctor.slotStartTime} - ${doctor.slotEndTime}'
        : '-';

    return _DoctorDisplayInfo(
      initials: _doctorInitials(doctor.fullname),
      specialization: doctor.specialization ?? '-',
      experience: experience,
      patients: patients,
      rating: rating,
      availability: availability,
      nextAvailable: nextAvailable,
      shiftTime: shiftTime,
    );
  }

  Widget _buildViewModeToggle(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getBorderColor(context)),
        boxShadow: AppTheme.isDark(context)
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildToggleOption(
            context: context,
            key: const Key('doctors_view_mode_list'),
            icon: Icons.view_list_rounded,
            tooltip: 'List View',
            isSelected: _viewMode == DoctorViewMode.list,
            onTap: () {
              if (_viewMode != DoctorViewMode.list) {
                setState(() => _viewMode = DoctorViewMode.list);
              }
            },
          ),
          const SizedBox(width: 4),
          _buildToggleOption(
            context: context,
            key: const Key('doctors_view_mode_accordion'),
            icon: Icons.view_agenda_outlined,
            tooltip: 'Accordion View',
            isSelected: _viewMode == DoctorViewMode.accordion,
            onTap: () {
              if (_viewMode != DoctorViewMode.accordion) {
                setState(() => _viewMode = DoctorViewMode.accordion);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToggleOption({
    required BuildContext context,
    required Key key,
    required IconData icon,
    required String tooltip,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 20,
            color: isSelected
                ? Colors.white
                : AppTheme.getTextSecondaryColor(context),
          ),
        ),
      ),
    );
  }

  Widget _buildDoctorListView(List<UserModel> doctors, bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        children: [
          if (!isMobile)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.backgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: Row(
                children: [
                  const Expanded(
                    flex: 3,
                    child: Text(
                      'Doctor',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      context.tr('specialization', fallback: 'Specialization'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      context.tr('experience', fallback: 'Experience'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      context.tr('availability', fallback: 'Availability'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 210),
                ],
              ),
            ),
          ...List.generate(doctors.length, (index) {
            final doc = doctors[index];
            final info = _extractDoctorInfo(doc);
            final bool isLast = index == doctors.length - 1;
            return Container(
              key: Key('doctor_list_row_${_doctorKey(doc)}'),
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 14 : 20,
                vertical: isMobile ? 12 : 14,
              ),
              decoration: BoxDecoration(
                border: isLast
                    ? null
                    : Border(
                        bottom: BorderSide(
                          color: AppTheme.getBorderColor(context)
                              .withValues(alpha: 0.5),
                        ),
                      ),
              ),
              child: isMobile
                  ? _buildCompactMobileRow(doc, info)
                  : _buildCompactDesktopRow(doc, info),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCompactDesktopRow(UserModel doctor, _DoctorDisplayInfo info) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                child: Text(
                  info.initials,
                  style: const TextStyle(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dr. ${doctor.fullname}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    if (doctor.staffUniqueId != null &&
                        doctor.staffUniqueId!.isNotEmpty)
                      Text(
                        doctor.staffUniqueId!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                info.specialization,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                info.experience,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.getTextPrimaryColor(context),
                ),
              ),
              Text(
                '${info.patients} pts • ★ ${info.rating}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                info.availability,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.redAccent,
                ),
              ),
              Text(
                '${context.tr('next_available', fallback: 'Next available')}: ${info.nextAvailable}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 198,
          child: _buildDoctorActionButtons(doctor, compact: true),
        ),
      ],
    );
  }

  Widget _buildCompactMobileRow(UserModel doctor, _DoctorDisplayInfo info) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
              child: Text(
                info.initials,
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dr. ${doctor.fullname}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppTheme.getTextPrimaryColor(context),
                    ),
                  ),
                  Text(
                    info.specialization,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            _buildRatingBadge(info.rating),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 4,
          children: [
            Text(
              'Exp: ${info.experience}',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondaryColor,
              ),
            ),
            Text(
              'Days: ${info.availability}',
              style: const TextStyle(
                fontSize: 11.5,
                color: Colors.redAccent,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              'Next: ${info.nextAvailable}',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildDoctorActionButtons(doctor, compact: true),
      ],
    );
  }

  Widget _buildDoctorAccordionView(List<UserModel> doctors, bool isMobile) {
    return Column(
      children: doctors.map((doctor) {
        final keyStr = _doctorKey(doctor);
        final isExpanded = _expandedDoctorKeys.contains(keyStr);
        final info = _extractDoctorInfo(doctor);

        return Container(
          key: Key('doctor_accordion_card_$keyStr'),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppTheme.getCardColor(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isExpanded
                  ? AppTheme.primaryColor.withValues(alpha: 0.5)
                  : AppTheme.getBorderColor(context).withValues(alpha: 0.6),
            ),
            boxShadow: AppTheme.isDark(context)
                ? []
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                key: Key('doctor_accordion_header_$keyStr'),
                onTap: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedDoctorKeys.remove(keyStr);
                    } else {
                      _expandedDoctorKeys.add(keyStr);
                    }
                  });
                },
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 14 : 20,
                    vertical: isMobile ? 12 : 16,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: isMobile ? 20 : 22,
                        backgroundColor: AppTheme.primaryColor.withValues(
                          alpha: 0.1,
                        ),
                        child: Text(
                          info.initials,
                          style: const TextStyle(
                            color: AppTheme.primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dr. ${doctor.fullname}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: isMobile ? 15 : 16,
                                color: AppTheme.getTextPrimaryColor(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  info.specialization,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                                if (doctor.staffUniqueId != null &&
                                    doctor.staffUniqueId!.isNotEmpty)
                                  Text(
                                    doctor.staffUniqueId!,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                if (!isMobile)
                                  Text(
                                    '• ${info.availability}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildRatingBadge(info.rating),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: isExpanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppTheme.getTextSecondaryColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (isExpanded) ...[
                Divider(
                  height: 1,
                  color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
                ),
                Padding(
                  padding: EdgeInsets.all(isMobile ? 14 : 20),
                  child: _buildDoctorExpandedDetails(doctor, info, isMobile),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRatingBadge(String rating) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star, color: Colors.green, size: 13),
          const SizedBox(width: 3),
          Text(
            rating,
            style: const TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoctorExpandedDetails(
    UserModel doctor,
    _DoctorDisplayInfo info,
    bool isMobile,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Stats row: Specialization, Experience, Patients
        if (isMobile) ...[
          _buildInfoBox(
            label: context.tr('specialization', fallback: 'Specialization'),
            value: info.specialization,
            bgColor: AppTheme.backgroundColor,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildInfoBox(
                  label: context.tr('experience', fallback: 'Experience'),
                  value: info.experience,
                  bgColor: AppTheme.backgroundColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildInfoBox(
                  label: context.tr('patients', fallback: 'Patients'),
                  value: info.patients,
                  bgColor: AppTheme.backgroundColor,
                ),
              ),
            ],
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: _buildInfoBox(
                  label: context.tr('specialization', fallback: 'Specialization'),
                  value: info.specialization,
                  bgColor: AppTheme.backgroundColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInfoBox(
                  label: context.tr('experience', fallback: 'Experience'),
                  value: info.experience,
                  bgColor: AppTheme.backgroundColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInfoBox(
                  label: context.tr('patients', fallback: 'Patients'),
                  value: info.patients,
                  bgColor: AppTheme.backgroundColor,
                ),
              ),
            ],
          ),
        const SizedBox(height: 10),
        // Schedule row: Availability & Shift Timing
        if (isMobile) ...[
          _buildInfoBox(
            label: context.tr('availability', fallback: 'Availability'),
            value: info.availability,
            bgColor: Colors.red.withValues(alpha: 0.05),
            labelColor: Colors.redAccent,
            valueColor: Colors.redAccent,
          ),
          const SizedBox(height: 10),
          _buildInfoBox(
            label: context.tr('shift_timing', fallback: 'Shift Timing'),
            value: info.shiftTime,
            bgColor: Colors.blue.withValues(alpha: 0.05),
            labelColor: Colors.blueAccent,
            valueColor: Colors.blueAccent,
          ),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildInfoBox(
                  label: context.tr('availability', fallback: 'Availability'),
                  value: info.availability,
                  bgColor: Colors.red.withValues(alpha: 0.05),
                  labelColor: Colors.redAccent,
                  valueColor: Colors.redAccent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInfoBox(
                  label: context.tr('shift_timing', fallback: 'Shift Timing'),
                  value: info.shiftTime,
                  bgColor: Colors.blue.withValues(alpha: 0.05),
                  labelColor: Colors.blueAccent,
                  valueColor: Colors.blueAccent,
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Icons.calendar_today,
                size: 14,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${context.tr('next_available', fallback: 'Next available')}: ${info.nextAvailable}',
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.w500,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildDoctorActionButtons(doctor, compact: false),
      ],
    );
  }

  Widget _buildInfoBox({
    required String label,
    required String value,
    required Color bgColor,
    Color labelColor = AppTheme.textSecondaryColor,
    Color valueColor = AppTheme.textPrimaryColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: labelColor),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoctorActionButtons(UserModel doctor, {required bool compact}) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: () {
              if (widget.onBookAppointment != null) {
                widget.onBookAppointment!(doctor);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(
                vertical: compact ? 10 : 14,
                horizontal: compact ? 10 : 16,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
            ),
            child: Text(
              compact
                  ? context.tr('book', fallback: 'Book')
                  : context.tr(
                      'book_appointment',
                      fallback: 'Book Appointment',
                    ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: () => _showEditDoctorDialog(doctor),
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.symmetric(
              vertical: compact ? 10 : 14,
              horizontal: compact ? 12 : 16,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            side: BorderSide(
              color: AppTheme.borderColor.withValues(alpha: 0.6),
            ),
          ),
          child: Text(
            context.tr('profile', fallback: 'Profile'),
            style: const TextStyle(
              color: AppTheme.textPrimaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
            ),
          ),
        ),
      ],
    );
  }

  void _showEditDoctorDialog(UserModel doctor) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final String userRole = authProvider.user?.role ?? '';
    final bool canEdit =
        userRole == 'Admin' ||
        userRole == 'Super Admin' ||
        userRole == 'Supervisor';

    final List<Map<String, dynamic>> specializations = await _adminController
        .fetchSpecializations();

    final fullnameController = TextEditingController(text: doctor.rawFullname);
    final emailController = TextEditingController(text: doctor.email);
    final mobileController = TextEditingController(text: doctor.mobile ?? '');
    final experienceController = TextEditingController(
      text: doctor.experience ?? '',
    );
    final patientsController = TextEditingController(
      text: doctor.numberPatientsAttended?.toString() ?? '0',
    );
    final bioController = TextEditingController(text: doctor.bio ?? '');
    final licenseController = TextEditingController(
      text: doctor.medicalLicense ?? '',
    );
    final qualificationController = TextEditingController(
      text: doctor.qualification ?? '',
    );
    final clinicNameController = TextEditingController(
      text: doctor.clinicName ?? '',
    );
    final clinicLocationController = TextEditingController(
      text: doctor.clinicLocation ?? '',
    );
    final feeController = TextEditingController(
      text: doctor.consultationFee ?? '',
    );
    final expertiseController = TextEditingController(
      text: doctor.areasOfExpertise ?? '',
    );
    final morningStartTimeController = TextEditingController(
      text: doctor.morningStartTime ?? '',
    );
    final morningEndTimeController = TextEditingController(
      text: doctor.morningEndTime ?? '',
    );
    final eveningStartTimeController = TextEditingController(
      text: doctor.eveningStartTime ?? '',
    );
    final eveningEndTimeController = TextEditingController(
      text: doctor.eveningEndTime ?? '',
    );
    final startTimeController = TextEditingController(
      text: doctor.slotStartTime ?? '',
    );
    final endTimeController = TextEditingController(
      text: doctor.slotEndTime ?? '',
    );

    int? selectedSpecId = doctor.specializationId;
    List<String> selectedDays = List<String>.from(doctor.availableDays ?? []);
    final List<String> weekDays = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];

    if (!mounted) return;

    bool areDaysEqual(List<String> a, List<String> b) {
      if (a.length != b.length) return false;
      final setA = a.toSet();
      final setB = b.toSet();
      return setA.containsAll(setB) && setB.containsAll(setA);
    }

    bool isDirty() {
      if (!canEdit) return false;
      final parsedFee = double.tryParse(doctor.consultationFee ?? '');
      final initialFee =
          parsedFee != null && parsedFee > 0
              ? parsedFee.toStringAsFixed(0)
              : '';
      return fullnameController.text.trim() != doctor.fullname.trim() ||
          emailController.text.trim() != doctor.email.trim() ||
          mobileController.text.trim() != (doctor.mobile ?? '').trim() ||
          licenseController.text.trim() !=
              (doctor.medicalLicense ?? '').trim() ||
          selectedSpecId != doctor.specializationId ||
          qualificationController.text.trim() !=
              (doctor.qualification ?? '').trim() ||
          experienceController.text.trim() !=
              (doctor.experience ?? '').trim() ||
          bioController.text.trim() != (doctor.bio ?? '').trim() ||
          clinicNameController.text.trim() !=
              (doctor.clinicName ?? '').trim() ||
          clinicLocationController.text.trim() !=
              (doctor.clinicLocation ?? '').trim() ||
          feeController.text.replaceAll(RegExp(r'[^0-9.]'), '').trim() !=
              initialFee ||
          morningStartTimeController.text.trim() !=
              (doctor.morningStartTime ?? '').trim() ||
          morningEndTimeController.text.trim() !=
              (doctor.morningEndTime ?? '').trim() ||
          eveningStartTimeController.text.trim() !=
              (doctor.eveningStartTime ?? '').trim() ||
          eveningEndTimeController.text.trim() !=
              (doctor.eveningEndTime ?? '').trim() ||
          !areDaysEqual(selectedDays, doctor.availableDays ?? []);
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isMobile = MediaQuery.of(context).size.width < 600;
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (bool didPop, dynamic result) async {
              if (didPop) return;
              DiscardDialogHelper.handleCancelOrDismiss(
                context,
                isDirty: isDirty(),
              );
            },
            child: Dialog(
              insetPadding: EdgeInsets.symmetric(
                horizontal: isMobile ? 16 : 40,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              elevation: 0,
              backgroundColor: Colors.transparent,
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  maxWidth: 700,
                  maxHeight: MediaQuery.of(context).size.height * 0.9,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header section
                    Container(
                      padding: EdgeInsets.all(isMobile ? 16 : 24),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.05),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  canEdit
                                      ? 'Edit Doctor Profile'
                                      : 'Doctor Professional Profile',
                                  style: TextStyle(
                                    fontSize: isMobile ? 17 : 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimaryColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                onPressed: () =>
                                    DiscardDialogHelper.handleCancelOrDismiss(
                                      context,
                                      isDirty: isDirty(),
                                    ),
                                icon: const Icon(Icons.close),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  padding: const EdgeInsets.all(8),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: isMobile ? 12 : 16),
                          Row(
                            children: [
                              CircleAvatar(
                                radius: isMobile ? 24 : 32,
                                backgroundColor: AppTheme.primaryColor
                                    .withOpacity(0.1),
                                child: Text(
                                  doctor.fullname.substring(0, 1).toUpperCase(),
                                  style: TextStyle(
                                    color: AppTheme.primaryColor,
                                    fontSize: isMobile ? 20 : 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              SizedBox(width: isMobile ? 14 : 20),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Dr. ${doctor.fullname}',
                                      style: TextStyle(
                                        fontSize: isMobile ? 18 : 22,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimaryColor,
                                      ),
                                    ),
                                    if (doctor.staffUniqueId != null &&
                                        doctor.staffUniqueId!.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        doctor.staffUniqueId!,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: AppTheme.textSecondaryColor,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 2),
                                    Text(
                                      doctor.specialization ??
                                          'General Medicine',
                                      style: TextStyle(
                                        fontSize: isMobile ? 14 : 16,
                                        color: AppTheme.textSecondaryColor,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Form content
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(isMobile ? 16 : 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Section: Basic Info
                            _buildProfileSection(
                              title: 'Basic Information',
                              icon: Icons.person_outline,
                              children: [
                                _buildDialogResponsivePair(
                                  isMobile,
                                  canEdit
                                      ? _buildModernField(
                                          'Full Name',
                                          fullnameController,
                                          maxLength: 60,
                                          textCapitalization:
                                              TextCapitalization.words,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[a-zA-Z\s.]'),
                                            ),
                                            const CapitalizeWordsInputFormatter(),
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Full Name',
                                          fullnameController.text,
                                        ),
                                  canEdit
                                      ? _buildModernField(
                                          'Email',
                                          emailController,
                                          maxLength: 50,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[a-zA-Z0-9@._\-]'),
                                            ),
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Email',
                                          emailController.text,
                                        ),
                                ),
                                SizedBox(height: isMobile ? 12 : 16),
                                _buildDialogResponsivePair(
                                  isMobile,
                                  canEdit
                                      ? _buildModernField(
                                          'Mobile Number',
                                          mobileController,
                                          isNumeric: true,
                                          maxLength: 10,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Mobile Number',
                                          mobileController.text,
                                        ),
                                  canEdit
                                      ? _buildModernField(
                                          'Medical License',
                                          licenseController,
                                          maxLength: 20,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[a-zA-Z0-9/\-]'),
                                            ),
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Medical License',
                                          licenseController.text,
                                        ),
                                ),
                                SizedBox(height: isMobile ? 12 : 16),
                                _buildDialogResponsivePair(
                                  isMobile,
                                  canEdit
                                      ? _buildModernDropdown(
                                          label: 'Specialization',
                                          value: selectedSpecId,
                                          items: specializations,
                                          onChanged: (val) => setDialogState(
                                            () => selectedSpecId = val,
                                          ),
                                        )
                                      : _buildDetailItem(
                                          'Specialization',
                                          selectedSpecId != null
                                              ? specializations.firstWhere(
                                                  (s) =>
                                                      s['id'] == selectedSpecId,
                                                )['name']
                                              : 'N/A',
                                        ),
                                  null,
                                ),
                              ],
                            ),

                            const SizedBox(height: 24),

                            // Section: Professional Details
                            _buildProfileSection(
                              title: 'Professional Details',
                              icon: Icons.work_outline,
                              children: [
                                _buildDialogResponsivePair(
                                  isMobile,
                                  canEdit
                                      ? _buildModernField(
                                          'Experience (years)',
                                          experienceController,
                                          isNumeric: true,
                                          maxLength: 2,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Experience',
                                          '${experienceController.text} years',
                                        ),
                                  canEdit
                                      ? _buildModernField(
                                          'Patients Attended',
                                          patientsController,
                                          isNumeric: true,
                                          maxLength: 6,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Patients Attended',
                                          patientsController.text,
                                        ),
                                ),
                                const SizedBox(height: 16),
                                canEdit
                                    ? _buildModernField(
                                        'Qualification',
                                        qualificationController,
                                        maxLength: 100,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[a-zA-Z .,()]'),
                                          ),
                                        ],
                                      )
                                    : _buildDetailItem(
                                        'Qualification',
                                        qualificationController.text,
                                      ),
                                const SizedBox(height: 16),
                                canEdit
                                    ? _buildModernField(
                                        'Areas of Expertise',
                                        expertiseController,
                                        hint: 'Comma separated',
                                        maxLength: 100,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[a-zA-Z ,]'),
                                          ),
                                        ],
                                      )
                                    : _buildDetailItem(
                                        'Areas of Expertise',
                                        expertiseController.text,
                                      ),
                                const SizedBox(height: 16),
                                canEdit
                                    ? _buildModernField(
                                        'Bio',
                                        bioController,
                                        maxLines: 3,
                                        maxLength: 500,
                                      )
                                    : _buildDetailItem(
                                        'Bio',
                                        bioController.text,
                                      ),
                              ],
                            ),

                            const SizedBox(height: 24),

                            // Section: Clinic & Availability
                            _buildProfileSection(
                              title: 'Clinic & Availability',
                              icon: Icons.access_time,
                              children: [
                                _buildDialogResponsivePair(
                                  isMobile,
                                  canEdit
                                      ? _buildModernField(
                                          'Clinic Name',
                                          clinicNameController,
                                          maxLength: 60,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[a-zA-Z .]'),
                                            ),
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Clinic Name',
                                          clinicNameController.text,
                                        ),
                                  canEdit
                                      ? _buildModernField(
                                          'Clinic Location',
                                          clinicLocationController,
                                          maxLength: 80,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[a-zA-Z0-9 ,.-]'),
                                            ),
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Clinic Location',
                                          clinicLocationController.text,
                                        ),
                                ),
                                SizedBox(height: isMobile ? 12 : 16),
                                _buildDialogResponsivePair(
                                  isMobile,
                                  canEdit
                                      ? _buildModernField(
                                          'Consultation Fee',
                                          feeController,
                                          isNumeric: true,
                                          maxLength: 8,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[0-9.]'),
                                            ),
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Consultation Fee',
                                          feeController.text,
                                        ),
                                  canEdit
                                      ? _buildModernField(
                                          'Morning Start Time',
                                          morningStartTimeController,
                                          hint: 'e.g. 09:00 AM',
                                          maxLength: 10,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[0-9: AaPpMm]'),
                                            ),
                                          ],
                                        )
                                      : _buildDetailItem(
                                          'Morning Shift',
                                          morningStartTimeController
                                                      .text
                                                      .isNotEmpty &&
                                                  morningEndTimeController
                                                      .text
                                                      .isNotEmpty
                                              ? '${morningStartTimeController.text} to ${morningEndTimeController.text}'
                                              : morningStartTimeController
                                                    .text
                                                    .isNotEmpty
                                              ? 'Starts at ${morningStartTimeController.text}'
                                              : 'Not Configured',
                                        ),
                                ),
                                if (canEdit) ...[
                                  SizedBox(height: isMobile ? 12 : 16),
                                  _buildDialogResponsivePair(
                                    isMobile,
                                    _buildModernField(
                                      'Morning End Time',
                                      morningEndTimeController,
                                      hint: 'e.g. 01:00 PM',
                                      maxLength: 10,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9: AaPpMm]'),
                                        ),
                                      ],
                                    ),
                                    _buildModernField(
                                      'Evening Start Time',
                                      eveningStartTimeController,
                                      hint: 'e.g. 04:00 PM',
                                      maxLength: 10,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9: AaPpMm]'),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: isMobile ? 12 : 16),
                                  _buildDialogResponsivePair(
                                    isMobile,
                                    _buildModernField(
                                      'Evening End Time',
                                      eveningEndTimeController,
                                      hint: 'e.g. 08:00 PM',
                                      maxLength: 10,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9: AaPpMm]'),
                                        ),
                                      ],
                                    ),
                                    null,
                                  ),
                                ] else ...[
                                  const SizedBox(height: 16),
                                  _buildDetailItem(
                                    'Evening Shift',
                                    eveningStartTimeController
                                                .text
                                                .isNotEmpty &&
                                            eveningEndTimeController
                                                .text
                                                .isNotEmpty
                                        ? '${eveningStartTimeController.text} to ${eveningEndTimeController.text}'
                                        : eveningStartTimeController
                                              .text
                                              .isNotEmpty
                                        ? 'Starts at ${eveningStartTimeController.text}'
                                        : 'Not Configured',
                                  ),
                                ],
                                const SizedBox(height: 20),
                                if (!canEdit)
                                  _buildDetailItem(
                                    'Available Days',
                                    selectedDays.isNotEmpty
                                        ? selectedDays.join(', ')
                                        : 'Not Provided',
                                  )
                                else ...[
                                  const Text(
                                    'Available Days',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: weekDays.map((day) {
                                      final isSelected = selectedDays.contains(
                                        day,
                                      );
                                      return InkWell(
                                        onTap: () {
                                          setDialogState(() {
                                            if (isSelected)
                                              selectedDays.remove(day);
                                            else
                                              selectedDays.add(day);
                                          });
                                        },
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? AppTheme.primaryColor
                                                : Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: isSelected
                                                  ? AppTheme.primaryColor
                                                  : AppTheme.borderColor,
                                            ),
                                          ),
                                          child: Text(
                                            day,
                                            style: TextStyle(
                                              color: isSelected
                                                  ? Colors.white
                                                  : AppTheme.textSecondaryColor,
                                              fontWeight: isSelected
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Actions
                    Container(
                      padding: EdgeInsets.all(isMobile ? 16 : 24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(24),
                          bottomRight: Radius.circular(24),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: AppTheme.borderColor.withOpacity(0.5),
                          ),
                        ),
                      ),
                      child: Builder(
                        builder: (context) {
                          final cancelBtn = OutlinedButton(
                            onPressed: () =>
                                DiscardDialogHelper.handleCancelOrDismiss(
                                  context,
                                  isDirty: isDirty(),
                                ),
                            style: AppTheme.cancelButton.copyWith(
                              minimumSize: MaterialStateProperty.all(
                                Size(isMobile ? 0 : 120, 48),
                              ),
                            ),
                            child: Text(canEdit ? 'Cancel' : 'Close'),
                          );
                          final saveBtn = canEdit
                              ? ElevatedButton(
                                  onPressed: () async {
                                    try {
                                      await _adminController.updateStaff(
                                        id: doctor.id,
                                        fullname: fullnameController.text,
                                        email: emailController.text,
                                        mobile: mobileController.text,
                                        role: 'Doctor',
                                        medicalLicense: licenseController.text,
                                        specializationId: selectedSpecId,
                                        qualification:
                                            qualificationController.text,
                                        experience: experienceController.text,
                                        patientsAttended:
                                            int.tryParse(
                                              patientsController.text,
                                            ) ??
                                            0,
                                        bio: bioController.text,
                                        availableDays: selectedDays,
                                        morningStartTime:
                                            morningStartTimeController.text
                                                .trim()
                                                .isNotEmpty
                                            ? morningStartTimeController.text
                                                  .trim()
                                            : null,
                                        morningEndTime:
                                            morningEndTimeController.text
                                                .trim()
                                                .isNotEmpty
                                            ? morningEndTimeController.text
                                                  .trim()
                                            : null,
                                        eveningStartTime:
                                            eveningStartTimeController.text
                                                .trim()
                                                .isNotEmpty
                                            ? eveningStartTimeController.text
                                                  .trim()
                                            : null,
                                        eveningEndTime:
                                            eveningEndTimeController.text
                                                .trim()
                                                .isNotEmpty
                                            ? eveningEndTimeController.text
                                                  .trim()
                                            : null,
                                        slotStartTime:
                                            morningStartTimeController.text
                                                .trim()
                                                .isNotEmpty
                                            ? morningStartTimeController.text
                                                  .trim()
                                            : startTimeController.text,
                                        slotEndTime:
                                            eveningEndTimeController.text
                                                .trim()
                                                .isNotEmpty
                                            ? eveningEndTimeController.text
                                                  .trim()
                                            : endTimeController.text,
                                        clinicName: clinicNameController.text,
                                        clinicLocation:
                                            clinicLocationController.text,
                                        consultationFee: double.tryParse(
                                          feeController.text.replaceAll(
                                            RegExp(r'[^0-9.]'),
                                            '',
                                          ),
                                        ),
                                        areasOfExpertise:
                                            expertiseController.text,
                                      );
                                      if (context.mounted) {
                                        Navigator.pop(context);
                                        _loadDoctors();
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Profile updated successfully',
                                            ),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text('Error: $e'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.primaryColor,
                                    foregroundColor: Colors.white,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isMobile ? 16 : 32,
                                      vertical: isMobile ? 14 : 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: const Text(
                                    'Save Changes',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                              : null;

                          if (isMobile && saveBtn != null) {
                            return Row(
                              children: [
                                Expanded(child: cancelBtn),
                                const SizedBox(width: 12),
                                Expanded(child: saveBtn),
                              ],
                            );
                          }
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              cancelBtn,
                              if (saveBtn != null) ...[
                                const SizedBox(width: 16),
                                saveBtn,
                              ],
                            ],
                          );
                        },
                      ),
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

  Widget _buildDialogResponsivePair(
    bool isMobile,
    Widget first,
    Widget? second,
  ) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          first,
          if (second != null) ...[const SizedBox(height: 12), second],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 16),
        Expanded(child: second ?? const SizedBox.shrink()),
      ],
    );
  }

  Widget _buildDetailItem(String label, String value, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  value.trim().isEmpty ? 'Not Provided' : value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfileSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Icon(icon, size: 20, color: AppTheme.primaryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernField(
    String label,
    TextEditingController controller, {
    bool isNumeric = false,
    int maxLines = 1,
    String? hint,
    bool enabled = true,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            readOnly: !enabled,
            keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
            textCapitalization: textCapitalization,
            maxLines: maxLines,
            maxLength: maxLength,
            inputFormatters: inputFormatters,
            style: const TextStyle(
              color: AppTheme.textPrimaryColor,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: hint,
              isDense: true,
              counterText: maxLength != null ? '' : null,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 12,
                horizontal: 16,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: AppTheme.borderColor.withOpacity(0.8),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: AppTheme.borderColor.withOpacity(0.8),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: AppTheme.primaryColor,
                  width: 1.5,
                ),
              ),
              filled: true,
              fillColor: enabled ? Colors.grey.shade50 : Colors.grey.shade100,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernDropdown({
    required String label,
    required int? value,
    required List<Map<String, dynamic>> items,
    required Function(int?)? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: CustomDropdownSearch(
        label: label,
        value: value?.toString(),
        dropdownMap: {
          for (var item in items)
            item['id'].toString(): item['name'].toString(),
        },
        onChanged: onChanged == null
            ? null
            : (val) {
                if (val != null) {
                  onChanged(int.tryParse(val));
                } else {
                  onChanged(null);
                }
              },
      ),
    );
  }

  String _getNextAvailable(UserModel doctor) {
    if (doctor.availableDays == null ||
        doctor.availableDays!.isEmpty ||
        doctor.slotStartTime == null ||
        doctor.slotStartTime!.isEmpty) {
      return '-';
    }

    final now = DateTime.now();
    final List<String> availableDays = List<String>.from(doctor.availableDays!);
    final List<String> weekDays = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];

    int duration = 30;
    if (doctor.slotDuration != null) {
      duration = int.tryParse(doctor.slotDuration!.split(' ')[0]) ?? 30;
    }

    // Check next 7 days for the first available slot
    for (int i = 0; i < 7; i++) {
      final checkDate = now.add(Duration(days: i));
      final dayName = weekDays[checkDate.weekday - 1];

      if (!availableDays.contains(dayName)) continue;
      if (doctor.weeklyOffDays != null &&
          doctor.weeklyOffDays!.contains(dayName))
        continue;

      final dateStr = DateFormat('dd/MM/yyyy').format(checkDate);
      if (doctor.specificLeaveDates != null &&
          doctor.specificLeaveDates!.contains(dateStr))
        continue;

      try {
        DateTime start = _parseTimeOnDate(checkDate, doctor.slotStartTime!);
        DateTime end = doctor.slotEndTime != null
            ? _parseTimeOnDate(checkDate, doctor.slotEndTime!)
            : start.add(
                const Duration(hours: 8),
              ); // Fallback 8 hour window if no end time

        DateTime currentSlot = start;
        while (currentSlot.isBefore(end)) {
          // 1. Check if slot is in the future
          if (currentSlot.isAfter(now)) {
            final timeStr = DateFormat('hh:mm a').format(currentSlot);

            // 2. Check if this specific slot is already booked for this doctor
            bool isBooked = _appointments.any(
              (a) =>
                  a.doctorName == doctor.fullname &&
                  a.appointmentDate == dateStr &&
                  a.appointmentTime == timeStr &&
                  (a.status == 'Confirmed' || a.status == 'Arrived'),
            );

            if (!isBooked) {
              final prefix = i == 0 ? 'Today' : (i == 1 ? 'Tomorrow' : dayName);
              return '$prefix, $timeStr';
            }
          }
          currentSlot = currentSlot.add(Duration(minutes: duration));
        }
      } catch (e) {
        continue;
      }
    }

    return '-';
  }

  DateTime _parseTimeOnDate(DateTime date, String timeStr) {
    final timeParts = timeStr.split(' ');
    final hms = timeParts[0].split(':');
    int hour = int.parse(hms[0]);
    int minute = hms.length > 1 ? int.parse(hms[1]) : 0;

    if (timeParts.length > 1) {
      if (timeParts[1].toUpperCase() == 'PM' && hour < 12) hour += 12;
      if (timeParts[1].toUpperCase() == 'AM' && hour == 12) hour = 0;
    }
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  Widget _buildDialogField(
    String label,
    TextEditingController controller, {
    bool isNumeric = false,
    int maxLines = 1,
    String? hint,
    bool enabled = true,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          TextField(
            controller: controller,
            readOnly: !enabled,
            keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
            maxLines: maxLines,
            maxLength: maxLength,
            inputFormatters: inputFormatters,
            style: const TextStyle(color: Colors.black87, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              isDense: true,
              counterText: maxLength != null ? '' : null,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: enabled ? null : InputBorder.none,
              filled: enabled,
              fillColor: Colors.grey.shade50,
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorDisplayInfo {
  final String initials;
  final String specialization;
  final String experience;
  final String patients;
  final String rating;
  final String availability;
  final String nextAvailable;
  final String shiftTime;

  const _DoctorDisplayInfo({
    required this.initials,
    required this.specialization,
    required this.experience,
    required this.patients,
    required this.rating,
    required this.availability,
    required this.nextAvailable,
    required this.shiftTime,
  });
}
