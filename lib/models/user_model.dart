import 'doctor_model.dart';
import 'nurse_model.dart';
import '../utils/date_formatter.dart';

class UserModel {
  final int id;
  final String? rawFullname;
  final String email;
  final String role;
  final String status;
  final bool isDeleted;
  final String? staffUniqueId;
  final String? mobile;
  final String? token;
  final String? createdAt;
  final String? preferredLanguage;
  
  // Isolated Profiles
  final DoctorModel? doctorProfile;
  final NurseModel? nurseProfile;

  final int? _departmentId;
  final String? _departmentName;
  final String? _departmentCode;

  final List<String> permissions;
  final Map<String, String> permissionDisplayMap;

  // Custom formatted name getter
  String get fullname {
    return rawFullname ?? '';
  }

  // Department Getters
  int? get departmentId => _departmentId ?? doctorProfile?.departmentId ?? doctorProfile?.specializationId;
  String? get departmentName => _departmentName ?? doctorProfile?.departmentName ?? doctorProfile?.specialization;
  String? get departmentCode => _departmentCode ?? doctorProfile?.departmentCode;

  // Backward compatibility getters for UI screens
  String? get medicalLicense => doctorProfile?.medicalLicense;
  int? get specializationId => doctorProfile?.specializationId;
  String? get specialization => doctorProfile?.specialization;
  String? get experience => doctorProfile?.experience;
  int? get numberPatientsAttended => doctorProfile?.numberPatientsAttended;
  String? get qualification => (role == 'Nurse' || role == 'Home Care Nurse') ? nurseProfile?.qualification : doctorProfile?.qualification;
  String? get bio => (role == 'Nurse' || role == 'Home Care Nurse') ? nurseProfile?.bio : doctorProfile?.bio;
  List<String>? get availableDays => doctorProfile?.availableDays;
  String? get slotStartTime => doctorProfile?.slotStartTime;
  String? get slotEndTime => doctorProfile?.slotEndTime;
  String? get slotDuration => doctorProfile?.slotDuration;
  List<String>? get weeklyOffDays => (role == 'Nurse' || role == 'Home Care Nurse') ? nurseProfile?.weeklyOffDays : doctorProfile?.weeklyOffDays;
  List<String>? get specificLeaveDates => (role == 'Nurse' || role == 'Home Care Nurse') ? nurseProfile?.specificLeaveDates : doctorProfile?.specificLeaveDates;
  String? get clinicName => doctorProfile?.clinicName;
  String? get clinicLocation => doctorProfile?.clinicLocation;
  String? get consultationFee => doctorProfile?.consultationFee;
  String? get areasOfExpertise => doctorProfile?.areasOfExpertise;
  String? get morningStartTime => doctorProfile?.morningStartTime;
  String? get morningEndTime => doctorProfile?.morningEndTime;
  String? get eveningStartTime => doctorProfile?.eveningStartTime;
  String? get eveningEndTime => doctorProfile?.eveningEndTime;

  // Nurse Specific Getters
  String? get nursingRegistrationNumber => nurseProfile?.nursingRegistrationNumber;
  String? get yearsOfExperience => nurseProfile?.yearsOfExperience;
  List<String>? get workingDays => nurseProfile?.workingDays;
  String? get shiftStartTime => nurseProfile?.shiftStartTime;
  String? get shiftEndTime => nurseProfile?.shiftEndTime;
  String? get shiftType => nurseProfile?.shiftType;
  String? get totalExperience => nurseProfile?.totalExperience;
  String? get registrationCertificate => nurseProfile?.registrationCertificate;

  UserModel({
    required this.id,
    this.rawFullname,
    required this.email,
    required this.role,
    this.status = 'active',
    this.isDeleted = false,
    this.staffUniqueId,
    this.mobile,
    this.token,
    this.createdAt,
    this.preferredLanguage,
    this.doctorProfile,
    this.nurseProfile,
    int? departmentId,
    String? departmentName,
    String? departmentCode,
    this.permissions = const [],
    this.permissionDisplayMap = const {},
  }) : _departmentId = departmentId,
       _departmentName = departmentName,
       _departmentCode = departmentCode;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    List<String> perms = [];
    Map<String, String> displays = {};

