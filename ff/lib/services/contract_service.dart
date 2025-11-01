import 'dart:convert';
import 'package:http/http.dart' as http;

class ContractService {
  static const String baseUrl = 'http://10.0.2.2:3000/api/contract';

  static Future<Map<String, dynamic>> createContract({
    required String folderId,
    required String name,
    required String type,
    required String nature,
    required DateTime startDate,
    required DateTime endDate,
    required String sla,
    String? dueDate,
    String? jourInfogerance,
    required String idSupport,
    required String listTypeSupport,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/createContract'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'folderID': folderId,
          'data': {
            'name': name,
            'type': type,
            'nature': nature,
            'startDate': startDate.toIso8601String(),
            'endDate': endDate.toIso8601String(),
            'sla': sla,
            'dueDate': dueDate,
            'jourInfogerance': jourInfogerance,
            'listTypeSupport': listTypeSupport,
            'idSupport': idSupport,
          },
        }),
      );

      final responseBody = jsonDecode(response.body);

      if (response.statusCode != 200 || responseBody['err'] == true) {
        throw Exception(responseBody['message'] ?? 'Failed to create contract');
      }

      return responseBody;
    } on http.ClientException catch (e) {
      throw Exception('Network error: ${e.message}');
    } on FormatException {
      throw Exception('Invalid server response format');
    } catch (e) {
      throw Exception('Failed to create contract: ${e.toString()}');
    }
  }

  static Future<Map<String, dynamic>> updateContract({
    required String contractId,
    required String newName,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/updateContract'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'_id': contractId, 'id': contractId, 'name': newName}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to update contract');
    }
  }

  static Future<Map<String, dynamic>> deleteContract({
    required String contractId,
    required String folderId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/deleteContract'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'_id': contractId, 'folderId': folderId}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to delete contract');
    }
  }
}
