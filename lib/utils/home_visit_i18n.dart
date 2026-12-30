import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import 'app_localizations.dart';
import 'tamil_transliteration_helper.dart';

/// Bilingual (English / Tamil) helper for the single-page Voice-First
/// Home Visit Execution workflow and its root-navigator dialogs.
extension HomeVisitI18n on BuildContext {
  /// Returns true if Tamil is active either in the nearest Localizations
  /// override OR in LanguageProvider (safe inside root-navigator dialogs).
  bool get hvIsTamil {
    try {
      if (Localizations.localeOf(this).languageCode == 'ta') return true;
    } catch (_) {}
    try {
      return Provider.of<LanguageProvider>(this, listen: false).isTamil;
    } catch (_) {
      return false;
    }
  }

  /// Active locale for forwarding into root-navigator `showDialog` routes.
  Locale get hvLocale => hvIsTamil ? const Locale('ta') : const Locale('en');

  /// Picks Tamil or English string dynamically based on active language.
  String hv(String en, String ta) => hvIsTamil ? ta : en;

  /// Formats patient / nurse / attender names using TamilTransliterationHelper.
  /// In Tamil mode returns `தமிழ்பெயர் (English Name)` when [showBoth] is true.
  String hvName(String name, {bool showBoth = true}) {
    return TamilTransliterationHelper.formatName(
      name,
      isTamil: hvIsTamil,
      showBoth: showBoth,
    );
  }

  /// Translates tablet / medicine names using AppLocalizations' Tamil map
  /// (safe both inside Localizations.override and root-navigator dialogs).
  String hvMedicine(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return name;
    final lower = trimmed.toLowerCase();
    if (hvIsTamil &&
        (lower == 'prescribed tablets' || lower == 'scheduled tablets')) {
      return 'பரிந்துரைக்கப்பட்ட மாத்திரைகள் ($trimmed)';
    }
    return AppLocalizations(hvLocale).translateMedicine(trimmed);
  }

  /// Translates consumable item names using AppLocalizations' Tamil map.
  String hvConsumable(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return name;
    return AppLocalizations(hvLocale).translateConsumable(trimmed);
  }

