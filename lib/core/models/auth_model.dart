class AuthResponse {
  final String accessToken;
  final String tokenType;
  final int expiresIn;
  final String refreshToken;
  final String userId;
  final String email;
  final String firstName;
  final String lastName;
  final String? phoneNumber;
  final List<String> roles;
  final List<String> scopes;

  /// True only when this sign-in just created the account, so a brand-new social user is offered
  /// the workspace-role step. A returning account is false and goes straight in.
  final bool newUser;

  const AuthResponse({
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
    required this.refreshToken,
    required this.userId,
    required this.email,
    required this.firstName,
    required this.lastName,
    this.phoneNumber,
    required this.roles,
    required this.scopes,
    this.newUser = false,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      accessToken: json['accessToken'] as String? ?? '',
      tokenType: json['tokenType'] as String? ?? 'Bearer',
      expiresIn: (json['expiresIn'] as num?)?.toInt() ?? 3600,
      refreshToken: json['refreshToken'] as String? ?? '',
      userId: json['userId']?.toString() ?? '',
      email: json['email'] as String? ?? '',
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String?,
      roles: List<String>.from(json['roles'] ?? []),
      scopes: List<String>.from(json['scopes'] ?? []),
      newUser: json['newUser'] as bool? ?? false,
    );
  }

  String get fullName => '$firstName $lastName'.trim();

  /// True for platform staff (admin / super-admin), by role or scope.
  bool get isAdmin {
    bool matches(String v) {
      final u = v.toUpperCase();
      return u == 'ADMIN' || u == 'SUPER_ADMIN';
    }

    return roles.any(matches) || scopes.any(matches);
  }
}

class LoginRequest {
  final String username;
  final String password;

  const LoginRequest({required this.username, required this.password});

  Map<String, dynamic> toJson() => {
        'username': username,
        'password': password,
      };
}

class RegistrationRequest {
  final String email;
  final String password;
  final String firstName;
  final String lastName;
  final String? phoneNumber;
  final String role;

  /// A company role joining an approved company already on the platform: a join request the
  /// company's admin approves.
  final String? organizationId;

  const RegistrationRequest({
    required this.email,
    required this.password,
    required this.firstName,
    required this.lastName,
    this.phoneNumber,
    this.role = 'BUYER',
    this.organizationId,
  });

  Map<String, dynamic> toJson() => {
        'email': email,
        'password': password,
        'firstName': firstName,
        'lastName': lastName,
        if (phoneNumber != null) 'phoneNumber': phoneNumber,
        'role': role,
        if (organizationId != null) 'organizationId': organizationId,
      };
}

/// Minimal buyer sign-up used from the purchase flow: full name + phone, the rest optional.
class QuickRegistrationRequest {
  final String fullName;
  final String phoneNumber;
  final String? email;
  final String? password;

  const QuickRegistrationRequest({
    required this.fullName,
    required this.phoneNumber,
    this.email,
    this.password,
  });

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'phoneNumber': phoneNumber,
        if (email != null && email!.isNotEmpty) 'email': email,
        if (password != null && password!.isNotEmpty) 'password': password,
      };
}
