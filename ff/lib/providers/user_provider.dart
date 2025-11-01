import 'package:ff/models/user_model.dart';
import 'package:ff/services/api_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:io';

class UserProvider with ChangeNotifier {
  File? _profileImage;
  UserModel _user = UserModel.empty();
  String? _profileImageUrl;
  String _firstName = '';

  String get firstName => _firstName;

  set firstName(String value) {
    _firstName = value;
    notifyListeners();
  }

  String _email = '';

  String get email => _email;

  set email(String value) {
    _email = value;
    notifyListeners();
  }

  UserModel get userData => _user;
  String? get profileImageUrl => _profileImageUrl;
  File? get profileImage => _profileImage;

  Future<void> loadProfile() async {
    try {
      final response = await ApiService.getUserProfile();
      final userData = response['data']['user'];

      _user = UserModel.fromJson({
        '_id': userData['id'],
        'firstName': userData['firstName'],
        'lastName': userData['lastName'],
        'email': userData['email'],
        'phoneNumber': userData['phoneNumber'],
        'authority': userData['authority'],
        'image': userData['image'],
      });

      _profileImageUrl = _user.image?['path'];
      notifyListeners();
    } catch (e) {
      print('Erreur chargement profil: ${e.toString()}');
      throw Exception('Failed to load profile');
    }
  }

  // user_provider.dart
  void updateUserData(Map<String, dynamic> newData) {
    _user = UserModel(
      id: _user.id,
      firstName: newData['firstName'] ?? _user.firstName,
      lastName: newData['lastName'] ?? _user.lastName,
      email: newData['email'] ?? _user.email,
      phoneNumber: newData['phoneNumber'] ?? _user.phoneNumber,
    );
    notifyListeners();
  }

  void updateProfileImageUrl(String url) {
    _profileImageUrl = url;
    notifyListeners();
  }

  void updateProfileImage(File image) {
    _profileImage = image;
    notifyListeners();
  }

  void clearUserData() {
    _firstName = '';
    _email = '';
    notifyListeners();
  }
}

extension on Map<String, dynamic>? {
  String? get path => this?['path'] as String?;
}
