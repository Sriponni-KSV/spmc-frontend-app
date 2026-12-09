import 'package:flutter/services.dart';

/// Shared vitals input formatters, length caps, and range validators used
/// uniformly across OPD, IPD, Home Visit, Consultation, and OT screens.
class VitalsValidator {
  VitalsValidator._();

  // Max lengths
  static const int sysMaxLen = 3; // 90 - 300 mmHg
  static const int diaMaxLen = 3; // 50 - 180 mmHg
  static const int combinedBpMaxLen = 7; // e.g. 120/80 or 200/120
  static const int tempMaxLen = 5; // e.g. 98.6 or 104.5
  static const int pulseMaxLen = 3; // 40 - 200 bpm
  static const int spo2MaxLen = 3; // 50 - 100 %
  static const int respMaxLen = 2; // 6 - 80 /min
  static const int sugarMaxLen = 6; // 30 - 600 mg/dL (supports decimals)
  static const int heightMaxLen = 6; // 30 - 300 cm (supports decimals)
  static const int weightMaxLen = 6; // 0.5 - 500 kg (supports decimals)
  static const int painMaxLen = 2; // 0 - 10

  // Range bounds
  static const int sysMin = 90;
  static const int sysMax = 300;
  static const int diaMin = 50;
  static const int diaMax = 180;
  static const double tempMin = 90.0;
  static const double tempMax = 115.0;
  static const int pulseMin = 40;
  static const int pulseMax = 200;
  static const int spo2Min = 50;
  static const int spo2Max = 100;
  static const int respMin = 6;
  static const int respMax = 80;
  static const double sugarMin = 30.0;
  static const double sugarMax = 600.0;
  static const double heightMin = 30.0;
  static const double heightMax = 300.0;
  static const double weightMin = 0.5;
  static const double weightMax = 500.0;
  static const int painMin = 0;
  static const int painMax = 10;

  static List<TextInputFormatter> digitsFormatters(int maxLen) => [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(maxLen),
  ];

  static List<TextInputFormatter> decimalFormatters(int maxLen) => [
    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
    LengthLimitingTextInputFormatter(maxLen),
  ];

  static List<TextInputFormatter> get sysFormatters =>
      digitsFormatters(sysMaxLen);
  static List<TextInputFormatter> get diaFormatters =>
      digitsFormatters(diaMaxLen);
  static List<TextInputFormatter> get combinedBpFormatters => [
    FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(/\d{0,3})?')),
    LengthLimitingTextInputFormatter(combinedBpMaxLen),
  ];
  static List<TextInputFormatter> get tempFormatters =>
      decimalFormatters(tempMaxLen);
  static List<TextInputFormatter> get pulseFormatters =>
      digitsFormatters(pulseMaxLen);
  static List<TextInputFormatter> get spo2Formatters =>
      digitsFormatters(spo2MaxLen);
  static List<TextInputFormatter> get respFormatters =>
      digitsFormatters(respMaxLen);
  static List<TextInputFormatter> get sugarFormatters =>
      decimalFormatters(sugarMaxLen);
  static List<TextInputFormatter> get heightFormatters =>
      decimalFormatters(heightMaxLen);
  static List<TextInputFormatter> get weightFormatters =>
      decimalFormatters(weightMaxLen);
  static List<TextInputFormatter> get painFormatters =>
      digitsFormatters(painMaxLen);

  static String? validateSystolic(
    String? val, {
    bool required = false,
    String requiredMessage = 'Systolic BP is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = int.tryParse(trimmed);
    if (n == null || n < sysMin || n > sysMax) {
      return 'Valid range: $sysMin - $sysMax mmHg';
    }
    return null;
  }

  static String? validateDiastolic(
    String? val, {
    String? systolicText,
    bool required = false,
    String requiredMessage = 'Diastolic BP is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = int.tryParse(trimmed);
    if (n == null || n < diaMin || n > diaMax) {
      return 'Valid range: $diaMin - $diaMax mmHg';
    }
    if (systolicText != null && systolicText.trim().isNotEmpty) {
      final sys = int.tryParse(systolicText.trim());
      if (sys != null && n >= sys) {
        return 'Must be < Systolic BP';
      }
    }
    return null;
  }

  static String? validateCombinedBp(
    String? val, {
    bool required = false,
    String requiredMessage = 'Blood Pressure is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final match = RegExp(r'^(\d{2,3})/(\d{2,3})$').firstMatch(trimmed);
    if (match == null) {
      return 'Format: 120/80 mmHg';
    }
    final sys = int.tryParse(match.group(1)!);
    final dia = int.tryParse(match.group(2)!);
    if (sys == null || sys < sysMin || sys > sysMax) {
      return 'Systolic: $sysMin - $sysMax mmHg';
    }
    if (dia == null || dia < diaMin || dia > diaMax) {
      return 'Diastolic: $diaMin - $diaMax mmHg';
    }
    if (dia >= sys) {
      return 'Diastolic must be < Systolic';
    }
    return null;
  }

  static String? validateTemperature(
    String? val, {
    bool required = false,
    String requiredMessage = 'Temperature is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = double.tryParse(trimmed);
    if (n == null || n < tempMin || n > tempMax) {
      return 'Valid range: 90.0 - 115.0 °F';
    }
    return null;
  }

  static String? validatePulse(
    String? val, {
    bool required = false,
    String requiredMessage = 'Pulse is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = int.tryParse(trimmed);
    if (n == null || n < pulseMin || n > pulseMax) {
      return 'Valid range: $pulseMin - $pulseMax bpm';
    }
    return null;
  }

  static String? validateSpo2(
    String? val, {
    bool required = false,
    String requiredMessage = 'SpO2 is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = int.tryParse(trimmed);
    if (n == null || n < spo2Min || n > spo2Max) {
      return 'Valid range: $spo2Min - $spo2Max %';
    }
    return null;
  }

  static String? validateRespiration(
    String? val, {
    bool required = false,
    String requiredMessage = 'Respiration is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = int.tryParse(trimmed);
    if (n == null || n < respMin || n > respMax) {
      return 'Valid range: $respMin - $respMax /min';
    }
    return null;
  }

  static String? validateSugar(
    String? val, {
    bool required = false,
    String requiredMessage = 'Blood Sugar is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = double.tryParse(trimmed);
    if (n == null || n < sugarMin || n > sugarMax) {
      return 'Valid range: 30 - 600 mg/dL';
    }
    return null;
  }

  static String? validateHeight(
    String? val, {
    bool required = false,
    String requiredMessage = 'Height is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = double.tryParse(trimmed);
    if (n == null || n < heightMin || n > heightMax) {
      return 'Valid range: 30 - 300 cm';
    }
    return null;
  }

  static String? validateWeight(
    String? val, {
    bool required = false,
    String requiredMessage = 'Weight is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = double.tryParse(trimmed);
    if (n == null || n < weightMin || n > weightMax) {
      return 'Valid range: 0.5 - 500 kg';
    }
    return null;
  }

  static String? validatePainScore(
    String? val, {
    bool required = false,
    String requiredMessage = 'Pain score is required',
  }) {
    final trimmed = val?.trim() ?? '';
    if (trimmed.isEmpty) return required ? requiredMessage : null;
    final n = int.tryParse(trimmed);
    if (n == null || n < painMin || n > painMax) {
      return 'Valid range: $painMin - $painMax';
    }
    return null;
  }
}
