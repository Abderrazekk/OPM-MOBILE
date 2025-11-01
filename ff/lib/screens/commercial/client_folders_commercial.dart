import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';
import 'dart:io';
import 'dart:convert';
import 'package:intl/intl.dart';
import '../widgets/app_navigation_commercial.dart';
import '../widgets/header.dart';
import 'folder_detail_commercial.dart';

class ClientFoldersCommercialScreen extends StatefulWidget {
  static const routeName = '/client-folders';
  const ClientFoldersCommercialScreen({super.key});

  @override
  State<ClientFoldersCommercialScreen> createState() =>
      _ClientFoldersCommercialScreenState();
}

class _ClientFoldersCommercialScreenState
    extends State<ClientFoldersCommercialScreen> {
  Color _selectedColor = const Color(0xFFE57373);
  final TextEditingController _folderNameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _folders = [];
  bool _isLoading = true;
  String _searchQuery = '';
  final String _apiUrl = "http://10.0.2.2:3000/api/folder";

  List<Map<String, dynamic>> get _filteredFolders {
    if (_searchQuery.isEmpty) return _folders;
    return _folders
        .where(
          (folder) =>
              folder['name'].toLowerCase().contains(_searchQuery.toLowerCase()),
        )
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _fetchFolders();
  }

  Future<void> _fetchFolders() async {
    try {
      final response = await http.get(Uri.parse('$_apiUrl/getAllFolders'));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _folders = List<Map<String, dynamic>>.from(data['rows']);
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to load folders');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorSnackbar(e.toString());
    }
  }

  Future<void> _updateFolder(
    String folderId,
    Map<String, dynamic> newData,
    XFile? newImage,
  ) async {
    var request = http.MultipartRequest(
      'PUT',
      Uri.parse('$_apiUrl/updateFolder'),
    );

    request.fields['_id'] = folderId;
    request.fields['name'] = newData['name'];
    request.fields['colorfoldr'] = _colorToHex(newData['color']);

    if (newImage != null) {
      final mimeType = lookupMimeType(newImage.path);
      request.files.add(
        await http.MultipartFile.fromPath(
          'files',
          newImage.path,
          contentType: mimeType != null ? MediaType.parse(mimeType) : null,
        ),
      );
    }

    try {
      final response = await request.send();
      final resBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        _fetchFolders();
      } else {
        throw Exception(json.decode(resBody)['message']);
      }
    } catch (e) {
      _showErrorSnackbar(e.toString());
    }
  }

  String _colorToHex(Color color) {
    // ignore: deprecated_member_use
    return '#${color.value.toRadixString(16).padLeft(8, '0').substring(2)}';
  }

  Color _hexToColor(String hex) {
    return Color(int.parse(hex.replaceFirst('#', '0xFF')));
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return Header(title: 'Client Folders');
  }

  Widget _buildFolderList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              labelText: 'Search folders',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (value) => setState(() => _searchQuery = value),
          ),
        ),
        Expanded(
          child:
              _filteredFolders.isEmpty
                  ? Center(
                    child: Text(
                      _searchQuery.isEmpty
                          ? 'No folders yet!\nTap + to create one'
                          : 'No folders found',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge?.copyWith(color: Colors.grey),
                    ),
                  )
                  : RefreshIndicator(
                    onRefresh: _fetchFolders,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 20,
                      ),
                      itemCount: _filteredFolders.length,
                      itemBuilder: (context, index) => _buildFolderItem(index),
                    ),
                  ),
        ),
      ],
    );
  }

  Widget _buildFolderItem(int index) {
    final folder = _filteredFolders[index];
    final color = _hexToColor(folder['colorfoldr']);
    final textColor = _getTextColor(color);
    final logo = folder['logo'] is Map<String, dynamic> ? folder['logo'] : null;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (context) => FolderDetailCommercialScreen(
                  folderName: folder['name'],
                  folderId: folder['_id'],
                ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 12,
              spreadRadius: 1,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    folder['name'],
                    style: TextStyle(
                      color: textColor,
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${folder['nbrContrat']} Contract${folder['nbrContrat'] != 1 ? 's' : ''}',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          DateFormat(
                            'MMM dd, yyyy',
                          ).format(DateTime.parse(folder['creationDate'])),
                          style: TextStyle(
                            color: textColor.withOpacity(0.9),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: textColor.withOpacity(0.3),
                        width: 2,
                      ),
                      image:
                          logo != null && logo['path'] != null
                              ? DecorationImage(
                                image: NetworkImage(logo['path']),
                                fit: BoxFit.cover,
                              )
                              : null,
                      color: logo == null ? textColor.withOpacity(0.15) : null,
                    ),
                    child:
                        logo == null
                            ? Center(
                              child: Text(
                                '${folder['nbrContrat']}',
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                            : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getTextColor(Color backgroundColor) {
    return backgroundColor.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;
  }

  Widget _buildColorPicker(
    Color selectedColor,
    ValueChanged<Color> onColorChanged,
  ) {
    return BlockPicker(
      pickerColor: selectedColor,
      onColorChanged: onColorChanged,
      availableColors: const [
        Color.fromARGB(255, 255, 0, 0),
        Color.fromARGB(255, 72, 54, 214),
        Color(0xFF00B894),
        Color.fromARGB(255, 247, 210, 0),
        Color(0xFFE84393),
        Color(0xFF0984E3),
        Color.fromARGB(255, 255, 94, 0),
        Color.fromARGB(255, 0, 0, 0),
      ],
    );
  }

  @override
  void dispose() {
    _folderNameController.dispose();
    _searchController.dispose(); // Dispose search controller
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(),
      drawer: AppNavigationCommercial(
        currentRoute: ClientFoldersCommercialScreen.routeName,
      ),
      body: _buildFolderList(),
    );
  }
}
