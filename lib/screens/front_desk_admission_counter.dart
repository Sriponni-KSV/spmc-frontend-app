import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../utils/app_theme.dart';
import '../utils/app_notification.dart';
import '../controllers/ipd_controller.dart';
import '../services/bed_sync_service.dart';
import '../widgets/custom_dropdown_search.dart';
import '../widgets/live_available_bed_picker.dart';

class FrontDeskAdmissionCounterView extends StatefulWidget {
  const FrontDeskAdmissionCounterView({Key? key}) : super(key: key);

  @override
  State<FrontDeskAdmissionCounterView> createState() =>
      _FrontDeskAdmissionCounterViewState();
}

class _FrontDeskAdmissionCounterViewState
    extends State<FrontDeskAdmissionCounterView> {
  final IpdController _ipdController = IpdController();

  List<Map<String, dynamic>> _pendingRequests = [];
  List<Map<String, dynamic>> _beds = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    BedSyncService.instance.acquire();
    BedSyncService.instance.bedsNotifier.addListener(_onLiveBedsChanged);
    _fetchRequests();
  }

  @override
  void dispose() {
    BedSyncService.instance.bedsNotifier.removeListener(_onLiveBedsChanged);
    BedSyncService.instance.release();
    super.dispose();
  }

  void _onLiveBedsChanged() {
    if (!mounted) return;
    final live = BedSyncService.instance.beds;
    if (live.isNotEmpty) {
      setState(() => _beds = live);
    }
  }

  Future<void> _fetchRequests() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await _ipdController.fetchPendingRequests();
      final bedsData = await _ipdController.fetchBeds();
      final seenIds = <String>{};
      final uniqueRequests = <Map<String, dynamic>>[];
      for (final req in data) {
        final key = (req['admission_id'] ?? req['appointment_id'] ?? req['id'] ?? req['patient_id'])?.toString();
        if (key != null && !seenIds.add(key)) continue;
        uniqueRequests.add(req);
      }
      if (mounted) {
        setState(() {
          _pendingRequests = uniqueRequests;
          _beds = bedsData;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;
    final totalBeds = _beds.length;
    final availableBeds = _beds.where((b) => b['status'] == 'Available').length;

    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 12 : 20,
              isMobile ? 12 : 16,
              isMobile ? 12 : 20,
              0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Admission Counter',
                        style: TextStyle(
                          fontSize: isMobile ? 20 : 24,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                          letterSpacing: -0.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Review and process pending IPD admission requests',
                        style: TextStyle(
                          color: AppTheme.textSecondaryColor,
                          fontSize: isMobile ? 11.5 : 12.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _fetchRequests,
                  icon: const Icon(Icons.refresh, size: 16, color: Colors.white),
                  label: const Text(
                    'Refresh',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 36),
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 10 : 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: isMobile ? 12 : 14),

          // Stats Row
          Padding(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20),
            child: _buildStatsRow(isMobile),
          ),
          SizedBox(height: isMobile ? 10 : 12),

          // TabBar
          Container(
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppTheme.borderColor, width: 1),
              ),
            ),
            child: TabBar(
              labelColor: AppTheme.primaryColor,
              unselectedLabelColor: AppTheme.textSecondaryColor,
              indicatorColor: AppTheme.primaryColor,
              indicatorWeight: 2.5,
              isScrollable: isMobile,
              tabAlignment: isMobile ? TabAlignment.start : null,
              tabs: [
                Tab(text: 'Pending Requests (${_pendingRequests.length})'),
                Tab(text: 'Bed Availability ($availableBeds/$totalBeds)'),
              ],
            ),
          ),

          // Tab Content
          Expanded(
            child: TabBarView(
              children: [
                // Tab 1: Pending Requests
                ListView(
                  padding: EdgeInsets.all(isMobile ? 12 : 16),
                  children: [
                    _buildRequestsList(isMobile),
                  ],
                ),
                // Tab 2: Bed Availability
                _buildBedAvailabilityTab(isMobile),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(bool isMobile) {
    final emergencyCount = _pendingRequests.where((r) {
      final isEmg = r['is_emergency'] == true || r['is_emergency'] == 'true' || r['is_emergency'] == 1;
      final prio = (r['priority'] ?? r['triage_priority'] ?? '').toString().toLowerCase();
      final reason = (r['reason_for_admission'] ?? '').toString().toUpperCase();
      final bed = (r['bed_type_requirement'] ?? '').toString().toUpperCase();
      return isEmg || prio == 'emergency' || reason.contains('[EMERGENCY') || bed == 'ICU';
    }).length;

    final todayPrefix = DateTime.now().toIso8601String().substring(0, 10);
    final todayCount = _pendingRequests
        .where((r) => (r['requested_at']?.toString() ?? '').startsWith(todayPrefix))
        .length;

    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Pending',
            _pendingRequests.length.toString(),
            'Awaiting processing',
            Icons.pending_actions_outlined,
            const Color(0xFFE67E22),
            isMobile,
          ),
        ),
        SizedBox(width: isMobile ? 8 : 12),
        Expanded(
          child: _buildStatCard(
            'Today',
            todayCount.toString(),
            'Requests today',
            Icons.today_outlined,
            const Color(0xFF2980B9),
            isMobile,
          ),
        ),
        SizedBox(width: isMobile ? 8 : 12),
        Expanded(
          child: _buildStatCard(
            isMobile ? 'Emergency' : 'Emergency Requests',
            emergencyCount.toString(),
            'High priority',
            Icons.emergency_outlined,
            const Color(0xFFC0392B),
            isMobile,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String title, String value, String subtitle, IconData icon, Color color, bool isMobile) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 14,
        vertical: isMobile ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(isMobile ? 6 : 9),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: isMobile ? 18 : 20),
          ),
          SizedBox(width: isMobile ? 8 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: TextStyle(
                      fontSize: isMobile ? 18 : 22,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                      color: color),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontWeight: FontWeight.w600, fontSize: isMobile ? 11.5 : 13),
                ),
                if (!isMobile)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppTheme.textSecondaryColor, fontSize: 11),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsList(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 16,
              12,
              isMobile ? 14 : 16,
              8,
            ),
            child: Row(
              children: [
                const Icon(Icons.list_alt_outlined,
                    color: AppTheme.primaryColor, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pending Admission Requests',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: isMobile ? 14 : 15,
                        color: AppTheme.textPrimaryColor),
                  ),
                ),
                if (_pendingRequests.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE67E22).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_pendingRequests.length} pending',
                      style: const TextStyle(
                          color: Color(0xFFE67E22),
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.error_outline,
                        color: Colors.red.shade400, size: 32),
                    const SizedBox(height: 8),
                    Text('Error: $_error',
                        style: const TextStyle(color: Colors.red, fontSize: 13)),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: _fetchRequests,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else if (_pendingRequests.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.check_circle_outline,
                          color: Colors.green.shade400, size: 32),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No pending admission requests',
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimaryColor),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'All admission requests have been processed',
                      style: TextStyle(
                          color: AppTheme.textSecondaryColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else
            ...List.generate(_pendingRequests.length, (i) {
              final req = _pendingRequests[i];
              return _buildRequestCard(req, i, isMobile);
            }),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _buildRequestCard(
      Map<String, dynamic> req, int index, bool isMobile) {
    String timeAgo = '';
    try {
      final requested = DateTime.parse(req['requested_at'] ?? '');
      final diff = DateTime.now().difference(requested);
      if (diff.inMinutes < 60) {
        timeAgo = '${diff.inMinutes}m ago';
      } else if (diff.inHours < 24) {
        timeAgo = '${diff.inHours}h ago';
      } else {
        timeAgo = DateFormat('dd MMM').format(requested);
      }
    } catch (_) {}

    final bool isEmergency = req['is_emergency'] == true ||
        req['is_emergency'] == 'true' ||
        req['is_emergency'] == 1 ||
        (req['priority'] ?? '').toString().toLowerCase() == 'emergency' ||
        (req['triage_priority'] ?? '').toString().toLowerCase() == 'emergency' ||
        (req['reason_for_admission'] ?? '').toString().toUpperCase().contains('[EMERGENCY') ||
        (req['bed_type_requirement'] ?? '').toString().toUpperCase() == 'ICU';

    final bool isDirectEmergency = req['is_direct_emergency_admission'] == true;
    final String requiredWard = (req['bed_type_requirement'] ?? '').toString().trim();
    final String statusText = (req['status']?.toString().trim().isNotEmpty ?? false)
        ? req['status'].toString().trim()
        : 'Admission Requested';
    final String rawDoc = (req['doctor_name'] ?? '-').toString().trim();
    final String docDisplay = (rawDoc.isEmpty ||
            rawDoc == '-' ||
            rawDoc.toLowerCase().startsWith('dr.') ||
            rawDoc.toLowerCase().startsWith('dr ') ||
            rawDoc.toLowerCase().startsWith('nurse '))
        ? (rawDoc.isEmpty ? '-' : rawDoc)
        : 'Dr. $rawDoc';

    final String assignedBed = (req['bed_number'] ?? '').toString().trim();
    final String rawDiagnosis = (req['diagnosis'] ?? '').toString().trim();
    final String cleanReason = (req['reason_for_admission'] ?? '')
        .toString()
        .replaceAll(RegExp(r'\s*\(Requested Bed Type:\s*[^\)]+\)'), '')
        .trim();

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 14,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isEmergency ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: isEmergency ? const Color(0xFFDC2626) : AppTheme.primaryColor,
                width: 4,
              ),
            ),
          ),
          padding: EdgeInsets.all(isMobile ? 12 : 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Patient identity + Single concise status badge + time
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: isEmergency
                        ? const Color(0xFFFEE2E2)
                        : AppTheme.primaryColor.withValues(alpha: 0.1),
                    child: Text(
                      (req['patient_name']?.toString() ?? 'P')
                          .substring(0, 1)
                          .toUpperCase(),
                      style: TextStyle(
                        color: isEmergency ? const Color(0xFFDC2626) : AppTheme.primaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                req['patient_name']?.toString() ?? '-',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: AppTheme.textPrimaryColor,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: isDirectEmergency
                                    ? const Color(0xFFECFDF5)
                                    : (isEmergency
                                        ? const Color(0xFFFEF2F2)
                                        : const Color(0xFFFFFBEB)),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isDirectEmergency
                                      ? const Color(0xFFA7F3D0)
                                      : (isEmergency
                                          ? const Color(0xFFFECACA)
                                          : const Color(0xFFFDE68A)),
                                ),
                              ),
                              child: Text(
                                isDirectEmergency
                                    ? (assignedBed.isNotEmpty
                                        ? 'Emergency Admitted • Bed $assignedBed'
                                        : 'Emergency Admitted')
                                    : (isEmergency ? 'Emergency Request' : statusText),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isDirectEmergency
                                      ? const Color(0xFF047857)
                                      : (isEmergency
                                          ? const Color(0xFFB91C1C)
                                          : const Color(0xFFB45309)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${req['patient_display_id'] ?? ''} • ${req['patient_gender'] ?? ''} • ${req['patient_age'] ?? ''}y',
                          style: const TextStyle(
                            color: AppTheme.textSecondaryColor,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (timeAgo.isNotEmpty)
                    Text(
                      timeAgo,
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 11.5,
                      ),
                    ),
                ],
              ),

              if (req['active_admission'] != null && !isDirectEmergency) ...[
                const SizedBox(height: 8),
                Text(
                  'Already admitted in Bed ${req['active_admission']['bed_number']} (${req['active_admission']['ward_type']} Ward)',
                  style: const TextStyle(
                    color: Color(0xFFB45309),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],

              // Row 2: Clean inline metadata
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  _metaItem(Icons.person_outline, docDisplay),
                  if ((req['patient_phone'] ?? '').toString().isNotEmpty)
                    _metaItem(Icons.phone_outlined, req['patient_phone'].toString()),
                  _metaItem(
                    Icons.hotel_outlined,
                    requiredWard.isNotEmpty ? '$requiredWard Ward' : 'General Ward',
                  ),
                ],
              ),

              // Row 3: Clinical summary + Action button
              if (rawDiagnosis.isNotEmpty || cleanReason.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (rawDiagnosis.isNotEmpty)
                        Text(
                          'Diagnosis: $rawDiagnosis',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textPrimaryColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (rawDiagnosis.isNotEmpty && cleanReason.isNotEmpty)
                        const SizedBox(height: 3),
                      if (cleanReason.isNotEmpty)
                        Text(
                          cleanReason,
                          style: TextStyle(
                            fontSize: 12,
                            color: isEmergency ? const Color(0xFF991B1B) : AppTheme.textSecondaryColor,
                            fontWeight: isEmergency ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 10),
              Align(
                alignment: isMobile ? Alignment.center : Alignment.centerRight,
                child: SizedBox(
                  width: isMobile ? double.infinity : null,
                  child: ElevatedButton.icon(
                    onPressed: () => _showProcessDialog(req),
                    icon: Icon(
                      isDirectEmergency
                          ? Icons.fact_check_outlined
                          : (isEmergency ? Icons.priority_high_rounded : Icons.assignment_turned_in_outlined),
                      size: 15,
                      color: Colors.white,
                    ),
                    label: Text(
                      isDirectEmergency
                          ? 'Complete Formalities'
                          : (isEmergency ? 'Process Emergency' : 'Process Admission'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isEmergency ? const Color(0xFFDC2626) : AppTheme.primaryColor,
                      minimumSize: Size(isMobile ? double.infinity : 0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaItem(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppTheme.textSecondaryColor),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  String _getFriendlyAdmissionErrorMessage(dynamic error) {
    final raw = (error?.toString() ?? '')
        .replaceAll('Exception: ', '')
        .replaceAll('Error: ', '')
        .trim();
    final lower = raw.toLowerCase();

    // 1. Active or duplicate admission
    if (lower.contains('active admission') ||
        lower.contains('duplicate') ||
        lower.contains('already admitted') ||
        lower.contains('already has an active')) {
      return 'This patient already has an active admission in another bed or ward. Please verify patient status or discharge the existing admission before proceeding.';
    }

    // 2. Bed unavailable or occupied
    if (lower.contains('bed is not available') ||
        lower.contains('no longer available') ||
        lower.contains('bed is occupied') ||
        lower.contains('already occupied') ||
        lower.contains('not available')) {
      return 'The selected bed is no longer available. Please select another available bed or ward to allocate to the patient.';
    }

    // 3. Bed not found
    if (lower.contains('bed not found')) {
      return 'The selected bed could not be identified in the system. Please refresh the available beds list and select an available bed.';
    }

    // 4. Patient not found / invalid
    if (lower.contains('patient not found') || lower.contains('patient record')) {
      return 'Patient information could not be verified. Please confirm the patient details and try again.';
    }

    // 5. Missing required details
    if (lower.contains('required') || lower.contains('missing') || lower.contains('invalid input')) {
      return 'Some required admission details are missing. Please ensure patient name, doctor, and bed selection are filled correctly.';
    }

    // 6. Network connectivity
    if (lower.contains('socketexception') ||
        lower.contains('connection refused') ||
        lower.contains('clientexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('network') ||
        lower.contains('timed out') ||
        lower.contains('timeout')) {
      return 'Unable to connect to the hospital network server. Please check your network connection and try again.';
    }

    // 7. Database constraint or internal server error
    if (lower.contains('violates') ||
        lower.contains('constraint') ||
        lower.contains('database') ||
        lower.contains('transaction') ||
        lower.contains('server error') ||
        lower.contains('internal server') ||
        lower.contains('sql') ||
        lower.contains('500') ||
        lower.contains('syntaxerror') ||
        lower.contains('null value') ||
        lower.contains('relation')) {
      return 'Unable to complete admission due to a system processing error. Please verify the bed availability and patient details, or contact hospital IT support if the issue persists.';
    }

    // 8. Clean server message if reasonable
    if (raw.isNotEmpty &&
        !raw.contains('{') &&
        !raw.contains('}') &&
        !raw.contains('(') &&
        !raw.contains(')') &&
        raw.length < 120 &&
        !lower.contains('error') &&
        !lower.contains('exception')) {
      return '$raw Please check details and try again.';
    }

    return 'Unable to create admission record. Please verify patient and bed availability, then try again.';
  }

  void _showProcessDialog(Map<String, dynamic> req) {
    final formKey = GlobalKey<FormState>();
    bool isSubmitting = false;
    bool documentsVerified = false;
    String? dialogError;

    final bool isDirectEmergency = req['is_direct_emergency_admission'] == true;
    final bool hasAssignedBed =
        isDirectEmergency && (req['bed_number'] ?? '').toString().trim().isNotEmpty;

    final bool isEmergency = req['is_emergency'] == true ||
        req['is_emergency'] == 'true' ||
        req['is_emergency'] == 1 ||
        (req['priority'] ?? '').toString().toLowerCase() == 'emergency' ||
        (req['triage_priority'] ?? '').toString().toLowerCase() == 'emergency' ||
        (req['reason_for_admission'] ?? '').toString().toUpperCase().contains('[EMERGENCY') ||
        (req['bed_type_requirement'] ?? '').toString().toUpperCase() == 'ICU';

    // Bed selection fields
    String? selectedWardType = req['bed_type_requirement'];
    if (selectedWardType != null && selectedWardType.trim().isNotEmpty) {
      const allowedWards = ['General', 'Semi-Private', 'Private', 'ICU', 'Recovery Room'];
      final trimmed = selectedWardType.trim();
      final match = allowedWards.firstWhere(
        (w) => trimmed.toLowerCase().contains(w.toLowerCase()),
        orElse: () => '',
      );
      selectedWardType = match.isNotEmpty ? match : null;
    } else {
      selectedWardType = null;
    }

    String? selectedBedNumber;

    // Insurance fields
    final TextEditingController insuranceProviderController =
        TextEditingController();
    final TextEditingController insurancePolicyNoController =
        TextEditingController();
    final TextEditingController advancePaymentController =
        TextEditingController();

    // Document checklist
    final Map<String, bool> docChecklist = {
      'Referral Letter / Doctor Note': false,
      'Insurance Card / Policy Document': false,
      'ID Proof (Aadhar / Passport)': false,
      'Previous Medical Records': false,
    };

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setD) {
          void updateBedsForWard(String? ward) {
            setD(() {
              dialogError = null;
              selectedWardType = ward;
              selectedBedNumber = null;
            });
          }

          final double screenWidth = MediaQuery.of(ctx).size.width;
          final bool isMobileWidth = screenWidth < 600;
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            child: Container(
              width: isMobileWidth ? screenWidth * 0.95 : 560,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.9,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 20, 20, 20),
                    decoration: BoxDecoration(
                      color: isEmergency ? const Color(0xFFDC2626) : AppTheme.primaryColor,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                            isEmergency ? Icons.warning_rounded : Icons.assignment_turned_in_outlined,
                            color: Colors.white,
                            size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isDirectEmergency
                                    ? 'Complete Emergency Admission Formalities'
                                    : (isEmergency
                                        ? 'Emergency Bed Allocation & Admission'
                                        : 'Process Admission'),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16),
                              ),
                              Text(
                                req['patient_name']?.toString() ?? '',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close,
                              color: Colors.white, size: 20),
                        ),
                      ],
                    ),
                  ),

                  // Content
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Patient Summary
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F7FF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                children: [
                                  _summaryRow('Patient',
                                      req['patient_name']?.toString() ?? '-'),
                                  _summaryRow('Doctor',
                                      'Dr. ${req['doctor_name'] ?? '-'}'),
                                  _summaryRow('Diagnosis',
                                      (req['diagnosis'] ?? '').toString().trim().isNotEmpty
                                          ? req['diagnosis'].toString()
                                          : '-'),
                                  _summaryRow('Required Ward',
                                      '${(req['bed_type_requirement'] ?? 'General').toString()} Ward'),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),

                            if (req['active_admission'] != null && !isDirectEmergency) ...[
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 16),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFF59E0B)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: const [
                                        Icon(Icons.hotel_rounded, size: 18, color: Color(0xFFD97706)),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Patient is Already Admitted',
                                            style: TextStyle(
                                              color: Color(0xFF92400E),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Current Allocation: Bed ${req['active_admission']['bed_number']} in ${req['active_admission']['ward_type']} Ward (Status: ${req['active_admission']['status']}).\nDuplicate admission requests and room reallocation are restricted to retain existing patient allocation.',
                                      style: const TextStyle(
                                        color: Color(0xFF92400E),
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Bed Allocation
                            if (hasAssignedBed) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFF6EE7B7)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.check_circle_rounded,
                                        size: 20, color: Color(0xFF059669)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Patient Directly Admitted (Emergency)',
                                            style: TextStyle(
                                              color: Color(0xFF065F46),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Assigned Bed: Bed ${req['bed_number']} (${req['bed_type_requirement'] ?? 'General'} Ward). Complete document verification and advance payment below.',
                                            style: const TextStyle(
                                              color: Color(0xFF047857),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                            ] else ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Bed Allocation',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: AppTheme.textPrimaryColor)),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
                                    ),
                                    child: Text(
                                      'Requested: ${req['bed_type_requirement'] ?? 'General'} Ward',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF4F46E5),
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                             CustomDropdownSearch(
                               label: 'Ward Type',
                               hint: 'Select Ward Type',
                               value: selectedWardType,
                               dropdownMap: const {
                                 'General': 'General Ward',
                                 'Semi-Private': 'Semi-Private Ward',
                                 'Private': 'Private Ward',
                                 'ICU': 'ICU',
                                 'Recovery Room': 'Recovery Room',
                               },
                               onChanged: (val) {
                                 updateBedsForWard(val);
                               },
                               validator: (val) => val == null || val.isEmpty ? 'Please select a ward type' : null,
                             ),
                             const SizedBox(height: 16),
                             LiveAvailableBedPicker(
                               label: 'Available Beds',
                               wardType: selectedWardType,
                               selectedBedNumber: selectedBedNumber,
                               fallbackBeds: _beds,
                               useBedPrefix: true,
                               onChanged: (val) {
                                 setD(() {
                                   dialogError = null;
                                   selectedBedNumber = val;
                                 });
                               },
                               onBedConflictCleared: (_) {
                                 setD(() {
                                   selectedBedNumber = null;
                                 });
                               },
                               validator: (val, liveAvailable) {
                                 if (selectedWardType != null && liveAvailable.isEmpty) {
                                   return 'No beds available in the selected ward. Please select another ward.';
                                 }
                                 return val == null || val.isEmpty ? 'Please select a bed' : null;
                               },
                             ),
                             const SizedBox(height: 20),
                            ],

                            // Documents Checklist
                            const Text('Documents Verification',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: AppTheme.textPrimaryColor)),
                            const SizedBox(height: 10),
                            ...docChecklist.keys.map((doc) {
                              return CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                visualDensity: VisualDensity.compact,
                                title: Text(doc,
                                    style: const TextStyle(fontSize: 13)),
                                value: docChecklist[doc],
                                activeColor: AppTheme.primaryColor,
                                onChanged: (v) {
                                  setD(() => docChecklist[doc] = v ?? false);
                                  setD(() => documentsVerified =
                                      docChecklist.values.every((v) => v));
                                },
                              );
                            }).toList(),
                            const SizedBox(height: 16),

                            // Insurance Details
                            const Text('Insurance Details (Optional)',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: AppTheme.textPrimaryColor)),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: insuranceProviderController,
                              maxLength: 50,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z ]')),
                              ],
                              decoration: _fieldDecoration(
                                  'Insurance Provider',
                                  Icons.health_and_safety_outlined),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: insurancePolicyNoController,
                              maxLength: 50,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\-/]')),
                              ],
                              decoration: _fieldDecoration(
                                  'Policy Number', Icons.numbers_outlined),
                            ),
                            const SizedBox(height: 16),

                            // Advance Payment
                            const Text('Advance Payment',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: AppTheme.textPrimaryColor)),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: advancePaymentController,
                              maxLength: 10,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                              ],
                              decoration: _fieldDecoration(
                                  'Amount collected (₹)',
                                  Icons.currency_rupee_outlined),
                            ),
                            const SizedBox(height: 16),

                            // Docs verified indicator
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: documentsVerified
                                    ? Colors.green.shade50
                                    : Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: documentsVerified
                                        ? Colors.green.shade200
                                        : Colors.orange.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    documentsVerified
                                        ? Icons.check_circle_outline
                                        : Icons.info_outline,
                                    color: documentsVerified
                                        ? Colors.green
                                        : Colors.orange.shade700,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      documentsVerified
                                          ? 'All documents verified ✓'
                                          : 'Check all documents to mark verification complete',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: documentsVerified
                                              ? Colors.green.shade700
                                              : Colors.orange.shade800),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Footer actions
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (dialogError != null) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: AppTheme.dangerColor.withOpacity(0.4)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.error_outline_rounded,
                                    size: 18, color: AppTheme.dangerColor),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    dialogError!,
                                    style: const TextStyle(
                                      color: AppTheme.dangerColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () => setD(() => dialogError = null),
                                  borderRadius: BorderRadius.circular(12),
                                  child: const Padding(
                                    padding: EdgeInsets.all(2.0),
                                    child: Icon(Icons.close,
                                        size: 16, color: AppTheme.dangerColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        isMobileWidth
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (req['active_admission'] != null) ...[
                                    StatefulBuilder(
                                      builder: (ctx2, setBtn) => ElevatedButton.icon(
                                        onPressed: isSubmitting
                                            ? null
                                            : () async {
                                                setBtn(() => isSubmitting = true);
                                                final nav = Navigator.of(ctx);
                                                try {
                                                  await _ipdController.dismissPendingRequest(req['appointment_id']);
                                                  nav.pop();
                                                  AppNotification.showSuccess(
                                                    context,
                                                    'Retained existing bed ${req['active_admission']['bed_number']}. Duplicate request dismissed.',
                                                    atTop: true,
                                                  );
                                                  if (mounted) _fetchRequests();
                                                } catch (e) {
                                                  setBtn(() => isSubmitting = false);
                                                  final cleanErr = _getFriendlyAdmissionErrorMessage(e);
                                                  setD(() => dialogError = cleanErr);
                                                }
                                              },
                                        icon: const Icon(Icons.check_circle_outline, size: 16, color: Colors.white),
                                        label: const Text('Retain Current Bed & Dismiss Request',
                                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF0F766E),
                                          minimumSize: const Size(double.infinity, 44),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ] else ...[
                                    StatefulBuilder(
                                      builder: (ctx2, setBtn) => ElevatedButton.icon(
                                        onPressed: isSubmitting
                                            ? null
                                            : () async {
                                                if (!formKey.currentState!.validate()) {
                                                  return;
                                                }
                                                setD(() => dialogError = null);
                                                setBtn(() => isSubmitting = true);
                                                // Capture context-dependent objects before async gap
                                                final nav = Navigator.of(ctx);
                                                try {
                                                  final insuranceDetails = {
                                                    'provider': insuranceProviderController.text.trim(),
                                                    'policy_no': insurancePolicyNoController.text.trim(),
                                                  };
                                                  await _ipdController.createAdmissionRecord({
                                                    if (req['admission_id'] != null) 'admission_id': req['admission_id'],
                                                    'patient_id': req['patient_id'],
                                                    'appointment_id': req['appointment_id'],
                                                    'doctor_name': req['doctor_name'],
                                                    'diagnosis': req['diagnosis'],
                                                    'bed_type_requirement': selectedWardType,
                                                    'reason_for_admission': req['reason_for_admission'],
                                                    'bed_number': selectedBedNumber,
                                                    'insurance_details':
                                                        (insuranceDetails['provider']?.isNotEmpty ?? false)
                                                            ? insuranceDetails
                                                            : null,
                                                    'documents_verified': documentsVerified,
                                                    'advance_payment': advancePaymentController
                                                            .text
                                                            .trim()
                                                            .isNotEmpty
                                                        ? double.tryParse(
                                                            advancePaymentController.text.trim())
                                                        : null,
                                                  });
                                                  nav.pop();
                                                  AppNotification.showSuccess(
                                                    context,
                                                    req['is_direct_emergency_admission'] == true
                                                        ? 'Emergency admission formalities completed successfully!'
                                                        : 'Admission record created and bed allocated successfully!',
                                                    atTop: true,
                                                  );
                                                  if (mounted) _fetchRequests();
                                                } catch (e) {
                                                  setBtn(() => isSubmitting = false);
                                                  final cleanErr = _getFriendlyAdmissionErrorMessage(e);
                                                  setD(() => dialogError = cleanErr);
                                                  AppNotification.showError(
                                                    ctx,
                                                    cleanErr,
                                                    atTop: true,
                                                  );
                                                }
                                              },
                                        icon: isSubmitting
                                            ? const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child: CircularProgressIndicator(
                                                    strokeWidth: 2, color: Colors.white))
                                            : const Icon(Icons.check_outlined,
                                                size: 16, color: Colors.white),
                                        label: Text(
                                          isSubmitting
                                              ? 'Processing...'
                                              : (isDirectEmergency
                                                  ? 'Complete Formalities'
                                                  : 'Confirm & Create Record'),
                                          style: const TextStyle(color: Colors.white),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.primaryColor,
                                          minimumSize: const Size(double.infinity, 44),
                                          shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  OutlinedButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    style: AppTheme.cancelButton.copyWith(
                                      minimumSize: WidgetStateProperty.all(
                                          const Size(double.infinity, 44)),
                                    ),
                                    child: const Text('Cancel'),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    style: AppTheme.cancelButton,
                                    child: const Text('Cancel'),
                                  ),
                                  const SizedBox(width: 12),
                                  if (req['active_admission'] != null && !isDirectEmergency)
                                    StatefulBuilder(
                                      builder: (ctx2, setBtn) => ElevatedButton.icon(
                                        onPressed: isSubmitting
                                            ? null
                                            : () async {
                                                setBtn(() => isSubmitting = true);
                                                final nav = Navigator.of(ctx);
                                                try {
                                                  await _ipdController.dismissPendingRequest(req['appointment_id']);
                                                  nav.pop();
                                                  AppNotification.showSuccess(
                                                    context,
                                                    'Retained existing bed ${req['active_admission']['bed_number']}. Duplicate request dismissed.',
                                                    atTop: true,
                                                  );
                                                  if (mounted) _fetchRequests();
                                                } catch (e) {
                                                  setBtn(() => isSubmitting = false);
                                                  final cleanErr = _getFriendlyAdmissionErrorMessage(e);
                                                  setD(() => dialogError = cleanErr);
                                                }
                                              },
                                        icon: const Icon(Icons.check_circle_outline, size: 16, color: Colors.white),
                                        label: const Text('Retain Current Bed & Dismiss Request',
                                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF0F766E),
                                          minimumSize: const Size(0, 44),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    )
                                  else
                                    StatefulBuilder(
                                      builder: (ctx2, setBtn) => ElevatedButton.icon(
                                        onPressed: isSubmitting
                                            ? null
                                            : () async {
                                                if (!formKey.currentState!.validate()) {
                                                  return;
                                                }
                                                setD(() => dialogError = null);
                                                setBtn(() => isSubmitting = true);
                                                // Capture context-dependent objects before async gap
                                                final nav = Navigator.of(ctx);
                                                try {
                                                  final insuranceDetails = {
                                                    'provider': insuranceProviderController.text.trim(),
                                                    'policy_no': insurancePolicyNoController.text.trim(),
                                                  };
                                                  await _ipdController.createAdmissionRecord({
                                                    if (req['admission_id'] != null) 'admission_id': req['admission_id'],
                                                    'patient_id': req['patient_id'],
                                                    'appointment_id': req['appointment_id'],
                                                    'doctor_name': req['doctor_name'],
                                                    'diagnosis': req['diagnosis'],
                                                    'bed_type_requirement': selectedWardType,
                                                    'reason_for_admission': req['reason_for_admission'],
                                                    'bed_number': selectedBedNumber,
                                                    'insurance_details':
                                                        (insuranceDetails['provider']?.isNotEmpty ?? false)
                                                            ? insuranceDetails
                                                            : null,
                                                    'documents_verified': documentsVerified,
                                                    'advance_payment': advancePaymentController
                                                            .text
                                                            .trim()
                                                            .isNotEmpty
                                                        ? double.tryParse(
                                                            advancePaymentController.text.trim())
                                                        : null,
                                                  });
                                                  nav.pop();
                                                  AppNotification.showSuccess(
                                                    context,
                                                    req['is_direct_emergency_admission'] == true
                                                        ? 'Emergency admission formalities completed successfully!'
                                                        : 'Admission record created and bed allocated successfully!',
                                                    atTop: true,
                                                  );
                                                  if (mounted) _fetchRequests();
                                                } catch (e) {
                                                  setBtn(() => isSubmitting = false);
                                                  final cleanErr = _getFriendlyAdmissionErrorMessage(e);
                                                  setD(() => dialogError = cleanErr);
                                                  AppNotification.showError(
                                                    ctx,
                                                    cleanErr,
                                                    atTop: true,
                                                  );
                                                }
                                              },
                                        icon: isSubmitting
                                            ? const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child: CircularProgressIndicator(
                                                    strokeWidth: 2, color: Colors.white))
                                            : const Icon(Icons.check_outlined,
                                                size: 16, color: Colors.white),
                                        label: Text(
                                          isSubmitting
                                              ? 'Processing...'
                                              : (isDirectEmergency
                                                  ? 'Complete Formalities'
                                                  : 'Confirm & Create Record'),
                                          style: const TextStyle(color: Colors.white),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.primaryColor,
                                          minimumSize: const Size(0, 44),
                                          shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(label,
                style: const TextStyle(
                    color: AppTheme.textSecondaryColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: AppTheme.textPrimaryColor)),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      counterText: '',
      prefixIcon: Icon(icon, size: 18, color: AppTheme.iconColor),
      filled: true,
      fillColor: AppTheme.backgroundColor,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppTheme.primaryColor),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  Widget _buildBedAvailabilityTab(bool isMobile) {
    final Map<String, List<Map<String, dynamic>>> groupedBeds = {};
    final wardOrder = ['General', 'Semi-Private', 'Private', 'ICU', 'Recovery Room'];

    for (var ward in wardOrder) {
      groupedBeds[ward] = [];
    }

    for (var bed in _beds) {
      final ward = bed['ward_type'] ?? 'Other';
      groupedBeds.putIfAbsent(ward, () => []).add(bed);
    }

    groupedBeds.removeWhere((key, value) => value.isEmpty);

    return ListView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      children: groupedBeds.entries.map((entry) {
        final wardName = entry.key;
        final wardBeds = entry.value;

        final totalBeds = wardBeds.length;
        final availableBeds = wardBeds
            .where((b) => b['status'] == 'Available')
            .length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12, top: 16),
              child: Row(
                children: [
                  Icon(
                    wardName == 'ICU' ? Icons.local_hospital : Icons.king_bed,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$wardName Ward',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$availableBeds / $totalBeds Available',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.6,
              ),
              itemCount: wardBeds.length,
              itemBuilder: (context, index) {
                final bed = wardBeds[index];
                final bool isAvail = bed['status'] == 'Available';
                final Color cardColor = isAvail
                    ? const Color(0xFFE8F5E9)
                    : const Color(0xFFFFEBEE);
                final Color borderColor = isAvail
                    ? const Color(0xFF81C784)
                    : const Color(0xFFE57373);
                final Color textColor = isAvail
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFFC62828);

                return Container(
                  decoration: BoxDecoration(
                    color: cardColor,
                    border: Border.all(color: borderColor, width: 1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            bed['bed_number'],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                          Icon(
                            Icons.king_bed_outlined,
                            color: textColor.withOpacity(0.7),
                            size: 16,
                          ),
                        ],
                      ),
                      Text(
                        isAvail ? 'Available' : 'Occupied',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            const Divider(),
          ],
        );
      }).toList(),
    );
  }
}
