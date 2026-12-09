part of 'ot_management.dart';

extension _OtManagementTail on _OTManagementScreenState {
  List<Widget> _buildRemainingStep7NotesFields(OtCase otCase) {
    return [
                  TextFormField(
                    controller: _outcomeController,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    maxLines: 2,
                    maxLength: 100,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
                      LengthLimitingTextInputFormatter(100),
                    ],
                    validator: (val) => _validateClinicalNotesText(val, 'Surgical outcome'),
                    decoration: AppTheme.standardInputDecoration(
                      label: 'Surgical Outcome',
                      prefixIcon: Icons.assignment_turned_in_outlined,
                      suffixIcon: _buildFieldVoiceSuffix(
                        _outcomeController,
                        'Surgical Outcome',
                        maxLength: 100,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _postOpInstController,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    maxLines: 2,
                    maxLength: 100,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
                      LengthLimitingTextInputFormatter(100),
                    ],
                    validator: (val) => _validateClinicalNotesText(val, 'Post-operative instructions'),
                    decoration: AppTheme.standardInputDecoration(
                      label: 'Post-Operative Instructions',
                      prefixIcon: Icons.medical_information_outlined,
                      suffixIcon: _buildFieldVoiceSuffix(
                        _postOpInstController,
                        'Post-Operative Instructions',
                        maxLength: 100,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _followUpController,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    maxLength: 100,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
                      LengthLimitingTextInputFormatter(100),
                    ],
                    validator: (val) => _validateClinicalNotesText(val, 'Follow-up recommendations'),
                    decoration: AppTheme.standardInputDecoration(
                      label: 'Follow-Up Recommendations',
                      prefixIcon: Icons.calendar_today_outlined,
                      suffixIcon: _buildFieldVoiceSuffix(
                        _followUpController,
                        'Follow-Up Recommendations',
                        maxLength: 100,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => _savePostOpNotes(otCase),
                    icon: const Icon(Icons.save),
                    label: const Text('Save Post-Op Notes'),
                    style: AppTheme.secondaryButton,
                  ),
    ];
  }

  List<Widget> _buildStep7TransferSection(OtCase otCase) {
    return [
            const Divider(height: 32),

            Form(
              key: _transferFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Transfer to Recovery Room / ICU / Ward:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 12),
                  CustomDropdownSearch(
                    label: 'Transfer Destination',
                    hint: 'Select transfer destination',
                    value: _selectedTransferDest.isNotEmpty ? _selectedTransferDest : null,
                    dropdownItems: const ['Recovery Room', 'ICU', 'Ward'],
                    requiredMark: true,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Transfer Destination is required';
                      }
                      return null;
                    },
                    onChanged: (val) {
                      _rebuildState(() {
                        _selectedTransferDest = val ?? '';
                        _transferDetailsController.clear();
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      final String currentBed = _transferDetailsController.text.trim();
                      final List<String> availableBedNumbers = [];

                      for (final b in _beds) {
                        final bedNum = (b['bed_number'] ?? '').toString().trim();
                        if (bedNum.isEmpty) continue;
                        final status = (b['status'] ?? '').toString().trim().toLowerCase();
                        final isAvailable =
                            status == 'available' ||
                            status == 'vacant' ||
                            status == 'unoccupied';

                        if (isAvailable &&
                            _bedMatchesTransferDestination(b, _selectedTransferDest) &&
                            !availableBedNumbers.contains(bedNum)) {
                          availableBedNumbers.add(bedNum);
                        }
                      }

                      if (currentBed.isNotEmpty && !availableBedNumbers.contains(currentBed)) {
                        final existingBed = _firstWhereOrNull(
                          _beds,
                          (b) => (b['bed_number'] ?? '').toString().trim().toLowerCase() == currentBed.toLowerCase(),
                        );
                        final bool ownedByThisCase =
                            otCase.status == 'Post-Op Monitoring' &&
                            (otCase.transferDetails ?? '').trim().toLowerCase() ==
                                currentBed.toLowerCase();
                        final bool bedIsAvailable = existingBed == null ||
                            (existingBed['status'] ?? '').toString().trim().toLowerCase() == 'available' ||
                            ownedByThisCase;
                        bool validForCurrentDest = false;
                        if (bedIsAvailable) {
                          if (existingBed != null) {
                            validForCurrentDest = _bedMatchesTransferDestination(existingBed, _selectedTransferDest);
                          } else {
                            validForCurrentDest = _bedMatchesTransferDestination(
                              {'bed_number': currentBed, 'ward_type': ''},
                              _selectedTransferDest,
                            );
                          }
                        }
                        if (validForCurrentDest) {
                          availableBedNumbers.add(currentBed);
                        }
                      }
                      availableBedNumbers.sort((a, b) => a.compareTo(b));

                      final selectedVal = availableBedNumbers.contains(currentBed) ? currentBed : null;
                      final hasDest = _selectedTransferDest.trim().isNotEmpty;

                      return CustomDropdownSearch(
                        key: ValueKey('transfer_bed_${_selectedTransferDest}_${availableBedNumbers.join(",")}'),
                        label: 'Transfer Details (Bed Number)',
                        hint: hasDest ? 'Select bed number' : 'Select Transfer Destination first',
                        emptyMessage: hasDest
                            ? 'No available $_selectedTransferDest beds'
                            : 'Select Transfer Destination first',
                        isEnabled: hasDest,
                        value: selectedVal,
                        dropdownItems: availableBedNumbers,
                        requiredMark: true,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Bed Number is required';
                          }
                          return null;
                        },
                        onChanged: (val) {
                          _rebuildState(() {
                            _transferDetailsController.text = val ?? '';
                          });
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nursingHandoverController,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    maxLines: 2,
                    maxLength: 100,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
                      LengthLimitingTextInputFormatter(100),
                    ],
                    decoration: AppTheme.standardInputDecoration(
                      label: 'Nursing Handover Notes',
                      prefixIcon: Icons.note_alt_outlined,
                      suffixIcon: _buildFieldVoiceSuffix(
                        _nursingHandoverController,
                        'Nursing Handover Notes',
                        maxLength: 100,
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Nursing Handover Notes are required';
                      }
                      return _validateClinicalNotesText(
                        val,
                        'Nursing handover notes',
                        required: true,
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () => _proceedToPacuRecovery(otCase),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Complete Step 7 & Proceed to Post-Op Monitoring (Step 8)'),
                    style: AppTheme.successButton,
                  ),
                ],
              ),
            ),
    ];
  }

  Widget _buildStep8MonitoringSection(OtCase otCase) {
      final pacData = parseAnaesthesiaNotes(otCase.anaesthesiaNotes);
      final isPacuCleared = pacData['pacuCleared'] == true;
      final pacuClearedAt = (pacData['pacuClearedAt'] ?? '').toString().trim();
      final pacuClearedBy = (pacData['pacuClearedBy'] ?? '').toString().trim();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            if (isPacuCleared) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.verified_outlined, size: 18, color: Colors.green.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Transfer Approved${pacuClearedAt.isNotEmpty ? " ($pacuClearedAt)" : ""}${pacuClearedBy.isNotEmpty ? " by $pacuClearedBy" : ""}',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.green.shade900),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.teal.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.teal.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Post-Op Clinical Monitoring:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.teal)),
                  const SizedBox(height: 12),
                  if (widget.isMobile) ...[
                    CustomDropdownSearch(
                      label: 'Consciousness Level',
                      hint: 'Select Consciousness Level',
                      value: _selectedConsciousness,
                      dropdownItems: const [
                        'Fully Awake',
                        'Arousable to Voice',
                        'Arousable to Pain',
                        'Unresponsive',
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          _rebuildState(() => _selectedConsciousness = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    CustomDropdownSearch(
                      label: 'Pain Score (0-10)',
                      hint: 'Select Pain Score',
                      value: _selectedPainScore,
                      dropdownMap: {
                        for (int i = 0; i <= 10; i++)
                          '$i':
                              'Score $i${i == 0 ? " (No Pain)" : (i == 10 ? " (Worst Pain)" : "")}',
                      },
                      onChanged: (val) {
                        if (val != null) {
                          _rebuildState(() => _selectedPainScore = val);
                        }
                      },
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: CustomDropdownSearch(
                            label: 'Consciousness Level',
                            hint: 'Select Consciousness Level',
                            value: _selectedConsciousness,
                            dropdownItems: const [
                              'Fully Awake',
                              'Arousable to Voice',
                              'Arousable to Pain',
                              'Unresponsive',
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                _rebuildState(() => _selectedConsciousness = val);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: CustomDropdownSearch(
                            label: 'Pain Score (0-10)',
                            hint: 'Select Pain Score',
                            value: _selectedPainScore,
                            dropdownMap: {
                              for (int i = 0; i <= 10; i++)
                                '$i':
                                    'Score $i${i == 0 ? " (No Pain)" : (i == 10 ? " (Worst Pain)" : "")}',
                            },
                            onChanged: (val) {
                              if (val != null) {
                                _rebuildState(() => _selectedPainScore = val);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Form(
                    key: _pacuMonitoringFormKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: _pacuObservationsController,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          maxLines: 2,
                          maxLength: 100,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s:.,/%()\-°]')),
                            LengthLimitingTextInputFormatter(100),
                          ],
                          validator: (val) => _validateVitalsSummary(val, required: false),
                          decoration: AppTheme.standardInputDecoration(
                            label: 'PACU Recovery Vitals / Observations',
                            prefixIcon: Icons.monitor_heart_outlined,
                            hintText: 'e.g. BP 120/80, HR 80, SpO2 98% on room air',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _anaesthesiaNotesController,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          maxLines: 2,
                          maxLength: 100,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
                            LengthLimitingTextInputFormatter(100),
                          ],
                          validator: _validatePacNotesText,
                          decoration: AppTheme.standardInputDecoration(
                            label: 'Post-Anesthesia Instructions',
                            prefixIcon: Icons.medical_information_outlined,
                            hintText: 'e.g. Keep NPO for 4 hours, monitor vitals q15m for 2h...',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (widget.isMobile) ...[
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _approvePacuTransfer(otCase),
                        icon: const Icon(Icons.thumb_up_alt_outlined),
                        label: const Text('Approve Transfer to Ward/ICU'),
                        style: AppTheme.primaryButton,
                      ),
                    ),
                  ] else ...[
                    ElevatedButton.icon(
                      onPressed: () => _approvePacuTransfer(otCase),
                      icon: const Icon(Icons.thumb_up_alt_outlined),
                      label: const Text('Approve Transfer to Ward/ICU'),
                      style: AppTheme.primaryButton,
                    ),
                  ],
                ],
              ),
            ),

            Form(
              key: _postOpNurseCareFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Post-Operative Recovery Vitals & Care:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textPrimaryColor),
                  ),
                  const SizedBox(height: 12),
                  // Separate Recovery Vitals (BP, Pulse, Temp, SpO2)
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 150,
                        child: TextFormField(
                          controller: _recoveryBpController,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          maxLength: VitalsValidator.combinedBpMaxLen,
                          inputFormatters: VitalsValidator.combinedBpFormatters,
                          validator: (val) => VitalsValidator.validateCombinedBp(val),
                          decoration: AppTheme.standardInputDecoration(
                            label: 'BP (mmHg)',
                            prefixIcon: Icons.speed,
                            hintText: '120/80',
                          ).copyWith(counterText: ''),
                        ),
                      ),
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 140,
                        child: TextFormField(
                          controller: _recoveryPulseController,
                          keyboardType: TextInputType.number,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          maxLength: VitalsValidator.pulseMaxLen,
                          inputFormatters: VitalsValidator.pulseFormatters,
                          validator: (val) => VitalsValidator.validatePulse(val),
                          decoration: AppTheme.standardInputDecoration(
                            label: 'Pulse (bpm)',
                            prefixIcon: Icons.favorite_border,
                            hintText: '76',
                          ).copyWith(counterText: ''),
                        ),
                      ),
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 140,
                        child: TextFormField(
                          controller: _recoveryTempController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          maxLength: VitalsValidator.tempMaxLen,
                          inputFormatters: VitalsValidator.tempFormatters,
                          validator: (val) => VitalsValidator.validateTemperature(val),
                          decoration: AppTheme.standardInputDecoration(
                            label: 'Temp (°F)',
                            prefixIcon: Icons.thermostat,
                            hintText: '98.6',
                          ).copyWith(counterText: ''),
                        ),
                      ),
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 140,
                        child: TextFormField(
                          controller: _recoverySpo2Controller,
                          keyboardType: TextInputType.number,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          maxLength: VitalsValidator.spo2MaxLen,
                          inputFormatters: VitalsValidator.spo2Formatters,
                          validator: (val) => VitalsValidator.validateSpo2(val),
                          decoration: AppTheme.standardInputDecoration(
                            label: 'SpO2 (%)',
                            prefixIcon: Icons.air,
                            hintText: '99',
                          ).copyWith(counterText: ''),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Medication & Fluid Administration:',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppTheme.textSecondaryColor),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      // Medication Name (CustomDropdownSearch)
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 280,
                        child: CustomDropdownSearch(
                          label: 'Medication Given',
                          hint: 'Select or enter medication',
                          dropdownItems: const [
                            'Paracetamol',
                            'Ondansetron',
                            'Tramadol',
                            'Normal Saline (0.9% NaCl)',
                            'Cefazolin',
                            'Fentanyl',
                            'Morphine',
                            'Diclofenac',
                            'Pantoprazole',
                          ],
                          value: _recoveryMedNameController.text.isNotEmpty
                              ? _recoveryMedNameController.text
                              : null,
                          allowFreeText: true,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          onChanged: (val) {
                            _rebuildState(() {
                              _recoveryMedNameController.text = val ?? '';
                            });
                          },
                        ),
                      ),
                      // Separate Dosage field (CustomDropdownSearch for pixel-perfect alignment)
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 180,
                        child: CustomDropdownSearch(
                          label: 'Dosage',
                          hint: 'Select or enter dosage',
                          dropdownItems: const [
                            '1g',
                            '500mg',
                            '4mg',
                            '8mg',
                            '50mg',
                            '100mg',
                            '50mcg',
                            '100ml',
                            '500ml',
                          ],
                          value: _recoveryDosageController.text.isNotEmpty
                              ? _recoveryDosageController.text
                              : null,
                          allowFreeText: true,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          onChanged: (val) {
                            _rebuildState(() {
                              _recoveryDosageController.text = val ?? '';
                            });
                          },
                        ),
                      ),
                      // Timing Selection (Morning, Evening, Night)
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 275,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Medication Timing',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                color: AppTheme.isDark(context)
                                    ? AppTheme.darkTextPrimaryColor
                                    : Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              height: 52,
                              alignment: Alignment.centerLeft,
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: ['Morning', 'Evening', 'Night'].map((timing) {
                                  final isSel = _selectedMedTiming == timing;
                                  return ChoiceChip(
                                    label: Text(
                                      timing,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                        color: isSel ? Colors.white : AppTheme.textPrimaryColor,
                                      ),
                                    ),
                                    selected: isSel,
                                    selectedColor: AppTheme.primaryColor,
                                    backgroundColor: const Color(0xFFF1F5F9),
                                    onSelected: (val) {
                                      if (val) {
                                        _rebuildState(() {
                                          _selectedMedTiming = timing;
                                        });
                                      }
                                    },
                                    visualDensity: VisualDensity.compact,
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Separate Notes field
                  TextFormField(
                    controller: _recoveryNotesController,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    maxLines: 2,
                    maxLength: 250,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
                      LengthLimitingTextInputFormatter(250),
                    ],
                    decoration: AppTheme.standardInputDecoration(
                      label: 'Recovery Notes & Nursing Remarks',
                      prefixIcon: Icons.notes_outlined,
                      hintText: 'e.g. Patient responding well after surgery, vitals stable',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          if (_postOpNurseCareFormKey.validateAndScroll()) {
                            _addNurseCareLog(otCase);
                          } else {
                            AppNotification.showError(
                              context,
                              'Cannot record log: Please correct the invalid fields in Post-Operative Recovery Vitals & Care.',
                              atTop: true,
                            );
                          }
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Record Vitals & Med Admin Log'),
                        style: AppTheme.primaryButton,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 28),

            Form(
              key: _postOpDoctorNoteFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Add Daily Progress Notes:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _doctorProgressController,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    maxLines: 2,
                    maxLength: 250,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
                      LengthLimitingTextInputFormatter(250),
                    ],
                    validator: (val) => _validateClinicalNotesText(val, 'Doctor progress note'),
                    decoration: AppTheme.standardInputDecoration(
                      label: 'Doctor Daily Progress Note & Treatment Plan',
                      prefixIcon: Icons.note_add_outlined,
                      hintText: 'Patient recovering well. Continue monitoring.',
                    ),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        const Text('Quick Notes: ', style: TextStyle(fontSize: 11, color: AppTheme.textMutedColor, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 4),
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('Patient stable & oriented', style: TextStyle(fontSize: 10.5)),
                          onPressed: () {
                            _rebuildState(() {
                              _doctorProgressController.text = 'Patient conscious, oriented, and vitals stable.';
                            });
                          },
                        ),
                        const SizedBox(width: 4),
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('Vitals within normal limits', style: TextStyle(fontSize: 10.5)),
                          onPressed: () {
                            _rebuildState(() {
                              _doctorProgressController.text = 'Vitals within normal limits. Wound dressing clean & dry.';
                            });
                          },
                        ),
                        const SizedBox(width: 4),
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('Pain well controlled', style: TextStyle(fontSize: 10.5)),
                          onPressed: () {
                            _rebuildState(() {
                              _doctorProgressController.text = 'Pain well controlled. Continue current IV analgesics.';
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      if (_postOpDoctorNoteFormKey.validateAndScroll()) {
                        _addDoctorProgressNote(otCase);
                      } else {
                        AppNotification.showError(
                          context,
                          'Cannot save note: Please enter valid clinical progress notes.',
                          atTop: true,
                        );
                      }
                    },
                    icon: const Icon(Icons.note_add),
                    label: const Text('Add Progress Note'),
                    style: AppTheme.secondaryButton,
                  ),
                ],
              ),
            ),

          // Step 8 Completion & Case Closure (Step 9) - Accessible to clinical surgical team
          const Divider(height: 32),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'Complete Step 8 & Close Surgical Case',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.green),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Once post-operative recovery monitoring is satisfactory and documentation is complete, approve case closure to archive this surgery, finalize clinical records, and mark the OT Room available.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                ),
                const SizedBox(height: 16),
                _buildPendingClosurePanel(
                  otCase,
                  _collectIncompleteClosureRequirements(otCase),
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _closeCase(otCase),
                      icon: const Icon(Icons.archive),
                      label: const Text('Approve OT Closure & Finish Case (Step 9)'),
                      style: AppTheme.logoRedButton,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
  }