  /// Translates home visit kit & device names into bilingual Tamil/English.
  String hvKit(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || !hvIsTamil) return name;
    final lower = trimmed.toLowerCase();
    final loc = AppLocalizations(hvLocale);
    if (lower.contains('bp apparatus') || lower.contains('bp machine')) {
      return loc.translate('kit_bp_apparatus', fallback: trimmed);
    }
    if (lower.contains('stethoscope')) {
      return loc.translate('kit_stethoscope', fallback: trimmed);
    }
    if (lower.contains('thermometer')) {
      return loc.translate('kit_thermometer', fallback: trimmed);
    }
    if (lower.contains('glucometer')) {
      return loc.translate('kit_glucometer', fallback: trimmed);
    }
    if (lower.contains('pulse oximeter') || lower.contains('oximeter')) {
      return loc.translate('kit_pulse_oximeter', fallback: trimmed);
    }
    if (lower.contains('nebulizer')) {
      return loc.translate('kit_nebulizer', fallback: trimmed);
    }
    if (lower.contains('ecg')) {
      return loc.translate('kit_ecg_machine', fallback: trimmed);
    }
    if (lower.contains('oxygen')) {
      return loc.translate('kit_oxygen', fallback: trimmed);
    }
    if (lower.contains('suction')) {
      return loc.translate('kit_suction', fallback: trimmed);
    }
    if (lower.contains('dressing')) {
      return loc.translate('kit_dressing', fallback: trimmed);
    }
    if (lower.contains('catheter')) {
      return 'வடிகுழாய் தொகுப்பு ($trimmed)';
    }
    if (lower.contains('iv cannula')) {
      return 'ஐவி கேனுலா தொகுப்பு ($trimmed)';
    }
    if (lower.contains('injection')) {
      return 'ஊசி தொகுப்பு ($trimmed)';
    }
    if (lower.contains('wound care')) {
      return 'காயம் பராமரிப்பு தொகுப்பு ($trimmed)';
    }
    if (lower.contains('first aid')) {
      return 'முதலுதவி தொகுப்பு ($trimmed)';
    }
    return trimmed;
  }

  /// Translates Home Visit procedure master names into Tamil.
  String hvProcedure(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || !hvIsTamil) return name;
    final lower = trimmed.toLowerCase();
    if (lower.contains('diaper')) return 'டயப்பர் மாற்றம்';
    if (lower.contains('wound dressing') || lower == 'dressing') {
      return 'காயத்திற்கு கட்டு போடுதல்';
    }
    if (lower.contains('injection')) return 'ஊசி போடுதல்';
    if (lower.contains('catheter care')) return 'வடிகுழாய் பராமரிப்பு';
    if (lower.contains('catheter')) return 'வடிகுழாய் பொருத்துதல்';
    if (lower.contains('iv fluid')) return 'நரம்பு வழி திரவம் செலுத்துதல்';
    if (lower.contains('iv cannula') || lower.contains('cannulation')) {
      return 'நரம்பு ஊசி (IV Cannula) பொருத்துதல்';
    }
    if (lower.contains('suture removal')) return 'தையல் அகற்றுதல்';
    if (lower.contains('nebuliz')) return 'நீராவி சிகிச்சை (Nebulization)';
    if (lower.contains('ryles tube') || lower.contains('ng tube')) {
      return 'உணவுக் குழாய் பராமரிப்பு';
    }
    if (lower.contains('nail trim')) return 'நகம் வெட்டுதல்';
    if (lower.contains('blood sugar') || lower.contains('grbs')) {
      return 'இரத்த சர்க்கரை பரிசோதனை';
    }
    if (lower.contains('oxygen')) return 'ஆக்ஸிஜன் சிகிச்சை';
    if (lower.contains('suction')) return 'சக்ஷன் சிகிச்சை';
    if (lower.contains('bed bath') || lower.contains('sponge bath')) {
      return 'படுக்கை குளியல் பராமரிப்பு';
    }
    if (lower.contains('ecg')) return 'இசிஜி (ECG) பரிசோதனை';
    return trimmed;
  }

  /// Translates Home Visit status values.
  String hvVisitStatus(String status) {
    switch (status.trim().toLowerCase()) {
      case 'scheduled':
        return tr('scheduled_status', fallback: hv('Scheduled', 'திட்டமிடப்பட்டது'));
      case 'in-progress':
      case 'in progress':
        return tr('in_progress', fallback: hv('In-Progress', 'நடைபெற்றுக்கொண்டிருக்கிறது'));
      case 'completed':
        return tr('completed_status', fallback: hv('Completed', 'முடிந்தது'));
      case 'verified':
        return tr('verified', fallback: hv('Verified', 'சரிபார்க்கப்பட்டது'));
      case 'cancelled':
      case 'canceled':
        return tr('cancelled', fallback: hv('Cancelled', 'ரத்து செய்யப்பட்டது'));
      case 'stopped':
      case 'discontinued':
        return tr('stopped', fallback: hv('Stopped', 'நிறுத்தப்பட்டது'));
      case 'pending':
        return hv('Pending', 'நிலுவையில்');
      case 'accepted':
        return hv('Accepted', 'ஏற்றுக்கொள்ளப்பட்டது');
      default:
        return status;
    }
  }

  /// Translates medication administration status values.
  String hvMedStatus(String status) {
    switch (status.trim()) {
      case 'Administered':
        return hv('Administered', 'வழங்கப்பட்டது');
      case 'Pending':
        return hv('Pending', 'நிலுவையில்');
      case 'Refused':
        return hv('Refused', 'மறுக்கப்பட்டது');
      case 'Missed':
        return hv('Missed', 'தவறவிடப்பட்டது');
      case 'Postponed':
        return hv('Postponed', 'ஒத்திவைக்கப்பட்டது');
      case 'Not Applicable':
        return hv('Not Applicable', 'பொருந்தாது');
      default:
        return status;
    }
  }

  /// Translates medication schedule slot headers.
  String hvSlot(String slot) {
    switch (slot.trim().toLowerCase()) {
      case 'morning':
        return hv('Morning', 'காலை');
      case 'afternoon':
        return hv('Afternoon', 'மதியம்');
      case 'evening':
        return hv('Evening', 'மாலை');
      case 'night':
        return hv('Night', 'இரவு');
      case 'bedtime':
        return hv('Bedtime', 'படுக்கை நேரம்');
      case 'before food':
        return hv('Before Food', 'உணவுக்கு முன்');
      case 'after food':
        return hv('After Food', 'உணவுக்குப் பின்');
      case 'sos':
        return hv('SOS', 'அவசரம் (SOS)');
      case 'stat':
        return hv('Stat', 'உடனடி (Stat)');
      default:
        return slot;
    }
  }

  /// Translates photo evidence categories.
  String hvPhotoCategory(String cat) {
    switch (cat.trim()) {
      case 'Pre-Dressing':
        return hv('Pre-Dressing', 'டிரெஸ்ஸிங் முன்');
      case 'Post-Dressing':
        return hv('Post-Dressing', 'டிரெஸ்ஸிங் பின்');
      case 'Procedure':
        return hv('Procedure', 'சிகிச்சை');
      case 'General':
        return hv('General', 'பொது');
      default:
        return cat;
    }
  }

  /// Translates attender relationships.
  String hvRelation(String rel) {
    switch (rel.trim()) {
      case 'Family Member':
        return hv('Family Member', 'குடும்ப உறுப்பினர்');
      case 'Son':
        return tr('rel_son', fallback: hv('Son', 'மகன்'));
      case 'Daughter':
        return tr('rel_daughter', fallback: hv('Daughter', 'மகள்'));
      case 'Spouse':
        return tr('rel_spouse', fallback: hv('Spouse', 'துணைவர் / மனைவி'));
      case 'Parent':
        return hv('Parent', 'பெற்றோர்');
      case 'Caregiver':
        return hv('Caregiver', 'பராமரிப்பாளர்');
      case 'Self':
        return hv('Self', 'சுயம்');
      case 'Father':
        return tr('rel_father', fallback: hv('Father', 'தந்தை'));
      case 'Mother':
        return tr('rel_mother', fallback: hv('Mother', 'தாய்'));
      case 'Brother':
        return tr('rel_brother', fallback: hv('Brother', 'சகோதரர்'));
      case 'Sister':
        return tr('rel_sister', fallback: hv('Sister', 'சகோதரி'));
      case 'Guardian':
        return tr('rel_guardian', fallback: hv('Guardian', 'பாதுகாவலர்'));
      default:
        return rel;
    }
  }

  /// Translates discontinue/stop care plan reasons.
  String hvDiscontinueReason(String reason) {
    switch (reason.trim()) {
      case 'Patient Recovered':
        return hv('Patient Recovered', 'நோயாளி குணமடைந்தார்');
      case 'Patient Hospitalized':
        return hv('Patient Hospitalized', 'மருத்துவமனையில் சேர்க்கப்பட்டார்');
      case 'Patient Relocated':
        return hv('Patient Relocated', 'நோயாளி இடம்பெயர்ந்தார்');
      case 'Family Requested Stop':
        return hv('Family Requested Stop', 'குடும்பத்தினர் நிறுத்தக் கோரினர்');
      case 'Doctor Advised Discontinue':
        return hv('Doctor Advised Discontinue', 'மருத்துவர் நிறுத்த அறிவுறுத்தினார்');
      case 'Other':
        return hv('Other', 'மற்றவை');
      default:
        return reason;
    }
  }

  /// Translates kit/item types.
  String hvItemType(String type) {
    switch (type.trim()) {
      case 'Kit':
        return hv('Kit', 'கிட்');
      case 'Device':
        return hv('Device', 'சாதனம்');
      case 'Medicine':
        return hv('Medicine', 'மருந்து');
      case 'Consumable':
        return hv('Consumable', 'நுகர்பொருள்');
      default:
        return type;
    }
  }

  /// Translates medicine administration routes.
  String hvRoute(String route) {
    switch (route.trim()) {
      case 'Oral':
        return hv('Oral', 'வாய் வழி');
      case 'IV':
        return hv('IV', 'நரம்பு வழி (IV)');
      case 'IM':
        return hv('IM', 'தசை வழி (IM)');
      case 'SC':
        return hv('SC', 'தோலடி (SC)');
      case 'Topical':
        return hv('Topical', 'வெளிப்புறம்');
      case 'Inhaled':
        return hv('Inhaled', 'சுவாசம்');
      default:
        return route;
    }
  }

  /// Translates medicine types.
  String hvMedType(String type) {
    switch (type.trim()) {
      case 'Regular':
        return hv('Regular', 'வழக்கமானது');
      case 'SOS':
        return hv('SOS', 'தேவைப்படின் (SOS)');
      case 'PRN':
        return hv('PRN', 'அவசியம் இருப்பின் (PRN)');
      case 'Stat':
        return hv('Stat', 'உடனடி (Stat)');
      default:
        return type;
    }
  }

  /// Translates procedure frequencies.
  String hvFrequency(String freq) {
    switch (freq.trim()) {
      case 'Once Daily':
        return hv('Once Daily', 'நாளைக்கு ஒருமுறை');
      case 'Twice Daily':
        return hv('Twice Daily', 'நாளைக்கு இருமுறை');
      case 'Thrice Daily':
        return hv('Thrice Daily', 'நாளைக்கு மூன்றுமுறை');
      case 'Single Session':
        return hv('Single Session', 'ஒரே அமர்வு');
      default:
        return freq;
    }
  }

  /// Translates gender labels.
  String hvGender(String g) {
    switch (g.trim().toLowerCase()) {
      case 'male':
      case 'm':
        return hv('Male', 'ஆண்');
      case 'female':
      case 'f':
        return hv('Female', 'பெண்');
      case 'other':
        return hv('Other', 'மற்றவை');
      default:
        return g;
    }
  }

  /// Translates quick feedback template strings for display while keeping stored text readable.
  String hvFeedbackTemplate(String tpl) {
    switch (tpl) {
      case 'Patient is stable and comfortable':
        return hv(tpl, 'நோயாளி நிலையாகவும் வசதியாகவும் உள்ளார்');
      case 'Medication administered on time':
        return hv(tpl, 'மருந்துகள் சரியான நேரத்தில் வழங்கப்பட்டன');
      case 'Vitals checked and normal':
        return hv(tpl, 'உயிர் அறிகுறிகள் பரிசோதிக்கப்பட்டு சாதாரணமாக உள்ளன');
      case 'Wound dressing changed cleanly':
        return hv(tpl, 'காயம் கட்டு சுத்தமாக மாற்றப்பட்டது');
      case 'Attender satisfied with home care':
        return hv(tpl, 'வீட்டு பராமரிப்பில் உதவியாளர் திருப்தியாக உள்ளார்');
      case 'Patient advised on diet & hydration':
        return hv(tpl, 'உணவு மற்றும் நீர்ச்சத்து குறித்து அறிவுறுத்தப்பட்டது');
      case 'Catheter & hygiene care provided':
        return hv(tpl, 'வடிகுழாய் மற்றும் சுகாதார பராமரிப்பு வழங்கப்பட்டது');
      default:
        return tpl;
    }
  }

  /// Translates entry source labels.
  String hvSource(String src) {
    switch (src.trim().toLowerCase()) {
      case 'voice':
        return hv('voice', 'குரல்');
      case 'manual':
        return hv('manual', 'கைமுறை');
      default:
        return src;
    }
  }

  /// Translates invoice status labels.
  String hvInvoiceStatus(String status) {
    switch (status.trim().toLowerCase()) {
      case 'paid':
        return hv('Paid', 'செலுத்தப்பட்டது');
      case 'pending':
      case 'unpaid':
        return hv('Pending', 'நிலுவையில்');
      case 'generated':
        return hv('Generated', 'உருவாக்கப்பட்டது');
      case 'not generated':
        return hv('Not Generated', 'உருவாக்கப்படவில்லை');
      case 'partial':
      case 'partially paid':
        return hv('Partial', 'பகுதி செலுத்தப்பட்டது');
      default:
        return status;
    }
  }

  /// Translates timeline event titles stored in English in the database.
  String hvTimelineTitle(String rawTitle) {
    final t = rawTitle.trim();
    if (!hvIsTamil || t.isEmpty) return rawTitle;
    final hasVoice = t.toLowerCase().contains('(voice)');
    final base = t.replaceAll(RegExp(r'\s*\(voice\)', caseSensitive: false), '').trim();
    final voiceSuffix = hasVoice ? ' (குரல்)' : '';

    switch (base.toLowerCase()) {
      case 'visit started':
        return 'வருகை தொடங்கப்பட்டது$voiceSuffix';
      case 'visit completed':
        return 'வருகை முடிந்தது$voiceSuffix';
      case 'vitals recorded':
        return 'உயிர் அறிகுறிகள் பதிவு செய்யப்பட்டன$voiceSuffix';
      case 'kit added':
        return 'கிட் சேர்க்கப்பட்டது$voiceSuffix';
      case 'kit used':
        return 'கிட் பயன்படுத்தப்பட்டது$voiceSuffix';
      case 'consumable added':
        return 'நுகர்பொருள் சேர்க்கப்பட்டது$voiceSuffix';
      case 'consumable used':
        return 'நுகர்பொருள் பயன்படுத்தப்பட்டது$voiceSuffix';
      case 'procedure completed':
        return 'சிகிச்சை முடிக்கப்பட்டது$voiceSuffix';
      case 'observations updated':
        return 'கண்காணிப்புகள் புதுப்பிக்கப்பட்டன$voiceSuffix';
      case 'shift handover':
        return 'ஷிப்ட் ஒப்படைப்பு$voiceSuffix';
      case 'clinical observations recorded':
        return 'மருத்துவ கண்காணிப்புகள் பதிவு செய்யப்பட்டன$voiceSuffix';
    }
    if (base.toLowerCase().startsWith('medication ')) {
      final statusPart = base.substring('medication '.length).trim();
      return 'மருந்து ${hvMedStatus(statusPart)}$voiceSuffix';
    }
    return rawTitle;
  }

  /// Translates timeline event descriptions (vitals labels, medicine + slot,
  /// kits, consumables, procedures) into Tamil when Tamil mode is active.
  String hvTimelineDescription(String rawDesc, {String? eventType}) {
    final d = rawDesc.trim();
    if (!hvIsTamil || d.isEmpty) return rawDesc;
    final type = (eventType ?? '').trim().toLowerCase();

    if (type == 'vitals' || RegExp(r'\bBP[:\s]|\bTemp[:\s]|\bPulse[:\s]', caseSensitive: false).hasMatch(d)) {
      return d
          .replaceAll(RegExp(r'\bTemp\b', caseSensitive: false), 'வெப்பம்')
          .replaceAll(RegExp(r'\bPulse\b', caseSensitive: false), 'நாடி')
          .replaceAll(RegExp(r'\bRR\b', caseSensitive: false), 'சுவாசம்');
    }

    if (type == 'medication') {
      final m = RegExp(r'^(.+?)\s*\(([^)]+)\)(.*)$').firstMatch(d);
      if (m != null) {
        final med = hvMedicine(m.group(1)!.trim());
        final slot = hvSlot(m.group(2)!.trim());
        final rest = m.group(3) ?? '';
        return '$med ($slot)$rest';
      }
      return hvMedicine(d);
    }

    if (type == 'kit') {
      final m = RegExp(r'^(.+?)\s*×\s*(\d+)(.*)$').firstMatch(d);
      if (m != null) {
        return '${hvKit(m.group(1)!.trim())} × ${m.group(2)}${m.group(3) ?? ''}';
      }
      return hvKit(d);
    }

    if (type == 'consumable') {
      final m = RegExp(r'^(.+?)\s*×\s*(\d+)(.*)$').firstMatch(d);
      if (m != null) {
        return '${hvConsumable(m.group(1)!.trim())} × ${m.group(2)}${m.group(3) ?? ''}';
      }
      return hvConsumable(d);
    }

    if (type == 'procedure') {
      return AppLocalizations(hvLocale).translateProcedure(d);
    }

    if (d.toLowerCase() == 'clinical observations recorded') {
      return 'மருத்துவ கண்காணிப்புகள் பதிவு செய்யப்பட்டன';
    }

    return d;
  }
}
