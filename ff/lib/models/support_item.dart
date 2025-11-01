import 'dart:convert';
import '../services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class TypeSupport {
  final String id;
  final String supportName;
  final String? supportEmail; // Rendre nullable
  final String? logoUrl;
  final XFile? logoFile;

  TypeSupport({
    required this.id,
    required this.supportName,
    this.supportEmail, // Retirer 'required'
    this.logoUrl,
    this.logoFile,
  });

  factory TypeSupport.fromJson(Map<String, dynamic> json) => TypeSupport(
    id: json['_id'] ?? json['id'],
    supportName: json['supportName'],
    supportEmail: json['supportEmail'] ?? '', // Valeur par défaut si absent
    logoUrl: json['logo']?['path'],
  );

  get supportId => null;

  static Future<TypeSupport> getById(String id) async {
    final response = await http.get(
      Uri.parse('${ApiService.baseUrl}/typeSupport/$id'), // Maintenant reconnu
      headers: await ApiService.getHeaders(),
    );
    if (response.statusCode == 200) {
      return TypeSupport.fromJson(json.decode(response.body));
    } else {
      throw Exception('Support non trouvé');
    }
  }
}
