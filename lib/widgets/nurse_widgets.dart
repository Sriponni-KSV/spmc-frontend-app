import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../utils/app_theme.dart';
import '../utils/app_localizations.dart';
import '../utils/tamil_transliteration_helper.dart';

// --- Models ---

class PatientModel {
  final String name;
  final String age;
  final String phone;
  final String patientId;
  final String initials;
  final Map<String, dynamic>? originalData;

  PatientModel({
    required this.name,
    required this.age,
    required this.phone,
    this.patientId = '',
    required this.initials,
    this.originalData,
  });
}

// --- Shared Dashboard Widgets ---

class StatCard extends StatefulWidget {
  final String title;
  final String value;
  final String subLabel;
  final IconData icon;
  final Color color;
  final bool isMobile;
  final bool isSmall;

  const StatCard({
    Key? key,
    required this.title,
    required this.value,
    required this.subLabel,
    required this.icon,
    required this.color,
    required this.isMobile,
    this.isSmall = true,
  }) : super(key: key);

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final cardBg = isDark
        ? widget.color.withValues(alpha: _isHovered ? 0.16 : 0.10)
        : widget.color.withValues(alpha: _isHovered ? 0.08 : 0.045);
    final cardBorder = widget.color.withValues(alpha: _isHovered ? 0.45 : 0.22);
    final subTextColor =
        isDark ? AppTheme.darkTextSecondaryColor : const Color(0xFF64748B);
    final iconBoxBg = isDark ? AppTheme.darkCardColor : Colors.white;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: widget.isMobile ? 14 : 18,
          vertical: widget.isMobile ? 14 : 16,
        ),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cardBorder, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: _isHovered ? 0.14 : 0.05),
              blurRadius: _isHovered ? 14 : 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    style: TextStyle(
                      color: subTextColor,
                      fontSize: widget.isMobile ? 11.5 : 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.value,
                    style: TextStyle(
                      fontSize: widget.isMobile ? 22 : 26,
                      fontWeight: FontWeight.w800,
                      color: widget.color,
                      letterSpacing: -0.5,
                      height: 1.05,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (widget.subLabel.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.subLabel,
                      style: TextStyle(
                        color: subTextColor.withValues(alpha: 0.85),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: EdgeInsets.all(widget.isMobile ? 10 : 12),
              decoration: BoxDecoration(
                color: iconBoxBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: widget.color.withValues(alpha: 0.15),
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.12),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                widget.icon,
                color: widget.color,
                size: widget.isMobile ? 20 : 23,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LiveClock extends StatefulWidget {
  final bool isDark;
  const LiveClock({Key? key, this.isDark = false}) : super(key: key);

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  late Timer _timer;
  DateTime _currentTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _currentTime = DateTime.now();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = widget.isDark || AppTheme.isDark(context);
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? AppTheme.darkCardColor : AppTheme.backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDarkMode ? AppTheme.darkBorderColor : AppTheme.borderColor.withOpacity(0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.access_time,
            size: 16,
            color: isDarkMode ? AppTheme.secondaryColor : AppTheme.primaryColor,
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('dd/MM/yyyy').format(_currentTime),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: isDarkMode ? AppTheme.darkTextPrimaryColor : AppTheme.textPrimaryColor,
                ),
              ),
              Text(
                DateFormat('hh:mm:ss a').format(_currentTime),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isDarkMode ? AppTheme.secondaryColor : AppTheme.primaryColor,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class QuickActionButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const QuickActionButton({
    Key? key,
    required this.icon,
    required this.label,
    required this.onTap,
  }) : super(key: key);

  @override
  State<QuickActionButton> createState() => _QuickActionButtonState();
}

class _QuickActionButtonState extends State<QuickActionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: AnimatedScale(
          scale: _isHovered ? 1.02 : 1.0,
          duration: const Duration(milliseconds: 200),
          child: InkWell(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: _isHovered
                    ? Colors.white.withOpacity(0.2)
                    : Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _isHovered
                      ? Colors.white.withOpacity(0.3)
                      : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(widget.icon, color: Colors.white, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SpeedDialChild {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const SpeedDialChild({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class CustomSpeedDial extends StatefulWidget {
  final List<SpeedDialChild> children;
  final bool isVisible;

  const CustomSpeedDial({
    Key? key,
    required this.children,
    this.isVisible = true,
  }) : super(key: key);

  @override
  State<CustomSpeedDial> createState() => _CustomSpeedDialState();
}

class _CustomSpeedDialState extends State<CustomSpeedDial>
    with SingleTickerProviderStateMixin {
  bool _isOpen = false;
  bool _isDragging = false;
  static const double _right = 16.0;
  double _bottom = 16.0;
  late AnimationController _controller;
  late Animation<double> _expandAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      value: 0.0,
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );
    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.fastOutSlowIn,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isOpen = !_isOpen;
      if (_isOpen) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isVisible || widget.children.isEmpty) {
      return const SizedBox.shrink();
    }

    // Automatically suppress FAB if a modal dialog, sheet, or overlay route is active
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return const SizedBox.shrink();
    }

    final double screenHeight = MediaQuery.of(context).size.height;
    // Limit vertical dragging to bottom 35% of the screen so it stays out of main content
    final double maxBottom = (screenHeight * 0.35).clamp(16.0, double.infinity);
    final double clampedBottom = _bottom.clamp(16.0, maxBottom);

    return Stack(
      children: [
        if (_isOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _toggle,
            ),
          ),
        Positioned(
          right: _right,
          bottom: clampedBottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (_isOpen)
                ...widget.children.asMap().entries.map((entry) {
                  SpeedDialChild child = entry.value;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FadeTransition(
                      opacity: _expandAnimation,
                      child: ScaleTransition(
                        alignment: Alignment.bottomRight,
                        scale: _expandAnimation,
                        child: InkWell(
                          onTap: () {
                            _toggle();
                            child.onTap();
                          },
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: child.color,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(child.icon, color: Colors.white, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  child.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    color: Colors.white,
                                    fontFamily: AppTheme.fontFamily,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 6),
              MouseRegion(
                cursor: SystemMouseCursors.allScroll,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggle,
                  onPanStart: (_) {
                    setState(() {
                      _isDragging = true;
                    });
                  },
                  onPanUpdate: (details) {
                    setState(() {
                      // Only up and down: dragging up decreases dy -> increases bottom
                      _bottom = (_bottom - details.delta.dy).clamp(16.0, maxBottom);
                    });
                  },
                  onPanEnd: (_) {
                    setState(() {
                      _isDragging = false;
                    });
                  },
                  onPanCancel: () {
                    setState(() {
                      _isDragging = false;
                    });
                  },
                  child: AnimatedContainer(
                    duration: _isDragging
                        ? Duration.zero
                        : const Duration(milliseconds: 250),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _isOpen
                          ? const Color(0xFFE53E3E)
                          : AppTheme.primaryColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.24),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        transitionBuilder: (Widget child, Animation<double> anim) {
                          return RotationTransition(
                            turns: _isOpen
                                ? anim
                                : Tween<double>(begin: 0.125, end: 0).animate(anim),
                            child: FadeTransition(opacity: anim, child: child),
                          );
                        },
                        child: Icon(
                          _isOpen ? Icons.close : Icons.add,
                          key: ValueKey<bool>(_isOpen),
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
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
}

// --- Nurse-Specific Widgets ---

class SearchOverlay extends StatefulWidget {
  final List<dynamic>? patients;
  final VoidCallback? onNewPatient;
  final Function(Map<String, dynamic>?)? onBookAppointment;

  const SearchOverlay({Key? key, this.patients, this.onNewPatient, this.onBookAppointment}) : super(key: key);

  @override
  _SearchOverlayState createState() => _SearchOverlayState();
}

class _SearchOverlayState extends State<SearchOverlay> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  // Removed harcoded static sample patients

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _focusNode.requestFocus());
    _searchController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String query = _searchController.text.toLowerCase().trim();
    final List<PatientModel> displayPatients = (widget.patients ?? [])
        .map((p) {
          String name = p['name']?.toString() ??
              p['full_name']?.toString() ??
              p['patient_name']?.toString() ??
              'Unknown';
          String age = p['age']?.toString() ?? '-';
          String phone = p['phone']?.toString() ??
              p['mobile_number']?.toString() ??
              p['phone_number']?.toString() ??
              '-';
          final rawPid = p['patient_id'] ??
              p['patientId'] ??
              p['patient_display_id'] ??
              p['display_id'] ??
              p['uhid'];
          String patientId = (rawPid != null && rawPid.toString().trim().isNotEmpty)
              ? rawPid.toString().trim()
              : '';
          String initials = '?';
          if (name.trim().isNotEmpty) {
            final parts = name
                .trim()
                .split(' ')
                .where((part) => part.isNotEmpty)
                .take(2)
                .toList();
            if (parts.isNotEmpty) {
              initials = parts.map((part) => part[0].toUpperCase()).join('');
            }
          }
          return PatientModel(
            name: name,
            age: '${age}y',
            phone: phone,
            patientId: patientId,
            initials: initials,
            originalData: p,
          );
        })
        .where((p) {
          if (query.isEmpty) return true;
          final transliteratedName =
              TamilTransliterationHelper.transliterate(p.name).toLowerCase();
          return p.name.toLowerCase().contains(query) ||
              transliteratedName.contains(query) ||
              p.phone.toLowerCase().contains(query) ||
              p.patientId.toLowerCase().contains(query) ||
              (p.originalData?['id']?.toString().toLowerCase().contains(query) ?? false) ||
              (p.originalData?['patient_id']?.toString().toLowerCase().contains(query) ?? false) ||
              (p.originalData?['patientId']?.toString().toLowerCase().contains(query) ?? false) ||
              (p.originalData?['display_id']?.toString().toLowerCase().contains(query) ?? false) ||
              (p.originalData?['patient_display_id']?.toString().toLowerCase().contains(query) ?? false) ||
              (p.originalData?['uhid']?.toString().toLowerCase().contains(query) ?? false);
        })
        .toList();

    final media = MediaQuery.of(context);
    final platform = Theme.of(context).platform;
    final bool isTouchPlatform =
        platform == TargetPlatform.android || platform == TargetPlatform.iOS;
    final bool isCompact =
        media.size.width < 768 || media.size.shortestSide < 600;
    final bool showKeyboardHints =
        !isTouchPlatform && !isCompact && media.viewInsets.bottom == 0;
    final double availableHeight = (media.size.height -
            media.viewInsets.bottom -
            media.padding.vertical)
        .clamp(220.0, media.size.height);
    final double maxModalHeight =
        (availableHeight * (isCompact ? 0.90 : 0.80)).clamp(200.0, 760.0);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: AnimatedPadding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: SafeArea(
          child: Material(
            color: Colors.transparent,
            child: Center(
              child: Container(
                width: 650,
                constraints: BoxConstraints(
                  maxHeight: maxModalHeight,
                ),
                margin: EdgeInsets.symmetric(
                  horizontal: media.size.width < 500 ? 12 : 24,
                  vertical: isCompact ? 8 : 16,
                ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 40,
                  offset: const Offset(0, 20),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Search Input Row
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search,
                        color: AppTheme.iconColor,
                        size: 28,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          focusNode: _focusNode,
                          style: const TextStyle(
                            fontSize: 18,
                            fontFamily: AppTheme.fontFamily,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                context.tr('search_patients_placeholder', fallback: 'Search patients by name, ID, phone, or actions...'),
                            hintStyle: const TextStyle(color: AppTheme.iconColor),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            filled: false,
                            fillColor: Colors.transparent,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: AppTheme.iconColor,
                        ),
                        onPressed: () {
                          if (_searchController.text.isNotEmpty) {
                            _searchController.clear();
                          } else {
                            Navigator.of(context).pop();
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppTheme.borderColor),

                // Content Area
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionTitle(context.tr('quick_actions', fallback: 'Quick Actions')),
                        const SizedBox(height: 16),
                        _buildQuickAction(
                          icon: Icons.person_add_alt_1_outlined,
                          label: context.tr('new_patient', fallback: 'New Patient'),
                          color: AppTheme.dangerColor,
                          onTap: () {
                            Navigator.of(context).pop();
                            if (widget.onNewPatient != null) {
                              widget.onNewPatient!();
                            }
                          },
                        ),
                        if (widget.onBookAppointment != null) ...[
                          const SizedBox(height: 12),
                          _buildQuickAction(
                            icon: Icons.calendar_month_outlined,
                            label: context.tr('book_appointment', fallback: 'Book Appointment'),
                            color: AppTheme.primaryColor,
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onBookAppointment!(null);
                            },
                          ),
                        ],

                        const SizedBox(height: 32),
                        _buildSectionTitle('${context.tr('patients', fallback: 'Patients')} (${displayPatients.length})'),
                        const SizedBox(height: 16),
                        if (displayPatients.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16.0),
                            child: Text(
                              context.tr('no_patients_found', fallback: 'No patients found.'),
                              style: const TextStyle(color: AppTheme.textSecondaryColor),
                            ),
                          )
                        else
                          ...displayPatients
                              .take(10)
                              .map((p) => _buildPatientItem(p))
                              .toList(),
                      ],
                    ),
                  ),
                ),

                // Footer (desktop only; hidden on mobile/touch interfaces)
                if (showKeyboardHints)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    decoration: const BoxDecoration(
                      color: AppTheme.backgroundColor,
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildShortcutHint('Esc', context.tr('to_close', fallback: 'to close')),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        color: AppTheme.textSecondaryColor,
        fontFamily: AppTheme.fontFamily,
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required Color color,
    VoidCallback? onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap ?? () {},
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 16),
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimaryColor,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientItem(PatientModel patient) {
    final bool isTamil =
        Localizations.localeOf(context).languageCode == 'ta';
    final String displayName = TamilTransliterationHelper.formatName(
      patient.name,
      isTamil: isTamil,
      showBoth: true,
    );
    final String ageDisplay =
        isTamil ? patient.age.replaceAll('y', ' வய') : patient.age;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: CircleAvatar(
              backgroundColor: AppTheme.getAvatarColors(patient.name)['bg'],
              radius: 20,
              child: Text(
                patient.initials,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.getAvatarColors(patient.name)['text'],
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppTheme.textPrimaryColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    if (patient.patientId.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          patient.patientId,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                    Text(
                      patient.phone.isNotEmpty
                          ? '$ageDisplay • ${patient.phone}'
                          : ageDisplay,
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (widget.onBookAppointment != null)
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onBookAppointment!(patient.originalData);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(64, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              child: Text(
                context.tr('book', fallback: 'Book'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildShortcutHint(String key, String action) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Text(
            key,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppTheme.textSecondaryColor,
              fontFamily: AppTheme.fontFamily,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          action,
          style: const TextStyle(
            fontSize: 11,
            color: AppTheme.textSecondaryColor,
            fontFamily: AppTheme.fontFamily,
          ),
        ),
      ],
    );
  }
}

class PatientInfoCard extends StatelessWidget {
  final String name;
  final String info;
  final String initials;
  final List<String> tags;
  final VoidCallback onView;
  final VoidCallback onBook;

  const PatientInfoCard({
    Key? key,
    required this.name,
    required this.info,
    required this.initials,
    required this.tags,
    required this.onView,
    required this.onBook,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final bool hasQuickTag = tags.any((t) {
      final l = t.trim().toLowerCase();
      return l == 'quick' || l == 'விரைவு';
    });
    final List<String> otherTags = tags.where((t) {
      final l = t.trim().toLowerCase();
      return l != 'quick' && l != 'விரைவு';
    }).toList();

    final bool isTamil =
        Localizations.localeOf(context).languageCode == 'ta';
    final String displayName = TamilTransliterationHelper.formatName(
      name,
      isTamil: isTamil,
      showBoth: true,
    );
    final avatarColors = AppTheme.getAvatarColors(name);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDCDFE4), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: avatarColors['bg'],
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: avatarColors['text'],
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 2,
                      softWrap: true,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      info,
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontSize: 12.5,
                      ),
                      maxLines: 2,
                      softWrap: true,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (hasQuickTag) ...[
                const SizedBox(width: 8),
                HealthTag(label: context.tr('quick_tag', fallback: 'Quick')),
              ],
            ],
          ),
          if (otherTags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: otherTags.map((tag) => HealthTag(label: tag)).toList(),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onView,
                  icon: const Icon(
                    Icons.remove_red_eye_outlined,
                    size: 16,
                    color: AppTheme.primaryColor,
                  ),
                  label: Text(
                    context.tr('view', fallback: 'View'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onBook,
                  icon: const Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: Text(
                    context.tr('book', fallback: 'Book'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class HealthTag extends StatelessWidget {
  final String label;

  const HealthTag({Key? key, required this.label}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color color;
    Color bgColor;

    final lower = label.trim().toLowerCase();
    String displayLabel = label;

    switch (lower) {
      case 'diabetic':
      case 'நீரிழிவு':
        color = AppTheme.dangerColor;
        bgColor = AppTheme.dangerBg;
        displayLabel = context.tr('diabetic_tag', fallback: 'Diabetic');
        break;
      case 'high risk':
      case 'அதிக ஆபத்து':
        color = AppTheme.dangerColor;
        bgColor = AppTheme.dangerBg;
        displayLabel = context.tr('high_risk', fallback: 'High Risk');
        break;
      case 'hypertension':
      case 'உயர் இரத்த அழுத்தம்':
        color = AppTheme.dangerColor;
        bgColor = AppTheme.dangerBg;
        displayLabel = context.tr('hypertension', fallback: 'Hypertension');
        break;
      case 'quick':
      case 'விரைவு':
        color = const Color(0xFF805AD5);
        bgColor = const Color(0xFFFAF5FF);
        displayLabel = context.tr('quick_tag', fallback: 'Quick');
        break;
      case 'male':
      case 'ஆண்':
        color = AppTheme.primaryColor;
        bgColor = AppTheme.primaryColor.withOpacity(0.1);
        displayLabel = context.tr('male', fallback: 'Male');
        break;
      case 'female':
      case 'பெண்':
        color = const Color(0xFFD53F8C);
        bgColor = const Color(0xFFFFF5F7);
        displayLabel = context.tr('female', fallback: 'Female');
        break;
      default:
        color = AppTheme.primaryColor;
        bgColor = AppTheme.primaryColor.withOpacity(0.1);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        displayLabel,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip({Key? key, required this.status}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color color;
    Color bgColor;

    switch (status.toLowerCase()) {
      case 'active':
        color = AppTheme.successColor;
        bgColor = const Color(0xFFF0FFF4);
        break;
      case 'inactive':
        color = AppTheme.dangerColor;
        bgColor = AppTheme.dangerBg;
        break;
      default:
        color = AppTheme.primaryColor;
        bgColor = AppTheme.primaryColor.withOpacity(0.1);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
