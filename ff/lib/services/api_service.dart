import 'dart:convert';
import 'package:ff/models/support_item.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class ApiService {
  // Utilisez cette URL pour Android Emulator ou iOS Simulator
  static const String baseUrl = 'http://10.0.2.2:3000/api';
  static const String authPath = '/auth';

  // Ajouter ces méthodes à la classe ApiService
  static Future<List<dynamic>> getPendingUsers() async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/auth/pending-users'),
      headers: {'Authorization': 'Bearer $token'},
    );
    return _handleResponse(response)['data']['users'];
  }

  static Future<void> updateUserStatus(String userId, bool status) async {
    final token = await getToken();
    final response = await http.patch(
      Uri.parse('$baseUrl/auth/users/$userId/status'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'status': status}),
    );
    _handleResponse(response);
  }

  // Modifiez la méthode register
  Future<dynamic> register(Map<String, dynamic> userData, XFile? image) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl$authPath/register'),
        body: json.encode(userData),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode != 201) {
        // Vérifiez le code de statut exact
        throw Exception('Erreur serveur: ${response.body}');
      }

      return json.decode(response.body);
    } catch (e) {
      throw Exception('Échec de la connexion: ${e.toString()}');
    }
  }

  static Future<List<dynamic>> getAllUsers() async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/auth/users'),
      headers: {'Authorization': 'Bearer $token'},
    );
    return _handleResponse(response)['data']['users'];
  }

  Future<dynamic> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl$authPath/login'),
      body: json.encode({'email': email, 'password': password}),
      headers: {'Content-Type': 'application/json'},
    );
    return _handleResponse(response);
  }

  static dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return json.decode(response.body);
    } else {
      throw Exception('Erreur serveur: ${response.body}');
    }
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('accessToken', token);
  }

  // Ajoutez cette méthode statique
  static Future<void> removeToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('accessToken');
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  static Future<dynamic> getUserProfile() async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: {'Authorization': 'Bearer $token'},
    );
    return _handleResponse(response);
  }

  // Mettez à jour les URLs avec le bon chemin
  static Future<dynamic> updateProfile(Map<String, dynamic> data) async {
    final token = await getToken();
    final response = await http.patch(
      Uri.parse('$baseUrl/auth/profile'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'firstName': data['firstName'],
        'lastName': data['lastName'],
        'email': data['email'],
        'phoneNumber': data['phoneNumber'].toString(), // Conversion explicite
      }),
    );
    return _handleResponse(response);
  }

  static Future<String> uploadProfileImage(File image) async {
    final token = await getToken();
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/auth/upload-profile-image'),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      await http.MultipartFile.fromPath(
        'image', // Doit correspondre au nom dans multer
        image.path,
        contentType: MediaType('image', 'jpeg'),
      ),
    );

    final response = await request.send();
    return _handleResponse(await http.Response.fromStream(response));
  }

  static Future<dynamic> changePassword(
    String oldPassword,
    String newPassword,
  ) async {
    final token = await getToken();
    final response = await http.post(
      Uri.parse('$baseUrl/auth/change-password'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'oldPassword': oldPassword,
        'newPassword': newPassword,
      }),
    );
    return _handleResponse(response);
  }

  static Future<void> forgotPassword(String email) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/forgot-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    if (response.statusCode != 200) {
      throw Exception('Erreur lors de la demande de réinitialisation');
    }
  }

  // ====================================
  // Section TypeSupport
  // ====================================

  static Future<List<TypeSupport>> getAllTypeSupports() async {
    final response = await http.get(
      Uri.parse('$baseUrl/typeSupport/getAllTypeSupport'),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final dynamic rawData = data['rows'];
      final List<dynamic> rows = rawData as List? ?? []; // Gestion de null
      return rows.map((item) => TypeSupport.fromJson(item)).toList();
    } else {
      throw Exception('Failed to load supports: ${response.body}');
    }
  }

  static Future<TypeSupport> createTypeSupport({
    required String supportName,
    required String supportEmail,
    required XFile logoFile,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/typeSupport/createTypeSupport'),
    );

    request.fields['supportName'] = supportName;
    request.fields['supportEmail'] = supportEmail;

    request.files.add(
      await http.MultipartFile.fromPath(
        'files',
        logoFile.path,
        contentType: MediaType('image', 'jpeg'),
      ),
    );

    final response = await request.send();
    final body = await response.stream.bytesToString();
    final jsonResponse = jsonDecode(body);

    if (response.statusCode == 200) {
      final dynamic rawData = jsonResponse['rows'];
      final Map<String, dynamic> responseData =
          (rawData is Map<String, dynamic>) ? rawData : {};
      return TypeSupport.fromJson(responseData);
    } else {
      throw Exception('Failed to create support: ${jsonResponse['message']}');
    }
  }

  static Future<TypeSupport> updateTypeSupport({
    required String id,
    required String supportName,
    required String supportEmail,
    XFile? logoFile,
  }) async {
    final request = http.MultipartRequest(
      'PUT',
      Uri.parse('$baseUrl/typeSupport/updateTypeSupport'),
    );

    request.fields['_id'] = id;
    request.fields['supportName'] = supportName;
    request.fields['supportEmail'] = supportEmail;

    if (logoFile != null) {
      request.files.add(
        await http.MultipartFile.fromPath(
          'files',
          logoFile.path,
          contentType: MediaType('image', '*'),
        ),
      );
    }

    final response = await request.send();
    final body = await response.stream.bytesToString();
    final jsonResponse = jsonDecode(body);

    if (response.statusCode == 200) {
      // Correction ici 👇
      final dynamic rawData = jsonResponse['rows'];
      final Map<String, dynamic> responseData =
          (rawData is Map<String, dynamic>) ? rawData : {};
      return TypeSupport.fromJson(responseData);
    } else {
      throw Exception('Failed to update support: ${jsonResponse['message']}');
    }
  }

  static Future<void> deleteTypeSupport(String id) async {
    final response = await http.post(
      Uri.parse('$baseUrl/typeSupport/deleteTypeSupport'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'_id': id}),
    );

    if (response.statusCode != 200) {
      final error = jsonDecode(response.body);
      throw Exception('Delete failed: ${error['message']}');
    }
  }

  //////////////

  static Future<Map<String, dynamic>> getSiteDetails(String siteId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/contract/getSiteById/$siteId'),
    );
    return json.decode(response.body);
  }

  // api_service.dart
  static Future<void> addEquipmentToSite(
    String siteId,
    Map<String, dynamic> data,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/contract/addEquipment'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'siteId': siteId, 'equipment': data}),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to add equipment');
    }
  }

  static Future<void> deleteEquipment(
    String contractId,
    String siteId,
    String equipmentId,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/contract/deleteSite'),
      body: json.encode({
        '_id': equipmentId,
        'contractId': contractId,
        'siteId': siteId,
      }),
    );
  }

  static Future<void> updateSiteEquipment(
    String contractId,
    String siteId,
    Map<String, dynamic> equipment,
  ) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/api/contract/updateSite/$siteId'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'equipment': equipment, 'contractId': contractId}),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to update equipment');
    }
  }

  // api_service.dart
  static Future<List<TypeSupport>> getSupportsByContractId(
    String contractId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/contract/getSupportsByContractId/$contractId'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> rows = data['rows'] ?? [];
        return rows.map((item) => TypeSupport.fromJson(item)).toList();
      }
      throw Exception('Erreur ${response.statusCode}');
    } catch (e) {
      throw Exception('Échec récupération supports: ${e.toString()}');
    }
  }

  static Future<Map<String, String>> getHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static Future<Map<String, dynamic>> createHardEquipment({
    required String siteId,
    required String contractId,
    required String nomPice,
    required String SN,
    required String typeSupportId,
    required String startDateSupport,
    required String endDateSupport,
    required String endDateContract,
  }) async {
    final headers = await getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/equipment/createEquipment'),
      headers: headers,
      body: json.encode({
        'siteId': siteId,
        'contractId': contractId,
        'data': {
          'nomPice': nomPice,
          'SN': SN,
          'TypeSupport1': typeSupportId,
          'endDateContract': endDateContract,
          'startDateSupport1': startDateSupport,
          'endDateSupport1': endDateSupport,
        },
      }),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Échec de la création de l\'équipement');
    }
  }

  static Future<Map<String, dynamic>> createSoftEquipment({
    required String siteId,
    required String contractId,
    required String equipmentName, // or "name" if backend expects that
    required String version,
    required String constructure, // Confirm spelling matches backend
    required String typeSupportId,
    required String startDateSupport,
    required String endDateSupport,
    required String endDateContract,
  }) async {
    final headers = await getHeaders();

    final response = await http.post(
      Uri.parse('${ApiService.baseUrl}/equipmentsoft/createEquipmentSoft'),
      headers: headers,
      body: json.encode({
        'siteId': siteId,
        'contractId': contractId,
        'data': {
          'equipmentName': equipmentName,
          'version': version,
          'constructure': constructure,
          'TypeSupport': typeSupportId,
          'startDateSupport':
              DateFormat(
                'MM/dd/yyyy',
              ).parse(startDateSupport).toIso8601String(),
          'endDateSupport':
              DateFormat('MM/dd/yyyy').parse(endDateSupport).toIso8601String(),
          'endDateContract':
              DateFormat('MM/dd/yyyy').parse(endDateContract).toIso8601String(),
          'valid': true,
        },
      }),
    );

    final responseData = json.decode(response.body);

    if (response.statusCode == 200 && responseData['err'] == false) {
      return responseData;
    } else {
      throw Exception('Échec création soft: ${responseData['message']}');
    }
  }

  /////////////////////////////  Tickets  ///////////////////////////////////////
  // Remplacer la méthode createTicket
  static Future<Map<String, dynamic>> createTicket({
    required String title,
    required String description,
    required String clientId,
    required String equipmentId,
    required String contractId,
    required List<PlatformFile> files,
  }) async {
    final token = await getToken();
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/ticket/createTicket'),
    );

    // Ajouter les champs requis
    request.fields['title'] = title;
    request.fields['description'] = description;
    request.fields['clientId'] = clientId;
    request.fields['equipment'] = equipmentId;
    request.fields['contractId'] = contractId;

    // Ajouter les fichiers
    for (var file in files) {
      if (file.bytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'files',
            file.bytes!,
            filename: file.name,
          ),
        );
      } else if (file.path != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'files',
            file.path!,
            filename: file.name,
          ),
        );
      }
    }

    request.headers['Authorization'] = 'Bearer $token';

    try {
      final response = await request.send();
      final responseData = await response.stream.bytesToString();
      final jsonResponse = json.decode(responseData);

      if (response.statusCode == 200) {
        return jsonResponse;
      } else {
        throw Exception(jsonResponse['message'] ?? 'Échec création ticket');
      }
    } catch (e) {
      throw Exception('Erreur création ticket: $e');
    }
  }

  static Future<List<dynamic>> getAllTicketByContract(String contractId) async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/ticket/getAllTicketByContract/$contractId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = _handleResponse(response);
    return data['rows']; // Actual tickets from backend
  }

  // Add to ApiService class
  static Future<Map<String, dynamic>> updateTicket({
    required String ticketId,
    required String title,
    required String description,
    required String clientId,
    required String equipmentId,
    required List<PlatformFile> files,
  }) async {
    final token = await getToken();
    var request = http.MultipartRequest(
      'PUT',
      Uri.parse('$baseUrl/ticket/updateTicket'),
    );

    request.headers['Authorization'] = 'Bearer $token';
    request.fields['_id'] = ticketId;
    request.fields['title'] = title;
    request.fields['description'] = description;
    request.fields['clientId'] = clientId;
    request.fields['equipment'] = equipmentId;

    for (var file in files) {
      if (file.bytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'files',
            file.bytes!,
            filename: file.name,
          ),
        );
      } else if (file.path != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'files',
            file.path!,
            filename: file.name,
          ),
        );
      }
    }

    try {
      final response = await request.send();
      final responseData = await response.stream.bytesToString();
      final jsonResponse = json.decode(responseData);

      if (response.statusCode == 200) {
        return jsonResponse;
      } else {
        throw Exception(jsonResponse['message'] ?? 'Failed to update ticket');
      }
    } catch (e) {
      throw Exception('Error updating ticket: $e');
    }
  }

  static Future<void> deleteTicket(String ticketId, String description) async {
    final token = await getToken();
    final response = await http.put(
      Uri.parse('$baseUrl/ticket/deleteTicket'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'id': ticketId, 'description': description}),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to delete ticket: ${response.body}');
    }
  }

  static Future<List<dynamic>> getAllTicketByClient(String clientId) async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/ticket/getAllTicketByClient/$clientId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = _handleResponse(response);
    return data['rows'];
  }

  static Future<List<dynamic>> getAllTicketByClientManager(
    String clientId,
  ) async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/ticket/getAllTicketByClientManager/$clientId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = _handleResponse(response);
    return data['rows'];
  }

  static Future<List<dynamic>> getClientEquipments(String clientId) async {
    final token = await getToken();
    print('Token utilisé: $token');
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/contract/getListEquipmentByMultipleContract'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'clientID': clientId}), // "clientID" exactement
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['rows'] ?? [];
      } else {
        // Ajouter un log détaillé
        print('Erreur ${response.statusCode}: ${response.body}');
        throw Exception('Erreur ${response.statusCode}');
      }
    } catch (e) {
      print('Erreur API: ${e.toString()}');
      throw Exception('Erreur: ${e.toString()}');
    }
  }

  static Future<List<Map<String, dynamic>>> getAllTicketByTech(
    String techId,
  ) async {
    try {
      final token = await getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/ticket/getAllTicketByTech/$techId'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        // Extract tickets from the response based on your backend structure
        if (data['err'] == false && data['rows'] is List) {
          return List<Map<String, dynamic>>.from(data['rows']);
        } else if (data['success'] == true && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        } else {
          throw Exception('Unexpected response format: ${response.body}');
        }
      } else {
        throw Exception(
          'Failed to load tickets: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      throw Exception('Error fetching tickets for technician: ${e.toString()}');
    }
  }

  //************************* assign ticket *************/

static Future<List<Map<String, dynamic>>> getContractTechnicians(String contractId, String token) async {
  try {
    // Correction de l'URL avec le bon endpoint
    final url = '$baseUrl/contract/getContractTechnicians/$contractId'; 
    print('[DEBUG] Technician URL: $url');

    final response = await http.get(
      Uri.parse(url),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return List<Map<String, dynamic>>.from(data['rows']);
    } else {
      throw Exception('Failed with status: ${response.statusCode}');
    }
  } catch (e) {
    print('[ERROR] getContractTechnicians: $e');
    rethrow;
  }
} 
static Future<void> assignTicket(String ticketId, List<String> technicianIds, String token) async {
  final response = await http.put(
    Uri.parse('$baseUrl/ticket/assignTicket'),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    },
    body: json.encode({
      '_id': ticketId,  // Utilisez '_id' au lieu de 'id'
      'technicienIds': technicianIds
    }),
  );

  if (response.statusCode != 200) {
    final error = json.decode(response.body);
    throw Exception('Assignation échouée: ${error['message']}');
  }
}



  //************************* manage ticket *************/
  static Future<void> manageTicket(String ticketId, String techId) async {
    final token = await getToken();
    final response = await http.put(
      Uri.parse('$baseUrl/ticket/manageTicket'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'_id': ticketId, 'technicienId': techId}),
    );
    _handleResponse(response);
  }

  //===================== Dashboard =========================
  static Future<Map<String, dynamic>> getDashboardStats() async {
    final token = await getToken();
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/ticket/getAllTicketsDashboard'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({'userAuthority': 'admin', 'role': 'admin'}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // Debug print to see what backend returns
        print('Dashboard stats: $data');
        return data;
      } else {
        throw Exception('Failed to load stats: ${response.statusCode}');
      }
    } catch (e) {
      print('API Error: $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> getTopTechnicians() async {
    final token = await getToken();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/ticket/topTechnicians'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['rows'] ?? [];
      } else {
        throw Exception(
          'Failed to load top technicians: ${response.statusCode}',
        );
      }
    } catch (e) {
      print('API Error (getTopTechnicians): $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> getRecentTickets() async {
    final token = await getToken();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/ticket/recentStatusUpdated'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['rows'] ?? [];
      } else {
        throw Exception(
          'Failed to load recent tickets: ${response.statusCode}',
        );
      }
    } catch (e) {
      print('API Error (getRecentTickets): $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> getTicketsByDate(DateTime date) async {
    final token = await getToken();
    try {
      final formattedDate = DateFormat('yyyy-MM-dd').format(date);
      final response = await http.post(
        Uri.parse('$baseUrl/ticket/byDate'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({'date': formattedDate}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['rows'] ?? [];
      } else {
        throw Exception('Failed to load tickets: ${response.statusCode}');
      }
    } catch (e) {
      print('API Error (getTicketsByDate): $e');
      rethrow;
    }
  }

/////////////////////////////////////


static Future<Map<String, dynamic>> createUserByAdmin({
  required String email,
  required String firstName,
  required String lastName,
  required String phone,
  required String role,
}) async {
  final token = await getToken();
  final response = await http.post(
    Uri.parse('$baseUrl/user/createUser'),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    },
    body: jsonEncode({
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'phoneNumber': phone,
      'role': role,
    }),
  );
  return _handleResponse(response);
}


static Future<void> updateTeamLeader({
  required String contractId,
  required String technicianId,
  required bool isTeamLeader,
}) async {
  final token = await getToken();
  final response = await http.post(
    Uri.parse('$baseUrl/contract/updateTeamLeader'),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    },
    body: jsonEncode({
      'contractId': contractId,
      'technicianId': technicianId,
      'isTeamLeader': isTeamLeader,
    }),
  );

  if (response.statusCode != 200) {
    throw Exception('Failed to update team leader');
  }
}


////////******//////////// */

static Future<bool> isUserTeamLeader(String contractId, String userId) async {
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/ticket/isTeamLeader/$contractId/$userId'),
      headers: await getHeaders(),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body)['isTeamLeader'];
    }
    return false;
  } catch (e) {
    print('Team leader check error: $e');
    return false;
  }
}





  //====================== rapport pdf tickets =========================
  static Future<Map<String, dynamic>> createRapport({
    required String ticketId,
    required String motif,
    required String tasks,
    required String startDate,
    required String startTime,
    required String endDate,
    required String endTime,
    required String followUp,
    required String interventionType,
    required String userId, // Add this
  }) async {
    try {
      final token = await getToken();
      final response = await http.post(
        Uri.parse('$baseUrl/ticket/createRapport'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'ticketId': ticketId,
          'motif': motif,
          'tasks': tasks,
          'startDate': startDate,
          'startTime': startTime,
          'endDate': endDate,
          'endTime': endTime,
          'followUp': followUp,
          'typeIntervention': interventionType,
          'userId': userId, // Add this
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final errorBody = json.decode(response.body);
        throw Exception(errorBody['message'] ?? 'Failed to create rapport');
      }
    } catch (e) {
      // Add more specific error messages
      if (e is SocketException) {
        throw Exception('Network error: Unable to connect to server');
      } else if (e is FormatException) {
        throw Exception('Data format error: Invalid server response');
      } else {
        rethrow;
      }
    }
  }

  static Future<Map<String, dynamic>> getTicketDetails(String ticketId) async {
    final token = await getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/ticket/getTicketById/$ticketId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return json.decode(response.body)['rows'];
    } else {
      throw Exception('Failed to load ticket details');
    }
  }

  static Future<void> deleteRapport(String rapportId, String ticketId) async {
    final token = await getToken();
    final response = await http.post(
      Uri.parse('$baseUrl/ticket/deleteRapport'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'rapportId': rapportId, 'ticketId': ticketId}),
    );

    _handleResponse(response);
  }


