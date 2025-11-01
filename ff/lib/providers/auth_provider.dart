import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class AuthProvider with ChangeNotifier {
  String? _token;
  String? _role;
 String? _userId;
   bool _isTeamLeader = false;
  Map<String, dynamic>? _userData; // Add this to store user data
 Map<String, bool> _teamLeaderStatus = {};
  String? get token => _token;
  String? get role => _role;
  String? get userId => _userId;
  Map<String, dynamic>? get userData => _userData; // Add getter for user data
  bool get isTeamLeader => _isTeamLeader;

  Future<void> login(String email, String password) async {
    final response = await ApiService().login(email, password);
    _token = response['data']['accessToken'];
    _role = response['data']['user']['role'];
     _userId = response['data']['user']['id'];
    _userData = response['data']['user']; // Store user data
    _isTeamLeader = response['data']['user']['isTeamLeader'] ?? false; 
    await ApiService.saveToken(_token!);
    
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _role = null;
    _userId = null;
    _userData = null; // Clear user data
    await ApiService.removeToken();
    notifyListeners();
  }

  Future<void> register(Map<String, dynamic> userData) async {
    final response = await ApiService().register(userData, null);
    if (response['success']) {
      // Handle response
    } else {
      throw Exception(response['message']);
    }
  }

  Future<void> autoLogin() async {
    _token = await ApiService.getToken();
    if (_token != null) {
      try {
        final userResponse = await ApiService.getUserProfile();
        _userData = userResponse['data']['user']; // Store user data
        _userId = userResponse['data']['user']['id']; // Stockage correct
        _role = userResponse['data']['user']['role'];
        _isTeamLeader = userResponse['data']['user']['isTeamLeader'] ?? false;
      } catch (e) {
        print('Error fetching user profile: $e');
      }
    }
    notifyListeners();
  }

  void updateTeamLeaderStatus(String contractId, bool isTeamLeader) {
    _teamLeaderStatus[contractId] = isTeamLeader;
    notifyListeners();
  }
   Future<String> getToken() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('accessToken') ?? '';  // 'accessToken' au lieu de 'token'
}


  // Vérifier le statut
  bool isTeamLeaderForContract(String contractId) {
    return _teamLeaderStatus[contractId] ?? false;
  }
}

