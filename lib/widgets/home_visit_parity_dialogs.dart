import 'package:flutter/material.dart';
import '../services/home_visit_service.dart';
import '../utils/app_theme.dart';
import '../utils/home_visit_i18n.dart';
import 'custom_dropdown_search.dart';

/// Reusable dialogs preserving 100% feature parity with the Classic
/// HomeVisitExecutionScreen inside the single-page Voice-First workflow.
class HomeVisitParityDialogs {
  static Widget _labeledField({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? hintText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimaryColor,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hintText ?? label,
            hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
        ),
      ],
    );
  }

  static void _disposeLater(List<TextEditingController> controllers) {
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      for (final c in controllers) {
        c.dispose();
      }
    });
  }

  static Future<bool> showDiscontinueDialog(
    BuildContext context, {
    required int visitId,
  }) async {
    final reasonCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String? selectedReason;
    String? reasonError;
    const reasons = [
      'Patient Recovered',
      'Patient Hospitalized',
      'Patient Relocated',
      'Family Requested Stop',
      'Doctor Advised Discontinue',
      'Other',
    ];

    final parentLocale = context.hvLocale;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Localizations.override(
        context: ctx,
        locale: parentLocale,
        child: StatefulBuilder(
          builder: (dCtx, setDState) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Row(
              children: [
                const Icon(Icons.do_not_disturb_on_outlined,
                    color: AppTheme.dangerColor),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    dCtx.hv('Stop Care Plan', 'பராமரிப்புத் திட்டத்தை நிறுத்து'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CustomDropdownSearch(
                    label: '',
                    hint: dCtx.hv('Discontinue Reason', 'நிறுத்துவதற்கான காரணம்'),
                    dropdownMap: {
                      for (final r in reasons) r: dCtx.hvDiscontinueReason(r),
                    },
                    value: selectedReason,
                    allowFreeText: false,
                    readOnly: true,
                    height: 48,
                    onChanged: (v) {
                      setDState(() {
                        selectedReason = (v != null && v.isNotEmpty) ? v : null;
                        reasonCtrl.text = selectedReason ?? '';
                        reasonError = null;
                      });
                    },
                  ),
                  if (reasonError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      reasonError!,
                      style: const TextStyle(
                        color: AppTheme.dangerColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _labeledField(
                    label: dCtx.hv('Notes / Remarks', 'குறிப்புகள்'),
                    controller: notesCtrl,
                    maxLines: 3,
                    hintText: dCtx.hv(
                      'Provide details for discontinuing care...',
                      'பராமரிப்பை நிறுத்துவதற்கான விவரங்களை உள்ளிடவும்...',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(dCtx.hv('Cancel', 'ரத்து செய்')),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.dangerColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (selectedReason == null || selectedReason!.trim().isEmpty) {
                    setDState(() {
                      reasonError = dCtx.hv(
                        'Please select a discontinuation reason',
                        'நிறுத்துவதற்கான காரணத்தைத் தேர்ந்தெடுக்கவும்',
                      );
                    });
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                child: Text(dCtx.hv('Stop Care Plan', 'திட்டத்தை நிறுத்து')),
              ),
            ],
          ),
        ),
      ),
    );

    bool ok = false;
    if (confirmed == true) {
      try {
        await HomeVisitService().cancelHomeVisit(
          visitId,
          reasonCtrl.text.trim(),
          notesCtrl.text.trim(),
        );
        ok = true;
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    }
    _disposeLater([reasonCtrl, notesCtrl]);
    return ok;
  }

  static Future<bool> showVitalsConfigDialog(BuildContext context) async {
    final startCtrl = TextEditingController(text: '07:00');
    final endCtrl = TextEditingController(text: '21:00');
    final intervalCtrl = TextEditingController(text: '240');

    final parentLocale = context.hvLocale;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => Localizations.override(
        context: ctx,
        locale: parentLocale,
        child: Builder(
          builder: (dCtx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Text(
              dCtx.hv('Vitals Schedule Configuration', 'உயிர் அறிகுறிகள் நேர அட்டவணை அமைப்பு'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _labeledField(
                  label: dCtx.hv('Window Start Time (HH:mm)', 'தொடக்க நேரம் (HH:mm)'),
                  controller: startCtrl,
                ),
                const SizedBox(height: 10),
                _labeledField(
                  label: dCtx.hv('Window End Time (HH:mm)', 'முடிவு நேரம் (HH:mm)'),
                  controller: endCtrl,
                ),
                const SizedBox(height: 10),
                _labeledField(
                  label: dCtx.hv('Interval (minutes)', 'இடைவெளி (நிமிடங்கள்)'),
                  controller: intervalCtrl,
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(dCtx.hv('Cancel', 'ரத்து செய்')),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(dCtx.hv('Save Schedule', 'அட்டவணையைச் சேமி')),
              ),
            ],
          ),
        ),
      ),
    );

    bool ok = false;
    if (saved == true) {
      try {
        await HomeVisitService().updateVitalsConfig(
          startCtrl.text.trim(),
          endCtrl.text.trim(),
          int.tryParse(intervalCtrl.text.trim()) ?? 240,
        );
        ok = true;
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    }
    _disposeLater([startCtrl, endCtrl, intervalCtrl]);
    return ok;
  }

  static Future<bool> showAddMedicineDialog(
    BuildContext context, {
    required int visitId,
    List<Map<String, dynamic>> medicineMasters = const [],
  }) async {
    final nameCtrl = TextEditingController();
    final dosageCtrl = TextEditingController();
    final freqCtrl = TextEditingController(text: '1-0-1');
    final durationCtrl = TextEditingController(text: '5 days');
    final qtyCtrl = TextEditingController(text: '1');
    final priceCtrl = TextEditingController(text: '0');
    String route = 'Oral';
    String medType = 'Regular';
    String? selectedMedKey;

    final stockLabelByKey = <String, String>{};
    final stockItemByKey = <String, Map<String, dynamic>>{};
    for (final m in medicineMasters) {
      final name = (m['name'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      final key = (m['id'] ?? name).toString();
      final unit = (m['unit'] ?? m['default_unit'] ?? 'tabs').toString();
      final inInv = m['in_inventory'] == true;
      final qty = m['stock_quantity'];
      final displayName = context.hvMedicine(name);
      final label = (inInv && qty != null)
          ? '$displayName (${context.hv('Stock', 'இருப்பு')}: $qty $unit)'
          : '$displayName ($unit)';
      stockLabelByKey[key] = label;
      stockItemByKey[key] = m;
    }

    final parentLocale = context.hvLocale;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => Localizations.override(
        context: ctx,
        locale: parentLocale,
        child: StatefulBuilder(
          builder: (dCtx, setDState) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Text(
              dCtx.hv('Add Medicine Manually', 'மருந்தை கைமுறையாகச் சேர்'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      dCtx.hv(
                        'Tablet / Medicine Name (In Stock) *',
                        'மாத்திரை / மருந்து பெயர் (இருப்பில் உள்ளது) *',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    CustomDropdownSearch(
                      label: '',
                      hint: dCtx.hv(
                        'Search or select tablet / medicine in stock...',
                        'இருப்பில் உள்ள மாத்திரை / மருந்தைத் தேடு அல்லது தேர்வு செய்...',
                      ),
                      dropdownMap: stockLabelByKey,
                      value: selectedMedKey,
                      allowFreeText: true,
                      height: 48,
                      emptyMessage: dCtx.hv(
                        'No matching tablet in stock — type custom name',
                        'பொருந்தும் மாத்திரை இல்லை — பெயரைத் தட்டச்சு செய்க',
                      ),
                      onChanged: (val) {
                        if (val == null || val.trim().isEmpty) {
                          setDState(() {
                            selectedMedKey = null;
                            nameCtrl.clear();
                          });
                          return;
                        }
                        final item = stockItemByKey[val];
                        setDState(() {
                          selectedMedKey = val;
                          if (item != null) {
                            final rawName = (item['name'] ?? '').toString().trim();
                            nameCtrl.text = rawName;
                            final strengthMatch = RegExp(
                              r'(\d+(?:\.\d+)?\s*(?:mg|mcg|g|ml|iu))',
                              caseSensitive: false,
                            ).firstMatch(rawName);
                            if (strengthMatch != null &&
                                dosageCtrl.text.trim().isEmpty) {
                              dosageCtrl.text = strengthMatch.group(1) ?? '';
                            }
                            final unitPrice = double.tryParse(
                                    '${item['unit_price'] ?? 0}') ??
                                0.0;
                            if (unitPrice > 0) {
                              priceCtrl.text = unitPrice.toStringAsFixed(2);
                            }
                          } else {
                            nameCtrl.text = val.trim();
                          }
                        });
                      },
                    ),
                    if (selectedMedKey != null &&
                        stockItemByKey[selectedMedKey] != null) ...[
                      const SizedBox(height: 6),
                      Builder(builder: (_) {
                        final m = stockItemByKey[selectedMedKey]!;
                        final inInv = m['in_inventory'] == true;
                        final qty = m['stock_quantity'];
                        final unit = (m['unit'] ?? 'tabs').toString();
                        final bg = inInv && (qty is num && qty > 0)
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFF0F9FF);
                        final fg = inInv && (qty is num && qty > 0)
                            ? const Color(0xFF166534)
                            : AppTheme.primaryColor;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            inInv
                                ? dCtx.hv(
                                    'In Stock: $qty $unit',
                                    'கையிருப்பு: $qty $unit',
                                  )
                                : dCtx.hv(
                                    'Catalog tablet ($unit) • ready to prescribe',
                                    'பட்டியல் மாத்திரை ($unit)',
                                  ),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: _labeledField(
                            label: dCtx.hv('Dosage (e.g. 500 mg)', 'அளவு (எ.கா. 500 mg)'),
                            controller: dosageCtrl,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dCtx.hv('Route', 'வழிமுறை'),
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimaryColor),
                              ),
                              const SizedBox(height: 4),
                              CustomDropdownSearch(
                                label: '',
                                hint: dCtx.hv('Route', 'வழிமுறை'),
                                dropdownMap: {
                                  for (final r in [
                                    'Oral',
                                    'IV',
                                    'IM',
                                    'SC',
                                    'Topical',
                                    'Inhaled',
                                  ])
                                    r: dCtx.hvRoute(r),
                                },
                                value: route,
                                allowFreeText: false,
                                readOnly: true,
                                height: 42,
                                onChanged: (v) =>
                                    setDState(() => route = v ?? route),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _labeledField(
                            label: dCtx.hv('Frequency (e.g. 1-0-1)', 'எண்ணிக்கை (எ.கா. 1-0-1)'),
                            controller: freqCtrl,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _labeledField(
                            label: dCtx.hv('Duration', 'கால அளவு'),
                            controller: durationCtrl,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _labeledField(
                            label: dCtx.hv('Qty', 'அளவு'),
                            controller: qtyCtrl,
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _labeledField(
                            label: dCtx.hv('Unit Price (₹)', 'விலை (₹)'),
                            controller: priceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    CustomDropdownSearch(
                      label: '',
                      hint: dCtx.hv('Type', 'வகை'),
                      dropdownMap: {
                        for (final t in ['Regular', 'SOS', 'PRN', 'Stat'])
                          t: dCtx.hvMedType(t),
                      },
                      value: medType,
                      allowFreeText: false,
                      readOnly: true,
                      height: 46,
                      onChanged: (v) =>
                          setDState(() => medType = v ?? medType),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(dCtx.hv('Cancel', 'ரத்து செய்')),
              ),
              ElevatedButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) return;
                  Navigator.of(ctx).pop(true);
                },
                child: Text(dCtx.hv('Add Medicine', 'மருந்தைச் சேர்')),
              ),
            ],
          ),
        ),
      ),
    );

    bool ok = false;
    if (saved == true) {
      try {
        await HomeVisitService().recordMedicine(visitId, {
          'medicine_name': nameCtrl.text.trim(),
          'dosage': dosageCtrl.text.trim(),
          'route': route,
          'frequency': freqCtrl.text.trim(),
          'duration': durationCtrl.text.trim(),
          'medicine_type': medType,
          'quantity': int.tryParse(qtyCtrl.text.trim()) ?? 1,
          'unit_price': double.tryParse(priceCtrl.text.trim()) ?? 0.0,
        });
        ok = true;
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    }
    _disposeLater([nameCtrl, dosageCtrl, freqCtrl, durationCtrl, qtyCtrl, priceCtrl]);
    return ok;
  }

  static Future<bool> showAddProcedureDialog(
    BuildContext context, {
    required int visitId,
    required List<Map<String, dynamic>> procedureMasters,
  }) async {
    int? selectedId;
    final nameCtrl = TextEditingController();
    final chargeCtrl = TextEditingController(text: '0');
    String frequency = 'Once Daily';
    int multiplier = 1;
    final daysCtrl = TextEditingController(text: '1');

    const freqMap = {
      'Once Daily': 1,
      'Twice Daily': 2,
      'Thrice Daily': 3,
      'Single Session': 1,
    };

    final parentLocale = context.hvLocale;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => Localizations.override(
        context: ctx,
        locale: parentLocale,
        child: StatefulBuilder(
          builder: (dCtx, setDState) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Text(
              dCtx.hv('Add Procedure', 'சிகிச்சையைச் சேர்'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (procedureMasters.isNotEmpty) ...[
                      CustomDropdownSearch(
                        label: '',
                        hint: dCtx.hv('Select from Master', 'பட்டியலிலிருந்து தேர்வு செய்'),
                        dropdownMap: {
                          for (final p in procedureMasters)
                            '${p['id']}':
                                '${dCtx.hvProcedure('${p['name'] ?? p['procedure_name']}')} (₹${p['procedure_charge'] ?? 0})',
                        },
                        value: selectedId?.toString(),
                        allowFreeText: false,
                        height: 48,
                        onChanged: (val) {
                          final v = int.tryParse(val ?? '');
                          if (v == null) return;
                          final m = procedureMasters
                              .firstWhere((p) => p['id'] == v, orElse: () => {});
                          setDState(() {
                            selectedId = v;
                            nameCtrl.text =
                                '${m['name'] ?? m['procedure_name'] ?? ''}';
                            chargeCtrl.text = '${m['procedure_charge'] ?? 0}';
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                    _labeledField(
                      label: dCtx.hv('Procedure Name *', 'சிகிச்சை பெயர் *'),
                      controller: nameCtrl,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _labeledField(
                            label: dCtx.hv('Charge (₹)', 'கட்டணம் (₹)'),
                            controller: chargeCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _labeledField(
                            label: dCtx.hv('Days', 'நாட்கள்'),
                            controller: daysCtrl,
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    CustomDropdownSearch(
                      label: '',
                      hint: dCtx.hv('Frequency', 'அடுக்குமுறை'),
                      dropdownMap: {
                        for (final f in freqMap.keys) f: dCtx.hvFrequency(f),
                      },
                      value: frequency,
                      allowFreeText: false,
                      readOnly: true,
                      height: 46,
                      onChanged: (v) {
                        if (v != null && freqMap.containsKey(v)) {
                          setDState(() {
                            frequency = v;
                            multiplier = freqMap[frequency] ?? 1;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(dCtx.hv('Cancel', 'ரத்து செய்')),
              ),
              ElevatedButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) return;
                  Navigator.of(ctx).pop(true);
                },
                child: Text(dCtx.hv('Add Procedure', 'சிகிச்சையைச் சேர்')),
              ),
            ],
          ),
        ),
      ),
    );

    bool ok = false;
    if (saved == true) {
      try {
        final charge = double.tryParse(chargeCtrl.text.trim()) ?? 0.0;
        final days = int.tryParse(daysCtrl.text.trim()) ?? 1;
        await HomeVisitService().recordProcedure(visitId, {
          if (selectedId != null) 'procedure_id': selectedId,
          'procedure_name': nameCtrl.text.trim(),
          'charge_per_procedure': charge,
          'frequency': frequency,
          'frequency_multiplier': multiplier,
          'duration_days': days,
          'total_procedure_charge': charge * multiplier * days,
        });
        ok = true;
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    }
    _disposeLater([nameCtrl, chargeCtrl, daysCtrl]);
    return ok;
  }
}
