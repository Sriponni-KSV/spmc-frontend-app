import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../controllers/auth_controller.dart';
import '../exceptions/network_exception.dart';
import '../models/user_model.dart';
import '../services/token_service.dart';
import '../utils/unsaved_changes_helper.dart';

class AuthProvider extends ChangeNotifier {

  final AuthController _authController = AuthController();

  Future<void> initializeSession() async {
    try {
      final token = await TokenService.getToken();
      final userJson = await TokenService.getUser();
      if (token != null && userJson != null) {
        // Load from local storage first for fast startup
        final Map<String, dynamic> userMap = jsonDecode(userJson);
        _user = UserModel.fromJson(userMap);
        notifyListeners();

        // Then refresh with live data from backend (picks up profile changes & new fields)
        try {
          final freshUser = await _authController.fetchMe();
          if (freshUser != null) {
            // Preserve the local token if backend doesn't return one
            _user = freshUser.copyWith(token: freshUser.token ?? _user?.token);
            await TokenService.saveUser(jsonEncode(_user!.toJson()));
            notifyListeners();
          }
          startPermissionWatcher();
        } on UnauthorizedSessionException {
          // Token is expired or unauthorized -> log out cleanly so user can log in
          await logout();
        }
      }
    } catch (e) {
      print('Failed to initialize session: $e');
    }
  }

  UserModel? _user;
  bool _isLoading = false;
  String? _errorMessage;
  String? _errorCode;

  UserModel? get user => _user;
  String? get token => _user?.token;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get errorCode => _errorCode;

  Timer? _permissionRefreshTimer;

  void startPermissionWatcher() {
    _permissionRefreshTimer?.cancel();
    _permissionRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_user != null) {
        refreshPermissions();
      }
    });
  }

  void stopPermissionWatcher() {
    _permissionRefreshTimer?.cancel();
    _permissionRefreshTimer = null;
  }

  Future<void> refreshPermissions() async {
    if (_user == null) return;
    try {
      final freshUser = await _authController.fetchMe();
      if (freshUser != null) {
        _user = freshUser.copyWith(token: freshUser.token ?? _user?.token);
        await TokenService.saveUser(jsonEncode(_user!.toJson()));
        notifyListeners();
        return;
      }
      final permissionsJson = await _authController.fetchLivePermissions();
      _user = _user!.updateFromPermissions(permissionsJson);
      notifyListeners();
    } catch (e) {
      print('Failed to refresh permissions: $e');
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    // On cold-start the first request can fail with a transient
    // ServerUnavailableException / RequestTimeoutException because the
    // browser or OS connection isn't warmed up yet.  We silently retry
    // once after a short delay before surfacing an error to the user.
    bool _retried = false;

    Future<UserModel?> _attemptLogin() async {
      try {
        return await _authController.login(
          email: email,
          password: password,
        );
      } on ServerUnavailableException {
        if (!_retried) {
          _retried = true;
          await Future.delayed(const Duration(seconds: 2));
          return _attemptLogin();
        }
        rethrow;
      } on RequestTimeoutException {
        if (!_retried) {
          _retried = true;
          await Future.delayed(const Duration(seconds: 2));
          return _attemptLogin();
        }
        rethrow;
      }
    }

    try {
      final user = await _attemptLogin();

      if (user != null) {
        _user = user;
        await TokenService.saveUser(jsonEncode(user.toJson()));
        startPermissionWatcher();
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Login failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } on RequiresPasswordChangeException {
      _isLoading = false;
      notifyListeners();
      rethrow;
    } on NetworkException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      final err = e.toString().replaceFirst('Exception: ', '');
      _errorCode = err;
      
      switch (err) {
        case 'invalid_credentials':
          _errorMessage = 'Invalid email or password.';
          break;
        case 'inactive':
          _errorMessage = 'Your account is currently inactive. For further assistance, please contact the administrator.';
          break;
        case 'suspended':
        case 'user_not_found':
        case 'deleted':
          _errorMessage = 'User not found.';
          break;
        default:
          _errorMessage = err.isNotEmpty ? err : 'An unexpected error occurred. Please try again.';
      }
      
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> nurseMobileLogin({
    required String mobile,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      final user = await _authController.nurseMobileLogin(mobile: mobile);

      if (user != null) {
        _user = user;
        await TokenService.saveUser(jsonEncode(user.toJson()));
        startPermissionWatcher();
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Home Care Nurse login failed.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } on NetworkException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      final err = e.toString().replaceFirst('Exception: ', '');
      _errorCode = err;
      _errorMessage = err.isNotEmpty
          ? err
          : 'Unable to sign in with mobile number.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    if (_errorMessage != null || _errorCode != null) {
      _errorMessage = null;
      _errorCode = null;
      notifyListeners();
    }
  }

  Future<bool> patientLogin({
    required String identifier,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      final user = await _authController.patientLogin(
        identifier: identifier,
        password: password,
      );

      if (user != null) {
        _user = user;
        await TokenService.saveUser(jsonEncode(user.toJson()));
        startPermissionWatcher();
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Patient login failed.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } on RequiresPatientPortalSetupException {
      _isLoading = false;
      notifyListeners();
      rethrow;
    } on NetworkException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> patientActivate({
    required String patientId,
    required String phone,
    required String password,
    String? email,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      final user = await _authController.patientActivate(
        patientId: patientId,
        phone: phone,
        password: password,
        email: email,
      );

      if (user != null) {
        _user = user;
        await TokenService.saveUser(jsonEncode(user.toJson()));
        startPermissionWatcher();
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = 'Account activation failed.';
      _isLoading = false;
      notifyListeners();
      return false;
    } on NetworkException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<String?> patientResetPassword({
    required String patientId,
    required String phone,
    required String name,
    required String newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final msg = await _authController.patientResetPassword(
        patientId: patientId,
        phone: phone,
        name: name,
        newPassword: newPassword,
      );
      _isLoading = false;
      notifyListeners();
      return msg;
    } on NetworkException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return null;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  Future<bool> resetPassword({
    required String email,
    required String newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Call the API but intentionally do NOT set _user or save the token.
      // The user must log in manually after resetting their password.
      await _authController.resetPassword(
        email: email,
        newPassword: newPassword,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on NetworkException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      rethrow;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> logout() async {
    stopPermissionWatcher();
    UnsavedChangesHelper.clear();
    await TokenService.deleteToken();
    await TokenService.deleteUser();
    _user = null;
    notifyListeners();
  }

  void updateUser(UserModel newUser) {
    _user = newUser;
    TokenService.saveUser(jsonEncode(newUser.toJson()));
    notifyListeners();
  }

  void updatePreferredLanguage(String lang) {
    if (_user != null) {
      _user = _user!.copyWith(preferredLanguage: lang);
      TokenService.saveUser(jsonEncode(_user!.toJson()));
      notifyListeners();
    }
  }

  @override
  void dispose() {
    stopPermissionWatcher();
    super.dispose();
  }
}