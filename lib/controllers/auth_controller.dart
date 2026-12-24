import 'dart:convert';
import '../config/api_config.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/token_service.dart';

class RequiresPasswordChangeException implements Exception {
  final String message;
  RequiresPasswordChangeException(this.message);
  @override
  String toString() => message;
}

class RequiresPatientPortalSetupException implements Exception {
  final String message;
  final Map<String, dynamic> patientHint;
  RequiresPatientPortalSetupException(this.message, this.patientHint);
  @override
  String toString() => message;
}

class UnauthorizedSessionException implements Exception {
  final String message;
  UnauthorizedSessionException([this.message = 'Session expired. Please log in again.']);
  @override
  String toString() => message;
}

class AuthController {
  String get baseUrl => ApiEndpoints.baseUrl;

  Future<UserModel?> login({
    required String email,
    required String password,
  }) async {
    final response = await ApiService.post(
      '$baseUrl/auth/login',
      {
        'email': email,
        'password': password,
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      if (data['requiresPasswordChange'] == true) {
        throw RequiresPasswordChangeException(data['message'] ?? 'Password change required');
      }
      await TokenService.saveToken(data['token']);
      return UserModel.fromJson(data['user']);
    } else {
      throw Exception(data['errorCode'] ?? data['error'] ?? 'Login failed');
    }
  }

  Future<UserModel?> nurseMobileLogin({
    required String mobile,
  }) async {
    final response = await ApiService.post(
      '$baseUrl/auth/nurse-mobile-login',
      {
        'mobile': mobile.trim(),
      },
    );

    final data = ApiService.decodeJsonResponse(response);

    if (response.statusCode == 200) {
      await TokenService.saveToken(data['token']);
      return UserModel.fromJson(data['user']);
    } else {
      throw Exception(data['error'] ?? data['errorCode'] ?? 'Nurse login failed');
    }
  }

  Future<UserModel?> patientLogin({
    required String identifier,
    required String password,
  }) async {
    final response = await ApiService.post(
      '$baseUrl/patient-portal/login',
      {
        'identifier': identifier,
        'password': password,
      },
    );

    final data = ApiService.decodeJsonResponse(response);

    if (response.statusCode == 200) {
      if (data['requiresPortalSetup'] == true) {
        throw RequiresPatientPortalSetupException(
          data['message'] ?? 'First-time portal setup required.',
          Map<String, dynamic>.from(data['patientHint'] ?? {}),
        );
      }
      await TokenService.saveToken(data['token']);
      return UserModel.fromJson(data['user']);
    } else {
      throw Exception(data['error'] ?? data['message'] ?? 'Patient login failed');
    }
  }

  Future<UserModel?> patientActivate({
    required String patientId,
    required String phone,
    required String password,
    String? email,
  }) async {
    final response = await ApiService.post(
      '$baseUrl/patient-portal/activate',
      {
        'patient_id': patientId,
        'phone': phone,
        'password': password,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      },
    );

    final data = ApiService.decodeJsonResponse(response);

    if (response.statusCode == 200) {
      await TokenService.saveToken(data['token']);
      return UserModel.fromJson(data['user']);
    } else {
      throw Exception(data['error'] ?? data['message'] ?? 'Activation failed');
    }
  }

  Future<String> patientResetPassword({
    required String patientId,
    required String phone,
    required String name,
    required String newPassword,
  }) async {
    final response = await ApiService.post(
      '$baseUrl/patient-portal/reset-password',
      {
        'patient_id': patientId,
        'phone': phone,
        'name': name,
        'new_password': newPassword,
      },
    );

    final data = ApiService.decodeJsonResponse(response);

    if (response.statusCode == 200) {
      return data['message']?.toString() ?? 'Password reset successfully.';
    } else {
      throw Exception(data['error'] ?? data['message'] ?? 'Password reset failed');
    }
  }

  // ✅ Forgot Password
  Future<void> forgotPassword(String email) async {
    final response = await ApiService.post(
      '$baseUrl/auth/forgot-password',
      {'email': email},
    );

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'User not found');
    }
  }

  // ✅ Resend OTP
  Future<void> resendOtp(String email) async {
    final response = await ApiService.post(
      '$baseUrl/auth/resend-otp',
      {'email': email},
    );

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to resend OTP');
    }
  }

  // ✅ Verify OTP
  Future<void> verifyOtp(String email, String otp) async {
    final response = await ApiService.post(
      '$baseUrl/auth/verify-otp',
      {
        'email': email,
        'otp': otp,
      },
    );

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Invalid OTP');
    }
  }

  // ✅ Reset Password
  Future<UserModel?> resetPassword({
    required String email,
    required String newPassword,
  }) async {
    final response = await ApiService.post(
      '$baseUrl/auth/reset-password',
      {
        'email': email,
        'newPassword': newPassword,
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['token'] != null && data['user'] != null) {
        await TokenService.saveToken(data['token']);
        return UserModel.fromJson(data['user']);
      }
      return null;
    } else {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to reset password');
    }
  }

  // ✅ Fetch Permissions
  Future<List<dynamic>> fetchLivePermissions() async {
    final response = await ApiService.get('$baseUrl/auth/permissions');
    final data = jsonDecode(response.body);

    if (response.statusCode == 200 && data['success'] == true) {
      return data['permissions'] as List<dynamic>;
    } else {
      throw Exception(data['error'] ?? 'Failed to fetch permissions');
    }
  }

  // ✅ Fetch current user with fresh profile data from backend
  Future<UserModel?> fetchMe() async {
    try {
      final response = await ApiService.get('$baseUrl/auth/me');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return UserModel.fromJson(data['user']);
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        throw UnauthorizedSessionException();
      }
      return null;
    } on UnauthorizedSessionException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  // ✅ Update preferred language on server
  Future<bool> updatePreferredLanguage(String languageCode) async {
    try {
      final response = await ApiService.put(
        '$baseUrl/auth/preferred-language',
        {'language': languageCode},
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Failed to update preferred language on server: $e');
      return false;
    }
  }

}