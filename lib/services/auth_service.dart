import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

class AuthUser {
  final int id;
  final String email;
  final String fullName;
  final String role;

  AuthUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
  });

  bool get isAdmin => role == 'admin';

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] ?? 0,
      email: json['email'] ?? '',
      fullName: json['full_name'] ?? '',
      role: json['role'] ?? 'user',
    );
  }
}

class AuthService extends ChangeNotifier {
  static const String _baseUrl =
      'https://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai';

  String? _token;
  AuthUser? _user;
  bool _loading = false;

  String? get token => _token;
  AuthUser? get user => _user;
  bool get isLoggedIn => _token != null && _user != null;
  bool get isAdmin => _user?.isAdmin ?? false;
  bool get loading => _loading;

  Future<String?> login(String email, String password) async {
    _loading = true;
    notifyListeners();
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        _token = data['token'];
        _user = AuthUser.fromJson(data['user']);
        notifyListeners();
        return null;
      } else {
        final detail = jsonDecode(res.body)['detail'] ?? 'Login failed';
        return detail;
      }
    } catch (e) {
      return 'Connection error: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<String?> register(String email, String password, String fullName) async {
    _loading = true;
    notifyListeners();
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
          'full_name': fullName,
        }),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        _token = data['token'];
        _user = AuthUser.fromJson(data['user']);
        notifyListeners();
        return null;
      } else {
        final detail = jsonDecode(res.body)['detail'] ?? 'Registration failed';
        return detail;
      }
    } catch (e) {
      return 'Connection error: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<String?> sendResetCode(String email) async {
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/auth/forgot-password/send-code'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      );
      if (res.statusCode == 200) return null;
      final detail = jsonDecode(res.body)['detail'] ?? 'Failed to send code';
      return detail;
    } catch (e) {
      return 'Connection error: $e';
    }
  }

  Future<String?> verifyCodeAndReset(
      String email, String code, String newPassword) async {
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/auth/forgot-password/verify-code'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'code': code,
          'new_password': newPassword,
        }),
      );
      if (res.statusCode == 200) return null;
      final detail = jsonDecode(res.body)['detail'] ?? 'Verification failed';
      return detail;
    } catch (e) {
      return 'Connection error: $e';
    }
  }

  void logout() {
    _token = null;
    _user = null;
    notifyListeners();
  }
}