static Future<List<dynamic>> getUserNotifications(String userId) async {
  final token = await getToken();
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/notification/getUserNotifications/$userId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['rows'] ?? [];
    } else {
      throw Exception('Failed to load notifications: ${response.statusCode}');
    }
  } catch (e) {
    print('Error fetching notifications: $e');
    rethrow;
  }
}

static Future<void> markNotificationAsRead(String notificationId) async {
  final token = await getToken();
  await http.post(
    Uri.parse('$baseUrl/notification/markOneAsRead'),
    headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    },
    body: jsonEncode({'notificationId': notificationId}),
  );
}

static Future<void> clearAllNotifications(String userId) async {
  final token = await getToken();
  await http.delete(
    Uri.parse('$baseUrl/notification/clearAll/$userId'),
    headers: {'Authorization': 'Bearer $token'},
  );
}

 static IO.Socket? _socket;

  static void initSocket(String token) {
    _socket = IO.io(
      baseUrl,
      IO.OptionBuilder()
        .setTransports(['websocket'])
        .enableAutoConnect()
        .setExtraHeaders({'Authorization': 'Bearer $token'})
        .build(),
    );

    _socket!.onConnect((_) => print('Socket connected'));
    _socket!.onDisconnect((_) => print('Socket disconnected'));
  }

  static void listenForNotifications(void Function(dynamic) callback) {
    _socket?.on('new-notification', callback);
  }

  static void disposeSocket() {
    _socket?.disconnect();
    _socket = null;
  }




}
