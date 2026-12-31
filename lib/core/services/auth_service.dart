import 'apple_auth_gateway.dart';
import '../network/api_client.dart';
import '../models/auth_model.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../storage/secure_storage.dart';

class AuthService {
  final ApiClient _apiClient;
  final FlutterSecureStorage _storage;

  AuthService(this._apiClient, [this._storage = appSecureStorage]);

  Future<AuthResponse> login(LoginRequest request) async {
    final response = await _apiClient.post(
      '/auth/login',
      data: request.toJson(),
    );
    
    final authResponse = AuthResponse.fromJson(response.data);
    await _saveTokens(authResponse);
    return authResponse;
  }

  Future<AuthResponse> register(RegistrationRequest request) async {
    final response = await _apiClient.post(
      '/auth/register',
      data: request.toJson(),
    );
    
    final authResponse = AuthResponse.fromJson(response.data);
    await _saveTokens(authResponse);
    return authResponse;
  }

  /// Minimal buyer registration; signs the user in immediately.
  Future<AuthResponse> quickRegister(QuickRegistrationRequest request) async {
    final response = await _apiClient.post('/auth/quick-register', data: request.toJson());
    final authResponse = AuthResponse.fromJson(response.data);
    await _saveTokens(authResponse);
    return authResponse;
  }

  /// Sign in (or register as BUYER) with a Google ID token.
  Future<AuthResponse> loginWithGoogle(String idToken) async {
    final response = await _apiClient.post('/auth/google', data: {'idToken': idToken});
    final authResponse = AuthResponse.fromJson(response.data);
    await _saveTokens(authResponse);
    return authResponse;
  }

  /// Sign in (or register as BUYER) with an Apple ID, on iPhone.
  Future<AuthResponse> loginWithApple(AppleCredential credential) async {
    final response = await _apiClient.post('/auth/apple', data: credential.toJson());
    final authResponse = AuthResponse.fromJson(response.data);
    await _saveTokens(authResponse);
    return authResponse;
  }

  /// Sets the workspace role a brand-new social account chose during onboarding, and (optionally)
  /// links the approved company it joins. The server reissues tokens with the new role.
  Future<AuthResponse> chooseRole(String role, {String? organizationId}) async {
    final response = await _apiClient.post('/auth/choose-role', data: {
      'role': role,
      if (organizationId != null && organizationId.isNotEmpty) 'organizationId': organizationId,
    });
    final authResponse = AuthResponse.fromJson(response.data);
    await _saveTokens(authResponse);
    return authResponse;
  }

  /// Emails a password reset link (the website's forgot-password page). The server answers the
  /// same whether or not the address has an account.
  Future<void> forgotPassword(String email) => _apiClient.post('/auth/forgot-password', data: {'email': email});

  /// New tokens for the account as the server now holds it: its role changed (a join request
  /// withdrawn or declined makes it a buyer again).
  Future<AuthResponse> reloadAccount() async {
    final refreshToken = await readSecure(_storage, 'refresh_token');
    final response = await _apiClient.post('/auth/refresh', data: {'refreshToken': refreshToken});
    final authResponse = AuthResponse.fromJson(response.data);
    await _saveTokens(authResponse);
    return authResponse;
  }

  Future<void> logout() async {
    try {
      await _apiClient.post('/auth/logout');
    } catch (_) {
      // Ignored: Token might already be invalid, we just want to clear local storage anyway
    } finally {
      await clearSecure(_storage);
    }
  }

  Future<bool> sendVerificationCode(String phoneNumber) async {
    try {
      await _apiClient.post(
        '/auth/verify/send',
        data: {'phoneNumber': phoneNumber},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> confirmVerificationCode(String phoneNumber, String code) async {
    try {
      await _apiClient.post(
        '/auth/verify/confirm',
        data: {
          'phoneNumber': phoneNumber,
          'code': code,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendOtpLogin(String phoneNumber) async {
    try {
      await _apiClient.post(
        '/auth/login/otp/send',
        data: {'phoneNumber': phoneNumber},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<AuthResponse> confirmOtpLogin(String phoneNumber, String code) async {
    final response = await _apiClient.post(
      '/auth/login/otp/confirm',
      data: {
        'phoneNumber': phoneNumber,
        'code': code,
      },
    );
    final authResponse = AuthResponse.fromJson(response.data);
    await _saveTokens(authResponse);
    return authResponse;
  }

  Future<bool> isAuthenticated() async {
    final token = await readSecure(_storage, 'access_token');
    return token != null && token.isNotEmpty;
  }

  Future<void> _saveTokens(AuthResponse response) async {
    await _storage.write(key: 'access_token', value: response.accessToken);
    await _storage.write(key: 'refresh_token', value: response.refreshToken);
    await _storage.write(key: 'user_id', value: response.userId);
  }
}