  List<AuditLog> _getCompleteChronologicalLogs(OtCase otCase) {
    final List<AuditLog> chronological = [];

    // 1. Preserve every real saved audit log with its actual actor, role, and local timestamp.
    for (final rawLog in otCase.auditLogs) {
      final cleanActor = rawLog.actorName.trim().isNotEmpty &&
              rawLog.actorName.trim() != 'System Staff'
          ? rawLog.actorName.trim()
          : 'Staff';
      final cleanRole = rawLog.role.trim().isNotEmpty ? rawLog.role.trim() : 'Staff';
      chronological.add(AuditLog(
        actorName: cleanActor,
        role: cleanRole,
        timestamp: rawLog.timestamp.toLocal(),
        action: rawLog.action,
      ));
    }

    // 2. Include any completed WHO checklist stages whose action isn't already in auditLogs,
    //    using their real stored completed_by, completed_role, and completed_at timestamp.
    final who = otCase.whoChecklist;
    final whoStageDefs = <MapEntry<String, String>>[
      const MapEntry('sign_in', 'Stage 1: Sign-In'),
      const MapEntry('time_out', 'Stage 2: Time-Out'),
      const MapEntry('sign_out', 'Stage 3: Sign-Out'),
    ];
    for (final stageDef in whoStageDefs) {
      final stageData = who[stageDef.key];
      if (stageData is Map && stageData['is_completed'] == true) {
        final alreadyLogged = chronological.any(
          (l) => l.action.toLowerCase().contains(stageDef.value.toLowerCase()),
        );
        if (!alreadyLogged) {
          final rawBy = (stageData['completed_by'] ?? '').toString().trim();
          final rawRole = (stageData['completed_role'] ?? '').toString().trim();
          final rawAt = stageData['completed_at']?.toString();
          final parsedAt = rawAt != null ? DateTime.tryParse(rawAt)?.toLocal() : null;
          chronological.add(AuditLog(
            actorName: rawBy.isNotEmpty ? rawBy : 'Staff',
            role: rawRole.isNotEmpty ? rawRole : 'Staff',
            timestamp: parsedAt ??
                (otCase.scheduledStartTime ?? otCase.surgeryDateTime ?? DateTime.now()).toLocal(),
            action:
                'WHO Safety [${stageDef.value}] - Status: Completed & Verified by ${rawBy.isNotEmpty ? rawBy : 'Staff'}',
          ));
        }
      }
    }

    // 3. Fallback for legacy cases that have no audit_logs saved at all: only emit real stored milestones.
    if (chronological.isEmpty) {
      if (otCase.pacClearedAt != null) {
        final pacActor = (otCase.pacClearedBy ?? '').trim().isNotEmpty
            ? otCase.pacClearedBy!.trim()
            : 'Staff';
        chronological.add(AuditLog(
          actorName: pacActor,
          role: 'Staff',
          timestamp: otCase.pacClearedAt!.toLocal(),
          action:
              'PAC Clearance Verified: Status [${otCase.pacStatus.isNotEmpty ? otCase.pacStatus : 'Cleared'}] by $pacActor.',
        ));
      }
      if (otCase.surgeryStartTime != null) {
        chronological.add(AuditLog(
          actorName: 'Staff',
          role: 'Staff',
          timestamp: otCase.surgeryStartTime!.toLocal(),
          action: 'Started Surgery Procedure.',
        ));
      }
      if (otCase.surgeryEndTime != null) {
        chronological.add(AuditLog(
          actorName: 'Staff',
          role: 'Staff',
          timestamp: otCase.surgeryEndTime!.toLocal(),
          action: 'Surgery Completed.',
        ));
      }
    }

    // 4. Sort strictly by real timestamp (ascending 1 -> N, or latest first N -> 1).
    chronological.sort((a, b) => _auditTrailAscending
        ? a.timestamp.compareTo(b.timestamp)
        : b.timestamp.compareTo(a.timestamp));

    return chronological;
  }

