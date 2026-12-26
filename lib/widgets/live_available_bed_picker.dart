import 'package:flutter/material.dart';
import '../services/bed_sync_service.dart';
import 'custom_dropdown_search.dart';

/// Shared real-time bed picker for IPD admission and allocation dialogs.
/// Automatically reflects live occupancy changes from other user sessions and
/// clears a selection if that bed is booked elsewhere while the dialog is open.
class LiveAvailableBedPicker extends StatefulWidget {
  final String label;
  final String? wardType;
  final String? selectedBedNumber;
  final List<Map<String, dynamic>> fallbackBeds;
  final bool useBedPrefix;
  final ValueChanged<String?> onChanged;
  final ValueChanged<String> onBedConflictCleared;
  final String? Function(String? value, List<String> availableBeds)? validator;

  const LiveAvailableBedPicker({
    Key? key,
    this.label = 'Available Beds',
    required this.wardType,
    required this.selectedBedNumber,
    required this.fallbackBeds,
    this.useBedPrefix = true,
    required this.onChanged,
    required this.onBedConflictCleared,
    this.validator,
  }) : super(key: key);

  @override
  State<LiveAvailableBedPicker> createState() => _LiveAvailableBedPickerState();
}

class _LiveAvailableBedPickerState extends State<LiveAvailableBedPicker> {
  String? _conflictBed;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Map<String, dynamic>>>(
      valueListenable: BedSyncService.instance.bedsNotifier,
      builder: (context, liveBeds, _) {
        final sourceBeds = liveBeds.isNotEmpty ? liveBeds : widget.fallbackBeds;
        final ward = widget.wardType?.trim();
        final bool hasWard = ward != null && ward.isNotEmpty;

        final List<String> availableBeds = !hasWard
            ? const []
            : sourceBeds
                .where(
                  (b) =>
                      (b['ward_type'] ?? '').toString().trim().toLowerCase() ==
                          ward.toLowerCase() &&
                      (b['status'] ?? '').toString().trim().toLowerCase() ==
                          'available',
                )
                .map((b) => b['bed_number'].toString())
                .toList();

        final current = widget.selectedBedNumber;
        final bool currentValid =
            current != null && availableBeds.contains(current);

        if (current != null && current.isNotEmpty && !currentValid && hasWard) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() => _conflictBed = current);
            widget.onBedConflictCleared(current);
          });
        }

        final String? effectiveValue = currentValid ? current : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.useBedPrefix)
              CustomDropdownSearch(
                key: ValueKey('live_bed_${ward ?? "none"}_${availableBeds.join(",")}'),
                label: widget.label,
                hint: !hasWard
                    ? 'Select ward first'
                    : (availableBeds.isEmpty
                        ? 'No beds available in the selected ward.'
                        : 'Select Bed'),
                value: effectiveValue,
                emptyMessage: !hasWard
                    ? 'Please select a ward first'
                    : 'No beds available in the selected ward.',
                dropdownMap: {
                  for (final b in availableBeds) b: 'Bed $b',
                },
                onChanged: (val) {
                  if (_conflictBed != null) {
                    setState(() => _conflictBed = null);
                  }
                  widget.onChanged(val);
                },
                validator: (val) {
                  if (widget.validator != null) {
                    return widget.validator!(val, availableBeds);
                  }
                  return null;
                },
              )
            else
              CustomDropdownSearch(
                key: ValueKey('live_bed_${ward ?? "none"}_${availableBeds.join(",")}'),
                label: widget.label,
                hint: (hasWard && availableBeds.isEmpty)
                    ? 'No beds available in the selected ward.'
                    : 'Select Available Bed',
                value: effectiveValue,
                emptyMessage: !hasWard
                    ? 'Please select a ward first'
                    : 'No beds available in the selected ward.',
                dropdownItems: availableBeds,
                onChanged: (val) {
                  if (_conflictBed != null) {
                    setState(() => _conflictBed = null);
                  }
                  widget.onChanged(val);
                },
                validator: (val) {
                  if (widget.validator != null) {
                    return widget.validator!(val, availableBeds);
                  }
                  return null;
                },
              ),
            if (_conflictBed != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, size: 16, color: Colors.red.shade700),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Bed $_conflictBed was just booked by another user. Please choose another available bed.',
                        style: TextStyle(
                          color: Colors.red.shade900,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (hasWard && availableBeds.isEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        size: 16, color: Colors.amber.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No beds available in the selected ward ($ward Ward). Please select another ward.',
                        style: TextStyle(
                          color: Colors.amber.shade900,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