    if (json['permissions'] != null && json['permissions'] is List) {
      for (var p in json['permissions']) {
        if (p is String) {
          perms.add(p);
        } else if (p is Map) {
          final name = p['permission_name']?.toString();
          final display = p['display_name']?.toString();
          if (name != null) {
            perms.add(name);
            if (display != null) {
              displays[name] = display;
            }
          }
        }
      }
    }

    return UserModel(
      id: json['user_id'] is int
          ? json['user_id']
          : (json['id'] is int
              ? json['id']
              : int.tryParse((json['user_id'] ?? json['id']).toString()) ?? 0),
      rawFullname: json['fullname'] ?? json['fullName'] ?? '',
      email: json['email'] ?? '',
      role: json['role'] ?? '',
      status: json['status'] ?? 'active',
      isDeleted: false,
      staffUniqueId: json['staff_unique_id'] ?? json['staffUniqueId'],
      mobile: json['mobile'],
      token: json['token'],
      createdAt: (json['created_at'] ?? json['createdAt']) != null
          ? DateFormatter.toUi(json['created_at'] ?? json['createdAt'])
          : null,
      preferredLanguage: json['preferred_language']?.toString() ?? json['preferredLanguage']?.toString(),
      doctorProfile: (json['role'] == 'Doctor' || json['medical_license'] != null || json['specialization_id'] != null) 
          ? DoctorModel.fromJson(json) 
          : null,
      nurseProfile: (json['role'] == 'Nurse' || json['role'] == 'Home Care Nurse' || json['nursing_registration_number'] != null)
          ? NurseModel.fromJson(json)
          : null,
      departmentId: json['department_id'] != null
          ? int.tryParse(json['department_id'].toString())
          : (json['specialization_id'] != null ? int.tryParse(json['specialization_id'].toString()) : null),
      departmentName: json['department_name'] ?? json['specialization'] ?? json['department'],
      departmentCode: json['department_code']?.toString(),
      permissions: perms,
      permissionDisplayMap: displays,
    );
  }

  UserModel copyWith({
    int? id,
    String? fullname,
    String? email,
    String? role,
    String? status,
    bool? isDeleted,
    String? staffUniqueId,
    String? mobile,
    String? token,
    String? createdAt,
    String? preferredLanguage,
    DoctorModel? doctorProfile,
    NurseModel? nurseProfile,
    List<String>? permissions,
    Map<String, String>? permissionDisplayMap,
  }) {
    return UserModel(
      id: id ?? this.id,
      rawFullname: fullname ?? this.rawFullname,
      email: email ?? this.email,
      role: role ?? this.role,
      status: status ?? this.status,
      isDeleted: isDeleted ?? this.isDeleted,
      staffUniqueId: staffUniqueId ?? this.staffUniqueId,
      mobile: mobile ?? this.mobile,
      token: token ?? this.token,
      createdAt: createdAt ?? this.createdAt,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      doctorProfile: doctorProfile ?? this.doctorProfile,
      nurseProfile: nurseProfile ?? this.nurseProfile,
      permissions: permissions ?? this.permissions,
      permissionDisplayMap: permissionDisplayMap ?? this.permissionDisplayMap,
    );
  }

  UserModel updateFromPermissions(List<dynamic> jsonList) {
    List<String> perms = [];
    Map<String, String> displays = {};

    for (var p in jsonList) {
      if (p is String) {
        perms.add(p);
      } else if (p is Map) {
        final name = p['permission_name']?.toString();
        final display = p['display_name']?.toString();
        if (name != null) {
          perms.add(name);
          if (display != null) {
            displays[name] = display;
          }
        }
      }
    }

    return copyWith(
      permissions: perms,
      permissionDisplayMap: displays,
    );
  }

  bool hasPermission(String permission) {
    if (role == 'Super Admin') return true;
    return permissions.contains(permission);
  }

  Map<String, dynamic> toJson() {
    final map = {
      'id': id,
      'fullname': rawFullname,
      'email': email,
      'role': role,
      'status': status,
      'staff_unique_id': staffUniqueId,
      'mobile': mobile,
      'token': token,
      'preferred_language': preferredLanguage,
      'permissions': permissions,
    };
    if (doctorProfile != null) {
      map.addAll(doctorProfile!.toJson());
    }
    if (nurseProfile != null) {
      map.addAll(nurseProfile!.toJson());
    }
    return map;
  }
}