  // Tabs for right panel (Redesigned with vertical timelines and card layouts)
  Widget _buildAuditTrailTab(OtCase otCase) {
    final logs = _getCompleteChronologicalLogs(otCase);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header with sorting toggle and count
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.history_toggle_off, color: AppTheme.primaryColor, size: 20),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Audit Trail & Workflow History (${logs.length} events)',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.textPrimaryColor),
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  _rebuildState(() {
                    _auditTrailAscending = !_auditTrailAscending;
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _auditTrailAscending ? Icons.arrow_downward : Icons.arrow_upward,
                        size: 14,
                        color: AppTheme.primaryColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _auditTrailAscending ? 'Chronological (1 → N)' : 'Latest First (N → 1)',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Expanded(
            child: logs.isEmpty
                ? const Center(child: Text('No audit logs recorded for this case.'))
                : ListView.builder(
                    itemCount: logs.length,
                    itemBuilder: (context, idx) {
                      final log = logs[idx];
                      final isLast = idx == logs.length - 1;
                      final stepNum = _auditTrailAscending ? (idx + 1) : (logs.length - idx);

                      IconData stepIcon = Icons.task_alt;
                      Color stepColor = AppTheme.primaryColor;
                      final actLower = log.action.toLowerCase();
                      if (actLower.contains('who safety')) {
                        stepIcon = Icons.verified_user_outlined;
                        stepColor = const Color(0xFF0284C7);
                      } else if (actLower.contains('pac') || actLower.contains('anaesthesia')) {
                        stepIcon = Icons.medical_services_outlined;
                        stepColor = const Color(0xFF059669);
                      } else if (actLower.contains('consumable') || actLower.contains('implant')) {
                        stepIcon = Icons.inventory_2_outlined;
                        stepColor = const Color(0xFF7C3AED);
                      } else if (actLower.contains('closed') || actLower.contains('completed')) {
                        stepIcon = Icons.check_circle_outline;
                        stepColor = const Color(0xFF16A34A);
                      } else if (actLower.contains('incision') || actLower.contains('procedure')) {
                        stepIcon = Icons.content_cut_outlined;
                        stepColor = const Color(0xFFDC2626);
                      } else if (actLower.contains('transfer') || actLower.contains('handover')) {
                        stepIcon = Icons.local_shipping_outlined;
                        stepColor = const Color(0xFFD97706);
                      }

                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Timeline nodes and connected line
                            Column(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: stepColor.withOpacity(0.12),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: stepColor, width: 1.5),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$stepNum',
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: stepColor),
                                    ),
                                  ),
                                ),
                                if (!isLast)
                                  Expanded(
                                    child: Container(
                                      width: 2,
                                      color: Colors.grey.shade300,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 14),
                            // Content details
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 16.0),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.02),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(stepIcon, size: 15, color: stepColor),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              log.action,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.textPrimaryColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.person_outline, size: 12, color: Color(0xFF64748B)),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  'User: ${log.actorName} (${log.role})',
                                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                                                ),
                                              ),
                                            ],
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.schedule, size: 12, color: Color(0xFF64748B)),
                                              const SizedBox(width: 4),
                                              Text(
                                                DateFormat('dd/MM/yyyy • hh:mm a')
                                                    .format(log.timestamp.toLocal()),
                                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaseHistoryTab(OtCase otCase) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHistorySection('Surgery Booking', [
            'Procedure: ${otCase.surgeryType ?? "Not scheduled"}',
            'Priority: ${otCase.priority ?? "N/A"}',
            'Surgeon: ${otCase.surgeon ?? "N/A"}',
            'Time: ${otCase.surgeryDateTime != null ? DateFormat('dd/MM/yyyy hh:mm a').format(otCase.surgeryDateTime!) : "N/A"}',
          ]),
          if (otCase.preOpBp != null)
            _buildHistorySection('Pre-Operative Vitals', [
              'BP: ${otCase.preOpBp}',
              'Pulse: ${otCase.preOpPulse} bpm',
              'Temp: ${otCase.preOpTemp} °F',
              'SpO2: ${otCase.preOpSpo2}%',
            ]),
          if (otCase.anaesthesiaType != null)
            _buildHistorySection('Anesthesia Assessment & Clearance', [
              'Anesthesia Type: ${otCase.anaesthesiaType}',
              'ASA Grade: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['asaGrade'] ?? "N/A"}',
              'Risk Level: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['riskLevel'] ?? "N/A"}',
              'Fasting Verified: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['fastingVerified'] == true ? "Yes" : "No"}',
              'Consent Verified: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['consentVerified'] == true ? "Yes" : "No"}',
              'Instructions Reviewed: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['instructionsReviewed'] == true ? "Yes" : "No"}',
              'Meds & Equipment Ready: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['medsEquipmentReady'] == true ? "Yes" : "No"}',
              if (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['anesthesiaStartTime'] != null && (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['anesthesiaStartTime'] as String).isNotEmpty)
                'Anesthesia Start Time: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['anesthesiaStartTime']}',
              if (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['anesthesiaEndTime'] != null && (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['anesthesiaEndTime'] as String).isNotEmpty)
                'Anesthesia End Time: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['anesthesiaEndTime']}',
              if (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['consciousnessLevel'] != null)
                'PACU Consciousness Level: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['consciousnessLevel']}',
              if (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['painScore'] != null)
                'PACU Pain Score: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['painScore']}/10',
              if (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['observations'] != null && (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['observations'] as String).isNotEmpty)
                'PACU Observations: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['observations']}',
              if (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['postAnesthesiaInstructions'] != null && (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['postAnesthesiaInstructions'] as String).isNotEmpty)
                'Post-Anesthesia Instructions: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['postAnesthesiaInstructions']}',
              if (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['userNotes'] != null && (parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['userNotes'] as String).isNotEmpty)
                'Assessment Notes: ${parseAnaesthesiaNotes(otCase.anaesthesiaNotes)['userNotes']}',
            ]),
          if (otCase.procedureDetails != null)
            _buildHistorySection('Intra-Operative Notes', [
              'Procedure Done: ${otCase.procedureDetails}',
              'Findings: ${otCase.surgicalFindings}',
              'Complications: ${otCase.complications ?? "None"}',
            ]),
          if (otCase.intraOpLogs.isNotEmpty)
            _buildHistorySection('Intra-Op Monitoring Logs', 
              otCase.intraOpLogs.map((l) => 'Time: ${DateFormat('hh:mm a').format(l.timestamp)} \u2022 BP: ${l.bp} \u2022 HR: ${l.pulse} \u2022 SpO2: ${l.spo2}%').toList()
            ),
          if (otCase.operationSummary != null)
            _buildHistorySection('Post-Operative Surgeon Notes', [
              'Summary: ${otCase.operationSummary}',
              'Outcome: ${otCase.outcome}',
              'Post-Op Care Inst: ${otCase.postOpInstructions}',
            ]),
          if (otCase.nurseCareVitalsLogs.isNotEmpty)
            _buildHistorySection('Recovery Vitals Log', otCase.nurseCareVitalsLogs),
          if (otCase.nurseMedicationsAdministered.isNotEmpty)
            _buildHistorySection('Meds Administered Log', otCase.nurseMedicationsAdministered),
          if (otCase.doctorProgressNotes.isNotEmpty)
            _buildHistorySection('Doctor Progress Notes', otCase.doctorProgressNotes),
        ],
      ),
    );
  }

  Widget _buildHistorySection(String title, List<String> lines) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bookmark_outline, size: 16, color: AppTheme.primaryColor),
              const SizedBox(width: 6),
              Text(
                title, 
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.primaryColor)
              ),
            ],
          ),
          const SizedBox(height: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: lines.map((l) {
              if (l.contains(':')) {
                final parts = l.split(':');
                final key = parts[0].trim();
                final val = parts.sublist(1).join(':').trim();
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(fontSize: 12, color: AppTheme.textPrimaryColor, fontFamily: AppTheme.fontFamily),
                      children: [
                        TextSpan(text: '$key: ', style: const TextStyle(fontWeight: FontWeight.bold)),
                        TextSpan(text: val),
                      ],
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.0),
                child: Text(l, style: const TextStyle(fontSize: 12, color: AppTheme.textPrimaryColor)),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    final hasStar = text.endsWith('*');
    final cleanText = hasStar ? text.substring(0, text.length - 1).trim() : text;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: cleanText,
              style: TextStyle(
                fontFamily: 'Manrope',
                color: Colors.grey.shade700,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (hasStar)
              const TextSpan(
                text: ' *',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );
  }

  InputDecoration _noLabelDecoration({required String hintText, IconData? prefixIcon, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hintText,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 20) : null,
      suffixIcon: suffixIcon,
      counterText: '',
      filled: true,
      fillColor: const Color(0xFFF1F5F9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.red, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.red, width: 1.4),
      ),
      errorStyle: const TextStyle(
        color: Colors.red,
        fontSize: 11,
        fontFamily: 'Inter',
        fontWeight: FontWeight.w500,
      ),
    );
  }

  // ── VIEW 3: SCHEDULE NEW SURGERY REQUEST (Step 1) ─────────────────

  Widget _buildRequestView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: AppTheme.cardDecoration,
      child: Form(
        key: _requestFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Create Operation Theatre Surgery Request',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.primaryColor),
            ),
            const Text(
              'Enter surgery request details for scheduling and pre-op preparation.',
              style: TextStyle(color: AppTheme.textMutedColor, fontSize: 12),
            ),
            const Divider(height: 24),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Flex(
                  direction: widget.isMobile ? Axis.vertical : Axis.horizontal,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left Column: Patient demographics
                    widget.isMobile
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: _buildDemographicsChildren(),
                          )
                        : Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: _buildDemographicsChildren(),
                            ),
                          ),
                    if (!widget.isMobile) const SizedBox(width: 24) else const SizedBox(height: 24),
                    // Right Column: Surgery details
                    widget.isMobile
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: _buildSurgeryDetailsChildren(),
                          )
                        : Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: _buildSurgeryDetailsChildren(),
                            ),
                          ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDemographicsChildren() {
    return [
      const Text('Patient Demographics:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.primaryColor)),
      const SizedBox(height: 16),
      if (_isLoadingPatients)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Loading patients from database...', style: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor)),
            ],
          ),
        )
      else ...[
        CustomDropdownSearch(
          label: 'Select Patient from DB (Auto-populates fields)',
          requiredMark: true,
          hint: 'Select Patient',
          value: _selectedPatientId,
          dropdownMap: {
            for (var p in _patients)
              p.id.toString(): '${p.name} (${p.patientId ?? "ID: ${p.id}"})'
          },
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return 'Please select a patient from the database';
            }
            return null;
          },
          onChanged: (val) {
            if (val != null) {
              final p = _patients.firstWhere((p) => p.id.toString() == val);
              _rebuildState(() {
                _selectedPatientId = val;
                _selectedPatientDisplayId = p.patientId ?? 'PT-${p.id}';
                _patientNameController.text = p.name;
                _ageController.text = p.age.toString();
                
                // Normalize Gender
                final gen = p.gender.trim();
                if (gen.toLowerCase().startsWith('m')) {
                  _selectedGender = 'Male';
                } else if (gen.toLowerCase().startsWith('f')) {
                  _selectedGender = 'Female';
                } else {
                  _selectedGender = 'Other';
                }

                // Normalize Blood Group
                final bg = p.bloodGroup.trim();
                final allowedBloodGroups = ['O+', 'A+', 'B+', 'AB+', 'O-', 'A-', 'B-', 'AB-'];
                if (allowedBloodGroups.contains(bg)) {
                  _selectedBloodGroup = bg;
                } else {
                  _selectedBloodGroup = 'O+';
                }
              });
            }
          },
        ),
        const SizedBox(height: 16),
      ],
      _buildFieldLabel('Patient Full Name *'),
      TextFormField(
        controller: _patientNameController,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z ]')),
          LengthLimitingTextInputFormatter(30),
        ],
        decoration: _noLabelDecoration(hintText: 'enter patient name'),
        validator: (val) {
          if (val == null || val.trim().isEmpty) return 'Please enter patient name';
          final trimmed = val.trim();
          if (trimmed.length < 3) return 'Name must be at least 3 characters';
          if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(trimmed)) return 'Name should only contain letters';
          return null;
        },
      ),
      const SizedBox(height: 16),
      if (widget.isMobile) ...[
        _buildFieldLabel('Age *'),
        TextFormField(
          controller: _ageController,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          decoration: _noLabelDecoration(hintText: 'enter age'),
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Please enter age';
            final age = int.tryParse(val.trim());
            if (age == null || age <= 0) return 'Please enter a valid age (1-125)';
            if (age > 125) return 'Age cannot exceed 125';
            return null;
          },
        ),
        const SizedBox(height: 16),
        CustomDropdownSearch(
          label: 'Gender',
          hint: 'Select Gender',
          value: _selectedGender,
          dropdownItems: const ['Male', 'Female', 'Other'],
          onChanged: (val) {
            if (val != null) _rebuildState(() => _selectedGender = val);
          },
        ),
        const SizedBox(height: 16),
        CustomDropdownSearch(
          label: 'Blood Group',
          hint: 'Select Blood Group',
          value: _selectedBloodGroup,
          dropdownItems: const [
            'A+',
            'A-',
            'B+',
            'B-',
            'O+',
            'O-',
            'AB+',
            'AB-',
            'A1+',
            'A1-',
            'A2+',
            'A2-',
            'A1B+',
            'A1B-',
            'A2B+',
            'A2B-',
            'Bombay (Oh)',
            'INRA',
            'Rh-null',
          ],
          onChanged: (val) {
            if (val != null) _rebuildState(() => _selectedBloodGroup = val);
          },
        ),
      ] else ...[
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFieldLabel('Age *'),
                  TextFormField(
                    controller: _ageController,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    decoration: _noLabelDecoration(hintText: 'enter age'),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'Please enter age';
                      final age = int.tryParse(val.trim());
                      if (age == null || age <= 0) return 'Please enter a valid age (1-125)';
                      if (age > 125) return 'Age cannot exceed 125';
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomDropdownSearch(
                label: 'Gender',
                hint: 'Select Gender',
                value: _selectedGender,
                dropdownItems: const ['Male', 'Female', 'Other'],
                onChanged: (val) {
                  if (val != null) _rebuildState(() => _selectedGender = val);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomDropdownSearch(
                label: 'Blood Group',
                hint: 'Select Blood Group',
                value: _selectedBloodGroup,
                dropdownItems: const [
                  'A+',
                  'A-',
                  'B+',
                  'B-',
                  'O+',
                  'O-',
                  'AB+',
                  'AB-',
                  'A1+',
                  'A1-',
                  'A2+',
                  'A2-',
                  'A1B+',
                  'A1B-',
                  'A2B+',
                  'A2B-',
                  'Bombay (Oh)',
                  'INRA',
                  'Rh-null',
                ],
                onChanged: (val) {
                  if (val != null) _rebuildState(() => _selectedBloodGroup = val);
                },
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      _buildFieldLabel('Diagnosis Details *'),
      TextFormField(
        controller: _diagnosisController,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
          LengthLimitingTextInputFormatter(250),
        ],
        decoration: _noLabelDecoration(hintText: 'enter diagnosis'),
        validator: (val) => _validateClinicalNotesText(val, 'Diagnosis details'),
      ),
      ..._buildSchedulingParametersChildren(),
    ];
  }

  List<Widget> _buildSchedulingParametersChildren() {
    final allRooms = _availableOtRooms;
    final now = DateTime.now();
    final isSelectedDateToday = _selectedDate.year == now.year &&
                                _selectedDate.month == now.month &&
                                _selectedDate.day == now.day;
    final occupiedRooms = _getOccupiedRoomsForSlot(
      date: _selectedDate,
      startTime: _slotStartTime,
      endTime: _slotEndTime,
    );

    return [
      const SizedBox(height: 24),
      const Text('Scheduling & Room Assignment:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.primaryColor)),
      const SizedBox(height: 16),
      
      // OT Room
      CustomDropdownSearch(
        label: 'OT Room',
        requiredMark: true,
        hint: 'Select OT Room',
        value: (_selectedOtRoom != null && allRooms.contains(_selectedOtRoom) && !occupiedRooms.contains(_selectedOtRoom))
            ? _selectedOtRoom
            : null,
        dropdownMap: {
          for (var room in allRooms)
            room: () {
              final ac = _getActiveSurgeryCase(room);
              if (ac != null && (isSelectedDateToday || occupiedRooms.contains(room))) {
                return '$room (In Surgery - Occupied)';
              }
              return occupiedRooms.contains(room) ? '$room (Occupied)' : '$room (Available)';
            }()
        },
        disabledKeys: occupiedRooms,
        disabledItemMessage: 'This OT room currently has a patient undergoing surgery (or is booked for an overlapping surgery) and cannot be selected. Please choose an available room.',
        validator: (val) {
          if (val == null || val.trim().isEmpty) {
            return 'Please select an OT Room';
          }
          if (occupiedRooms.contains(val)) {
            final ac = _getActiveSurgeryCase(val);
            if (ac != null && (isSelectedDateToday || !_selectedDate.isAfter(DateTime.now()))) {
              return '$val currently has a patient undergoing surgery (${ac.patientName} - ${ac.status}). The same OT room cannot be assigned while surgery is in progress.';
            }
            return '$val is already booked for an overlapping surgery. The same OT room cannot be assigned to overlapping surgeries.';
          }
          return null;
        },
        onChanged: (val) {
          if (val != null) {
            _rebuildState(() => _selectedOtRoom = val);
          }
        },
      ),
      if (occupiedRooms.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 13, color: Colors.orange.shade700),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Unavailable during this slot: ${occupiedRooms.map((r) {
                    final ac = _getActiveSurgeryCase(r);
                    if (ac != null && (isSelectedDateToday || !_selectedDate.isAfter(DateTime.now()))) {
                      return '$r (In Surgery: ${ac.patientName})';
                    }
                    return '$r (Occupied)';
                  }).join(', ')}',
                  style: TextStyle(fontSize: 11, color: Colors.orange.shade700, height: 1.25),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 16),

      // Time Slot
      const Text('Surgery Time Slot', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textPrimaryColor)),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: _slotStartTime,
                  helpText: 'Select Surgery Start Time',
                );
                if (picked != null) {
                  if (_isPastDateTime(_selectedDate, picked)) {
                    AppNotification.showError(
                      context,
                      'Cannot select past time (${_formatTimeOfDay(picked)}) on today\'s date. Please select a current or future time.',
                      atTop: true,
                    );
                    return;
                  }
                  final sMin = picked.hour * 60 + picked.minute;
                  if (_slotEndTime != null) {
                    final eMin = _slotEndTime!.hour * 60 + _slotEndTime!.minute;
                    if (eMin <= sMin) {
                      AppNotification.showError(
                        context,
                        'Surgery End Time (${_formatTimeOfDay(_slotEndTime!)}) is now earlier than or equal to Start Time (${_formatTimeOfDay(picked)}). Please adjust End Time.',
                        atTop: true,
                      );
                    }
                  }
                  _rebuildState(() {
                    _slotStartTime = picked;
                    _selectedTime = picked;
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.borderColor),
                  borderRadius: BorderRadius.circular(10),
                  color: Colors.white,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.play_circle_outline, size: 18, color: AppTheme.primaryColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Start Time', style: TextStyle(fontSize: 10, color: AppTheme.textSecondaryColor)),
                          Text(
                            _formatTimeOfDay(_slotStartTime),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textPrimaryColor),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: _slotEndTime ?? TimeOfDay(hour: (_slotStartTime.hour + 2) % 24, minute: _slotStartTime.minute),
                  helpText: 'Select Surgery End Time (Optional)',
                );
                if (picked != null) {
                  if (_isPastDateTime(_selectedDate, picked)) {
                    AppNotification.showError(
                      context,
                      'Cannot select past end time (${_formatTimeOfDay(picked)}) on today\'s date. Please select a future time.',
                      atTop: true,
                    );
                    return;
                  }
                  final sMin = _slotStartTime.hour * 60 + _slotStartTime.minute;
                  final eMin = picked.hour * 60 + picked.minute;
                  if (eMin <= sMin) {
                    AppNotification.showError(
                      context,
                      'Surgery End Time (${_formatTimeOfDay(picked)}) cannot be earlier than or equal to Start Time (${_formatTimeOfDay(_slotStartTime)}).',
                      atTop: true,
                    );
                  }
                  _rebuildState(() => _slotEndTime = picked);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.borderColor),
                  borderRadius: BorderRadius.circular(10),
                  color: Colors.white,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stop_circle, size: 18, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('End Time (Optional)', style: TextStyle(fontSize: 10, color: AppTheme.textSecondaryColor)),
                          Text(
                            _slotEndTime != null ? _formatTimeOfDay(_slotEndTime!) : 'Not Set (Optional)',
                            style: TextStyle(
                              fontWeight: _slotEndTime != null ? FontWeight.bold : FontWeight.normal,
                              fontSize: 13,
                              color: _slotEndTime != null ? AppTheme.textPrimaryColor : Colors.grey.shade500,
                              fontStyle: _slotEndTime != null ? FontStyle.normal : FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_slotEndTime != null)
                      InkWell(
                        onTap: () => _rebuildState(() => _slotEndTime = null),
                        child: const Padding(
                          padding: EdgeInsets.all(4.0),
                          child: Icon(Icons.cancel_outlined, size: 16, color: Colors.grey),
                        ),
                      )
                    else
                      Icon(Icons.edit_outlined, size: 14, color: Colors.grey.shade400),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      if (_slotEndTime != null &&
          ((_slotEndTime!.hour * 60 + _slotEndTime!.minute) <=
          (_slotStartTime.hour * 60 + _slotStartTime.minute))) ...[
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.red.shade200),
          ),
          child: const Row(
            children: [
              Icon(Icons.error_outline, size: 14, color: Colors.red),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Surgery End Time must be later than Start Time',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.red,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),

      // Nurse Assignment
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Assign Nurse Team', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textPrimaryColor)),
          if (_selectedNurseNames.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${_selectedNurseNames.length} selected',
                style: const TextStyle(fontSize: 10, color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      if (_nurses.isEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: AppTheme.textSecondaryColor),
              SizedBox(width: 8),
              Expanded(
                child: Text('No nurses found in database.', style: TextStyle(color: AppTheme.textSecondaryColor, fontSize: 12.5)),
              ),
            ],
          ),
        )
      else
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 180),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppTheme.borderColor),
              borderRadius: BorderRadius.circular(10),
              color: Colors.white,
            ),
            child: SingleChildScrollView(
              child: Column(
                children: _nurses.map((nurse) {
                  final isSelected = _selectedNurseNames.contains(nurse.fullname);
                  return InkWell(
                    onTap: () {
                      _rebuildState(() {
                        _nurseTeamTouched = true;
                        if (isSelected) {
                          _selectedNurseNames.remove(nurse.fullname);
                        } else {
                          _selectedNurseNames.add(nurse.fullname);
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? AppTheme.primaryLight.withOpacity(0.5) : Colors.transparent,
                        border: Border(
                          bottom: BorderSide(color: Colors.grey.shade100),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: isSelected ? AppTheme.primaryColor : Colors.grey.shade200,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: isSelected
                                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                                  : Text(
                                      nurse.fullname.isNotEmpty ? nurse.fullname[0].toUpperCase() : 'N',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppTheme.textSecondaryColor),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  nurse.fullname,
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 12,
                                    color: isSelected ? AppTheme.primaryColor : AppTheme.textPrimaryColor,
                                  ),
                                ),
                                if (nurse.staffUniqueId != null &&
                                    nurse.staffUniqueId!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    nurse.staffUniqueId!,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        if (_nurseTeamTouched && _selectedNurseNames.isEmpty) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: const Row(
              children: [
                Icon(Icons.error_outline, size: 14, color: Colors.red),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Please assign at least one nurse to the team',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.red,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
    ];
  }

  List<Widget> _buildSurgeryDetailsChildren() {
    return [
      const Text('Surgery & Administrative Details:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.primaryColor)),
      const SizedBox(height: 16),
      if (widget.isMobile) ...[
        CustomDropdownSearch(
          label: 'Surgery Type',
          hint: 'Select Surgery Type',
          requiredMark: true,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          value: _selectedSurgeryType,
          dropdownItems: const [
            'Laparoscopic Cholecystectomy',
            'Appendectomy',
            'Hernioplasty (Mesh Repair)',
            'Total Knee Replacement',
            'CABG (Heart Bypass)',
            'Cataract Surgery',
          ],
          validator: (val) => (val == null || val.trim().isEmpty)
              ? 'Please select a Surgery Type'
              : null,
          onChanged: (val) {
            _rebuildState(() => _selectedSurgeryType = val);
          },
        ),
        const SizedBox(height: 16),
        CustomDropdownSearch(
          label: 'Priority / Urgency',
          hint: 'Select Priority / Urgency',
          value: _selectedPriority,
          dropdownItems: const ['Elective', 'Emergency'],
          onChanged: (val) {
            if (val != null) _rebuildState(() => _selectedPriority = val);
          },
        ),
      ] else ...[
        Row(
          children: [
            Expanded(
              child: CustomDropdownSearch(
                label: 'Surgery Type',
                hint: 'Select Surgery Type',
                requiredMark: true,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                value: _selectedSurgeryType,
                dropdownItems: const [
                  'Laparoscopic Cholecystectomy',
                  'Appendectomy',
                  'Hernioplasty (Mesh Repair)',
                  'Total Knee Replacement',
                  'CABG (Heart Bypass)',
                  'Cataract Surgery',
                ],
                validator: (val) => (val == null || val.trim().isEmpty)
                    ? 'Please select a Surgery Type'
                    : null,
                onChanged: (val) {
                  _rebuildState(() => _selectedSurgeryType = val);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomDropdownSearch(
                label: 'Priority / Urgency',
                hint: 'Select Priority / Urgency',
                value: _selectedPriority,
                dropdownItems: const ['Elective', 'Emergency'],
                onChanged: (val) {
                  if (val != null) _rebuildState(() => _selectedPriority = val);
                },
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      if (widget.isMobile) ...[
        Material(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            title: const Text('Surgery Date', style: TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
            subtitle: Text(DateFormat('dd/MM/yyyy').format(_selectedDate), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            trailing: const Icon(Icons.calendar_today, color: AppTheme.primaryColor, size: 18),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) {
                _rebuildState(() {
                  _selectedDate = picked;
                  if (_isPastDateTime(picked, _slotStartTime)) {
                    final now = DateTime.now();
                    final nextHour = TimeOfDay(hour: (now.hour + 1) % 24, minute: 0);
                    _slotStartTime = nextHour;
                    _selectedTime = nextHour;
                    if (_slotEndTime != null) {
                      _slotEndTime = TimeOfDay(hour: (nextHour.hour + 2) % 24, minute: 0);
                    }
                  }
                });
              }
            },
          ),
        ),
        const SizedBox(height: 16),
        Material(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            title: const Text('Suggested Time', style: TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
            subtitle: Text(_selectedTime.format(context), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            trailing: const Icon(Icons.access_time, color: AppTheme.primaryColor, size: 18),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: _selectedTime,
              );
              if (picked != null) {
                if (_isPastDateTime(_selectedDate, picked)) {
                  AppNotification.showError(
                    context,
                    'Cannot select past time (${_formatTimeOfDay(picked)}) on today\'s date. Please select a current or future time.',
                    atTop: true,
                  );
                  return;
                }
                _rebuildState(() {
                  _selectedTime = picked;
                  _slotStartTime = picked;
                });
              }
            },
          ),
        ),
      ] else ...[
        Row(
          children: [
            Expanded(
              child: Material(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  title: const Text('Surgery Date', style: TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
                  subtitle: Text(DateFormat('dd/MM/yyyy').format(_selectedDate), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  trailing: const Icon(Icons.calendar_today, color: AppTheme.primaryColor, size: 18),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      _rebuildState(() {
                        _selectedDate = picked;
                        if (_isPastDateTime(picked, _slotStartTime)) {
                          final now = DateTime.now();
                          final nextHour = TimeOfDay(hour: (now.hour + 1) % 24, minute: 0);
                          _slotStartTime = nextHour;
                          _selectedTime = nextHour;
                          if (_slotEndTime != null) {
                            _slotEndTime = TimeOfDay(hour: (nextHour.hour + 2) % 24, minute: 0);
                          }
                        }
                      });
                    }
                  },
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Material(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  title: const Text('Suggested Time', style: TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
                  subtitle: Text(_selectedTime.format(context), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  trailing: const Icon(Icons.access_time, color: AppTheme.primaryColor, size: 18),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _selectedTime,
                    );
                    if (picked != null) {
                      if (_isPastDateTime(_selectedDate, picked)) {
                        AppNotification.showError(
                          context,
                          'Cannot select past time (${_formatTimeOfDay(picked)}) on today\'s date. Please select a current or future time.',
                          atTop: true,
                        );
                        return;
                      }
                      _rebuildState(() {
                        _selectedTime = picked;
                        _slotStartTime = picked;
                      });
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      if (widget.isMobile) ...[
        // 1. Lead Surgeon
        _isLoadingDoctors
            ? const Padding(padding: EdgeInsets.all(8.0), child: CircularProgressIndicator())
            : CustomDropdownSearch(
                label: 'Lead Surgeon',
                requiredMark: true,
                hint: 'Select Lead Surgeon',
                value: _surgeonController.text.isNotEmpty ? _surgeonController.text : null,
                dropdownMap: {
                  for (var d in _doctors)
                    d.fullname: d.staffUniqueId != null && d.staffUniqueId!.isNotEmpty
                        ? '${d.fullname} (${d.staffUniqueId})'
                        : d.fullname
                },
                onChanged: (val) {
                  if (val != null) _rebuildState(() => _surgeonController.text = val);
                },
                validator: (val) => val == null || val.trim().isEmpty ? 'Please select lead surgeon' : null,
              ),
        const SizedBox(height: 14),

        // 2. Assistant Surgeon
        _isLoadingDoctors
            ? const SizedBox.shrink()
            : CustomDropdownSearch(
                label: 'Assistant Surgeon',
                hint: 'Select Assistant Surgeon (Optional)',
                value: _assistantSurgeonController.text.isNotEmpty ? _assistantSurgeonController.text : null,
                dropdownMap: {
                  for (var d in _doctors)
                    d.fullname: d.staffUniqueId != null && d.staffUniqueId!.isNotEmpty
                        ? '${d.fullname} (${d.staffUniqueId})'
                        : d.fullname
                },
                onChanged: (val) {
                  _rebuildState(() => _assistantSurgeonController.text = val ?? '');
                },
              ),
        const SizedBox(height: 14),

        // 3. Anaesthetist
        _isLoadingAnaesthetists
            ? const Padding(padding: EdgeInsets.all(8.0), child: CircularProgressIndicator())
            : CustomDropdownSearch(
                label: 'Anaesthetist',
                requiredMark: true,
                hint: 'Select Anaesthetist',
                value: _anaesthetistController.text.isNotEmpty ? _anaesthetistController.text : null,
                dropdownMap: {
                  for (var d in _anaesthetists)
                    d.fullname: d.staffUniqueId != null && d.staffUniqueId!.isNotEmpty
                        ? '${d.fullname} (${d.staffUniqueId})'
                        : d.fullname
                },
                onChanged: (val) {
                  if (val != null) _rebuildState(() => _anaesthetistController.text = val);
                },
                validator: (val) => val == null || val.trim().isEmpty ? 'Please select anaesthetist' : null,
              ),
        const SizedBox(height: 14),

        // 4. Scrub Nurse
        CustomDropdownSearch(
          label: 'Scrub Nurse',
          hint: 'Select Scrub Nurse',
          value: _scrubNurseController.text.isNotEmpty ? _scrubNurseController.text : null,
          dropdownMap: {
            for (var n in _nurses)
              n.fullname: n.staffUniqueId != null && n.staffUniqueId!.isNotEmpty
                  ? '${n.fullname} (${n.staffUniqueId})'
                  : n.fullname
          },
          onChanged: (val) {
            _rebuildState(() => _scrubNurseController.text = val ?? '');
          },
        ),
        const SizedBox(height: 14),

        // 5. Circulating Nurse
        CustomDropdownSearch(
          label: 'Circulating Nurse',
          hint: 'Select Circulating Nurse',
          value: _circulatingNurseController.text.isNotEmpty ? _circulatingNurseController.text : null,
          dropdownMap: {
            for (var n in _nurses)
              n.fullname: n.staffUniqueId != null && n.staffUniqueId!.isNotEmpty
                  ? '${n.fullname} (${n.staffUniqueId})'
                  : n.fullname
          },
          onChanged: (val) {
            _rebuildState(() => _circulatingNurseController.text = val ?? '');
          },
        ),
      ] else ...[
        // Desktop Grid
        Row(
          children: [
            Expanded(
              child: _isLoadingDoctors
                  ? const Padding(padding: EdgeInsets.all(8.0), child: CircularProgressIndicator())
                  : CustomDropdownSearch(
                      label: 'Lead Surgeon',
                      requiredMark: true,
                      hint: 'Select Lead Surgeon',
                      value: _surgeonController.text.isNotEmpty ? _surgeonController.text : null,
                      dropdownMap: {
                        for (var d in _doctors)
                          d.fullname: d.staffUniqueId != null && d.staffUniqueId!.isNotEmpty
                              ? '${d.fullname} (${d.staffUniqueId})'
                              : d.fullname
                      },
                      onChanged: (val) {
                        if (val != null) _rebuildState(() => _surgeonController.text = val);
                      },
                      validator: (val) => val == null || val.trim().isEmpty ? 'Please select lead surgeon' : null,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _isLoadingDoctors
                  ? const SizedBox.shrink()
                  : CustomDropdownSearch(
                      label: 'Assistant Surgeon',
                      hint: 'Select Assistant Surgeon (Optional)',
                      value: _assistantSurgeonController.text.isNotEmpty ? _assistantSurgeonController.text : null,
                      dropdownMap: {
                        for (var d in _doctors)
                          d.fullname: d.staffUniqueId != null && d.staffUniqueId!.isNotEmpty
                              ? '${d.fullname} (${d.staffUniqueId})'
                              : d.fullname
                      },
                      onChanged: (val) {
                        _rebuildState(() => _assistantSurgeonController.text = val ?? '');
                      },
                    ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _isLoadingAnaesthetists
                  ? const Padding(padding: EdgeInsets.all(8.0), child: CircularProgressIndicator())
                  : CustomDropdownSearch(
                      label: 'Anaesthetist',
                      requiredMark: true,
                      hint: 'Select Anaesthetist',
                      value: _anaesthetistController.text.isNotEmpty ? _anaesthetistController.text : null,
                      dropdownMap: {
                        for (var d in _anaesthetists)
                          d.fullname: d.staffUniqueId != null && d.staffUniqueId!.isNotEmpty
                              ? '${d.fullname} (${d.staffUniqueId})'
                              : d.fullname
                      },
                      onChanged: (val) {
                        if (val != null) _rebuildState(() => _anaesthetistController.text = val);
                      },
                      validator: (val) => val == null || val.trim().isEmpty ? 'Please select anaesthetist' : null,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomDropdownSearch(
                label: 'Scrub Nurse',
                hint: 'Select Scrub Nurse',
                value: _scrubNurseController.text.isNotEmpty ? _scrubNurseController.text : null,
                dropdownMap: {
                  for (var n in _nurses)
                    n.fullname: n.staffUniqueId != null && n.staffUniqueId!.isNotEmpty
                        ? '${n.fullname} (${n.staffUniqueId})'
                        : n.fullname
                },
                onChanged: (val) {
                  _rebuildState(() => _scrubNurseController.text = val ?? '');
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: CustomDropdownSearch(
                label: 'Circulating Nurse',
                hint: 'Select Circulating Nurse',
                value: _circulatingNurseController.text.isNotEmpty ? _circulatingNurseController.text : null,
                dropdownMap: {
                  for (var n in _nurses)
                    n.fullname: n.staffUniqueId != null && n.staffUniqueId!.isNotEmpty
                        ? '${n.fullname} (${n.staffUniqueId})'
                        : n.fullname
                },
                onChanged: (val) {
                  _rebuildState(() => _circulatingNurseController.text = val ?? '');
                },
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ],
      const SizedBox(height: 16),
      _buildFieldLabel('Remarks / Special Instructions'),
      TextFormField(
        controller: _remarksController,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        maxLines: 2,
        maxLength: 100,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,/()\-+%:;!?]')),
          LengthLimitingTextInputFormatter(100),
        ],
        validator: (val) => _validateClinicalNotesText(
          val,
          'Remarks',
          required: false,
        ),
        decoration: _noLabelDecoration(hintText: 'enter remarks'),
      ),
      const SizedBox(height: 24),
      widget.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton.icon(
                  onPressed: _saveSurgeryRequest,
                  icon: const Icon(Icons.save),
                  label: const Text('Schedule Surgery & Open Case File'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.dangerColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _cancelSurgeryRequest,
                  style: AppTheme.cancelButton,
                  child: const Text('Cancel'),
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: _cancelSurgeryRequest,
                  style: AppTheme.cancelButton,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _saveSurgeryRequest,
                  icon: const Icon(Icons.save),
                  label: const Text('Schedule Surgery & Open Case File'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.dangerColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(180, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            ),
    ];
  }
}

class OtDictationDialog extends StatefulWidget {
  final String? initialSection;
  const OtDictationDialog({Key? key, this.initialSection}) : super(key: key);

  @override
  State<OtDictationDialog> createState() => _OtDictationDialogState();
}

class _OtDictationDialogState extends State<OtDictationDialog> {
  bool _isListening = false;
  bool _speechEnabled = false;
  final TextEditingController _textController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;
  double _soundLevel = 0.0;
  String _baseText = '';
  Timer? _webSpeechTimer;

  Map<String, dynamic>? _parsedResult;
  Map<String, bool> _selectedFields = {};

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  @override
  void dispose() {
    LiveSpeechService().stopListening();
    _webSpeechTimer?.cancel();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    final enabled = await LiveSpeechService().initialize();
    if (mounted) {
      setState(() {
        _speechEnabled = enabled;
      });
    }
  }

  void _startListening() async {
    _baseText = _textController.text.trim();
    setState(() {
      _isListening = true;
      _errorMessage = null;
      _soundLevel = 0.0;
    });

    final success = await LiveSpeechService().startListening(
      onResult: (liveWords) {
        if (mounted) {
          final spoken = liveWords.trim();
          final combined = _baseText.isEmpty
              ? spoken
              : (spoken.isEmpty ? _baseText : '$_baseText $spoken');
          setState(() {
            _textController.value = TextEditingValue(
              text: combined,
              selection: TextSelection.collapsed(offset: combined.length),
            );
          });
        }
      },
      onSoundLevel: (level) {
        if (mounted) {
          setState(() {
            _soundLevel = level;
          });
        }
      },
      onStatus: (status) {
        if (status == 'notListening' || status == 'done') {
          if (mounted) {
            setState(() {
              _isListening = false;
              _soundLevel = 0.0;
            });
          }
        }
      },
      onError: (err) {
        if (mounted) {
          setState(() {
            _isListening = false;
            _soundLevel = 0.0;
            _errorMessage = "Speech recognition error: $err";
          });
        }
      },
    );

    if (!success && mounted) {
      setState(() {
        _isListening = false;
        _soundLevel = 0.0;
      });
    }
  }

  void _stopListening() async {
    await LiveSpeechService().stopListening();
    if (mounted) {
      setState(() {
        _isListening = false;
        _soundLevel = 0.0;
      });
    }
    if (_textController.text.trim().isNotEmpty) {
      _parseDictation();
    }
  }

  Future<void> _parseDictation() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _errorMessage = "Please enter or dictate some text first.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final otController = OtController();
      final result = await otController.parseDictation(
        text,
        targetSection: widget.initialSection,
      );
      
      final fieldsMap = result['fields'] as Map<String, dynamic>;
      final tempSelected = <String, bool>{};
      for (var key in fieldsMap.keys) {
        if (fieldsMap[key] != null) {
          tempSelected[key] = true;
        }
      }

      setState(() {
        _parsedResult = result;
        _selectedFields = tempSelected;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = "Failed to parse dictation: $e";
      });
    }
  }

  String _formatFieldName(String key) {
    return key
        .replaceAll('_', ' ')
        .split(' ')
        .map((str) => str.isNotEmpty ? '${str[0].toUpperCase()}${str.substring(1)}' : '')
        .join(' ');
  }

  String _getSectionDisplayName(String section) {
    switch (section) {
      case 'new_request':
        return 'Surgery Request details';
      case 'scheduling':
        return 'Surgery Scheduling details';
      case 'pre_op':
        return 'Pre-Op Vitals & Checklist';
      case 'anesthesia':
        return 'Anesthesia Assessment';
      case 'handover':
        return 'OT Handover notes';
      case 'surgery_procedure':
        return 'Surgery Procedure details';
      case 'post_op':
        return 'Post-Op Summary & Instructions';
      case 'transfer':
        return 'Ward/ICU Transfer details';
      case 'care_log':
        return 'Patient Care Logs';
      default:
        return section;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 600,
        constraints: const BoxConstraints(maxHeight: 700),
        padding: const EdgeInsets.all(24),
        child: _parsedResult == null ? _buildDictateView(theme) : _buildReviewView(theme),
      ),
    );
  }

  Widget _buildDictateView(ThemeData theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.mic, color: AppTheme.primaryColor, size: 24),
                const SizedBox(width: 8),
                const Text(
                  'Voice-to-Text Assistant',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                ModalHistoryHelper.skipNextHistoryBack();
                Navigator.pop(context);
              },
            )
          ],
        ),
        const SizedBox(height: 12),
        if (!_speechEnabled)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.orange.shade800, size: 20),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Voice dictation is unavailable on this device/browser (e.g. Simulator or permission restricted). You can still type or paste your dictated notes in the text box below to use the AI parser!',
                    style: TextStyle(fontSize: 12, color: Color(0xFF7C2D12), height: 1.3),
                  ),
                ),
              ],
            ),
          ),
        const Text(
          'Speak or type clinical details. Our AI will automatically categorize and extract fields to fill out the form.',
          style: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor),
        ),
        const SizedBox(height: 16),
        
        Center(
          child: Column(
            children: [
              GestureDetector(
                onTap: !_speechEnabled ? null : (_isListening ? _stopListening : _startListening),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 80,
                  width: 80,
                  decoration: BoxDecoration(
                    color: !_speechEnabled 
                        ? Colors.grey.shade100 
                        : (_isListening ? Colors.red.shade50 : AppTheme.primaryLight),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: !_speechEnabled 
                          ? Colors.grey.shade300 
                          : (_isListening ? Colors.red.shade400 : AppTheme.primaryColor.withOpacity(0.3)),
                      width: _isListening ? 3 + (_soundLevel * 2) : 2,
                    ),
                    boxShadow: _isListening
                        ? [
                            BoxShadow(
                              color: Colors.red.withOpacity(0.3),
                              blurRadius: 12 + (_soundLevel * 10),
                              spreadRadius: 2,
                            )
                          ]
                        : [],
                  ),
                  child: Icon(
                    !_speechEnabled
                        ? Icons.mic_off
                        : (_isListening ? Icons.stop : Icons.mic),
                    color: !_speechEnabled 
                        ? Colors.grey.shade400 
                        : (_isListening ? Colors.red : AppTheme.primaryColor),
                    size: 36,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                !_speechEnabled
                    ? 'Voice dictation unavailable'
                    : (_isListening ? 'Listening... tap to stop' : 'Tap microphone to dictate'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: !_speechEnabled 
                      ? Colors.grey.shade500 
                      : (_isListening ? Colors.red : AppTheme.textSecondaryColor),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _textController,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(16),
                hintText: widget.initialSection == 'post_op'
                    ? 'Or type/paste Step 7 notes here...\n\nExample: "Operation summary smooth recovery, Procedure performed Appendectomy, Outcome stable, Post-op instructions NPO 4 hours, Follow-up after 7 days, Transfer destination ICU, Nursing handover notes vitals stable."'
                    : 'Or type/paste Step 6 notes here...\n\nExample: "BP 120 over 80, HR 72, Temp 98.4, SpO2 99, Meds given Paracetamol, IV fluids Normal Saline, Blood products None, Instrument count 24, Procedure details Laparoscopic appendectomy, Surgical findings inflamed appendix, No complications."',
                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
              ),
              style: const TextStyle(fontSize: 14, color: AppTheme.textPrimaryColor),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.red, fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: () {
                ModalHistoryHelper.skipNextHistoryBack();
                Navigator.pop(context);
              },
              style: AppTheme.cancelButton,
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _parseDictation,
              icon: _isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.psychology),
              label: Text(_isLoading ? 'AI Extracting...' : 'AI Parse Dictation'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                minimumSize: const Size(160, 44),
              ),
            ),
          ],
        )
      ],
    );
  }

  Widget _buildReviewView(ThemeData theme) {
    final parsedSec = _parsedResult?['section']?.toString();
    final String section = (widget.initialSection == 'surgery_procedure' || widget.initialSection == 'post_op')
        ? widget.initialSection!
        : (parsedSec == 'post_op' ? 'post_op' : 'surgery_procedure');
    final fields = (_parsedResult?['fields'] as Map<String, dynamic>?) ?? {};
    final hasFields = fields.values.any((v) => v != null);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.fact_check_outlined, color: Colors.green, size: 24),
                SizedBox(width: 8),
                Text(
                  'Review Extracted Fields',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                ModalHistoryHelper.skipNextHistoryBack();
                Navigator.pop(context);
              },
            )
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.green.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.folder_shared_outlined, size: 16, color: Colors.green),
              const SizedBox(width: 8),
              Text(
                'Detected target: ${_getSectionDisplayName(section)}',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.green.shade900),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Select the fields you would like to automatically apply to the active form:',
          style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: !hasFields
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.info_outline, size: 48, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      const Text(
                        'No specific fields could be parsed.',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryColor),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Try rephrasing your dictation or adding more detail.',
                        style: TextStyle(fontSize: 12, color: AppTheme.textMutedColor),
                      ),
                    ],
                  ),
                )
              : ListView(
                  physics: const BouncingScrollPhysics(),
                  children: fields.entries.where((e) => e.value != null).map((e) {
                    final displayValue = e.value is bool
                        ? (e.value ? 'Yes / Done' : 'No / Pending')
                        : e.value.toString();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: const Color(0xFFF8FAFC),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: CheckboxListTile(
                          activeColor: AppTheme.primaryColor,
                          value: _selectedFields[e.key] ?? false,
                          title: Text(
                            _formatFieldName(e.key),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          subtitle: Text(
                            displayValue,
                            style: const TextStyle(color: AppTheme.textPrimaryColor, fontSize: 12.5),
                          ),
                          onChanged: (val) {
                            setState(() {
                              _selectedFields[e.key] = val ?? false;
                            });
                          },
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _parsedResult = null;
                });
              },
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Dictate'),
              style: TextButton.styleFrom(foregroundColor: AppTheme.primaryColor),
            ),
            Row(
              children: [
                OutlinedButton(
                  onPressed: () {
                    ModalHistoryHelper.skipNextHistoryBack();
                    Navigator.pop(context);
                  },
                  style: AppTheme.cancelButton,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () {
                    final appliedFields = <String, dynamic>{};
                    fields.forEach((k, v) {
                      if (_selectedFields[k] == true) {
                        appliedFields[k] = v;
                      }
                    });
                    ModalHistoryHelper.skipNextHistoryBack();
                    Navigator.pop(context, {
                      'section': section,
                      'fields': appliedFields,
                    });
                  },
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Apply Checked Fields'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    minimumSize: const Size(160, 44),
                  ),
                ),
              ],
            ),
          ],
        )
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CUSTOM ON-INPUT FORMATTERS FOR INTRA-OPERATIVE VITALS & CLINICAL FIELDS
// ─────────────────────────────────────────────────────────────────────────────

class _IntraOpBpInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    // Allow only digits and slash
    if (!RegExp(r'^[\d/]*$').hasMatch(text)) return oldValue;
    // Disallow leading slash
    if (text.startsWith('/')) return oldValue;
    // Disallow more than one slash
    if ('/'.allMatches(text).length > 1) return oldValue;
    final parts = text.split('/');
    // Max 3 digits for systolic
    if (parts[0].length > 3) return oldValue;
    // Max 3 digits for diastolic
    if (parts.length > 1 && parts[1].length > 3) return oldValue;
    return newValue;
  }
}

class _IntraOpPulseInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    if (!RegExp(r'^\d*$').hasMatch(text)) return oldValue;
    if (text.length > 3) return oldValue;
    return newValue;
  }
}

class _IntraOpTempInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    if (!RegExp(r'^[\d.]*$').hasMatch(text)) return oldValue;
    if (text.startsWith('.')) return oldValue;
    if ('.'.allMatches(text).length > 1) return oldValue;
    final parts = text.split('.');
    if (parts[0].length > 3) return oldValue;
    if (parts.length > 1 && parts[1].length > 2) return oldValue;
    return newValue;
  }
}

class _IntraOpSpo2InputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    if (!RegExp(r'^\d*$').hasMatch(text)) return oldValue;
    if (text.length > 3) return oldValue;
    final val = int.tryParse(text);
    if (val != null && val > 100) return oldValue;
    return newValue;
  }
}

class _IntraOpClinicalTextInputFormatter extends TextInputFormatter {
  final int maxChars;
  const _IntraOpClinicalTextInputFormatter({this.maxChars = 60});

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    // Disallow special characters like @, #, $, %, ^, &, *, !
    if (!RegExp(r'^[a-zA-Z0-9\s.,/\-+%()]*$').hasMatch(text)) return oldValue;
    if (text.length > maxChars) return oldValue;
    return newValue;
  }
}

class _IntraOpCountInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    if (!RegExp(r'^\d*$').hasMatch(text)) return oldValue;
    if (text.length > 5) return oldValue;
    return newValue;
  }
}
