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
import '../widgets/app_navigation_pmo.dart';
import '../widgets/Header.dart';
import 'folder_detail_pmo.dart';

class ClientFoldersPmoScreen extends StatefulWidget {
  static const routeName = '/client-folders';
  const ClientFoldersPmoScreen({super.key});

  @override
  State<ClientFoldersPmoScreen> createState() => _ClientFoldersPmoScreenState();
}

class _ClientFoldersPmoScreenState extends State<ClientFoldersPmoScreen> {
  Color _selectedColor = const Color(0xFFE57373);
  final TextEditingController _folderNameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _folders = [];
  int _currentPage = 1;
  final int _foldersPerPage = 5;
  bool _isLoading = true;
  String _searchQuery = '';
  final String _apiUrl = "http://10.0.2.2:3000/api/folder";

  List<Map<String, dynamic>> get _filteredFolders {
    if (_searchQuery.isEmpty) {
      // Apply pagination to all folders when not searching
      final startIndex = (_currentPage - 1) * _foldersPerPage;
      final endIndex = startIndex + _foldersPerPage;
      return _folders.sublist(
        startIndex.clamp(0, _folders.length),
        endIndex.clamp(0, _folders.length),
      );
    } else {
      // Don't paginate search results
      return _folders
          .where(
            (folder) => folder['name'].toLowerCase().contains(
              _searchQuery.toLowerCase(),
            ),
          )
          .toList();
    }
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
          _currentPage = 1; // Reset to first page when loading new data
        });
      } else {
        throw Exception('Failed to load folders');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorSnackbar(e.toString());
    }
  }

  Future<void> _createFolder(
    Map<String, dynamic> folderData,
    XFile? image,
  ) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$_apiUrl/createFolder'),
    );

    request.fields['name'] = folderData['name'];
    request.fields['colorfoldr'] = _colorToHex(folderData['color']);

    if (image != null) {
      final mimeType = lookupMimeType(image.path);
      request.files.add(
        await http.MultipartFile.fromPath(
          'files', // Must match backend expectation
          image.path,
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

  Future<void> _deleteFolder(String folderId) async {
    try {
      final response = await http.post(
        Uri.parse('$_apiUrl/deleteFolder'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'_id': folderId}),
      );

      if (response.statusCode == 200) {
        _fetchFolders();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Folder deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception(json.decode(response.body)['message']);
      }
    } catch (e) {
      _showErrorSnackbar(e.toString());
    }
  }

  void _nextPage() {
    if ((_currentPage * _foldersPerPage) < _folders.length) {
      setState(() {
        _currentPage++;
      });
    }
  }

  void _previousPage() {
    if (_currentPage > 1) {
      setState(() {
        _currentPage--;
      });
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
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
                _currentPage = 1;
              });
            },
          ),
        ),
        // Add this new widget for folder count display
        Padding(
          padding: const EdgeInsets.only(bottom: 16.0, left: 16.0, right: 16.0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _getFolderCountText(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Colors.black,
          fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Expanded(
          child:
              _filteredFolders.isEmpty
                  ? Center(
                    child: Text(
                      _searchQuery.isEmpty
                          ? 'No folders yet! Tap + to create one'
                          : 'No folders found',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge?.copyWith(color: Colors.grey),
                    ),
                  )
                  : RefreshIndicator(
                    onRefresh: _fetchFolders,
                    child: Column(
                      children: [
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 20,
                            ),
                            itemCount: _filteredFolders.length,
                            itemBuilder:
                                (context, index) => _buildFolderItem(index),
                          ),
                        ),
                        if (_folders.length > _foldersPerPage &&
                            _searchQuery.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_back),
                                  onPressed: _previousPage,
                                  color: _currentPage > 1 ? null : Colors.grey,
                                ),
                                Text(
                                  'Page $_currentPage',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_forward),
                                  onPressed: _nextPage,
                                  color:
                                      (_currentPage * _foldersPerPage) <
                                              _folders.length
                                          ? null
                                          : Colors.grey,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
        ),
      ],
    );
  }

  String _getFolderCountText() {
    final totalFolders =
        _searchQuery.isEmpty ? _folders.length : _filteredFolders.length;

    if (totalFolders == 0) {
      return 'No folders found';
    } else if (totalFolders == 1) {
      return '1 folder only';
    } else {
      return '$totalFolders folders found';
    }
  }

  Future<void> _confirmDelete(String folderId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete Folder'),
            content: const Text('Are you sure you want to delete this folder?'),
            actions: [
                TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.blue),
                ),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      try {
        await _deleteFolder(folderId);
      } catch (e) {
        _showErrorSnackbar(e.toString());
      }
    }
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
                (context) => FolderDetailPmoScreen(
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
                  Row(
                    children: [
                      _buildActionButton(
                        icon: Icons.edit,
                        color: textColor,
                        onPressed: () => _showEditDialog(folder),
                      ),
                      _buildActionButton(
                        icon: Icons.delete,
                        color: textColor,
                        onPressed: () => _confirmDelete(folder['_id']),
                      ),
                    ],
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

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      icon: Icon(icon, color: color),
      onPressed: onPressed,
      splashRadius: 20,
    );
  }

  Color _getTextColor(Color backgroundColor) {
    return backgroundColor.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;
  }

  void _showEditDialog(Map<String, dynamic> folder) {
    XFile? selectedImage;
    final nameController = TextEditingController(text: folder['name']);
    Color selectedColor = _hexToColor(folder['colorfoldr']);
    String? errorMessage;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setModalState) {
          return AlertDialog(
            title: const Text('Edit Folder'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Text(
                        errorMessage!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Folder Name',
                      prefixIcon: Icon(Icons.folder),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildColorPicker(selectedColor, (color) {
                    setModalState(() => selectedColor = color);
                  }),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.image),
                    label: Text(
                      selectedImage != null
                          ? 'Image Selected'
                          : 'Change Folder Image',
                    ),
                    onPressed: () async {
                      final pickedFile = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                      );
                      if (pickedFile != null) {
                        setModalState(() {
                          selectedImage = pickedFile;
                        });
                      }
                    },
                  ),
                  if (selectedImage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: kIsWeb
                          ? Image.network(
                              selectedImage!.path,
                              height: 100,
                              fit: BoxFit.cover,
                            )
                          : Image.file(
                              File(selectedImage!.path),
                              height: 100,
                              fit: BoxFit.cover,
                            ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.red,
                ),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () async {
                  if (nameController.text.isEmpty) {
                    setModalState(() {
                      errorMessage = 'All fields are required';
                    });
                    return;
                  }
                  await _updateFolder(folder['_id'], {
                    'name': nameController.text,
                    'color': selectedColor,
                  }, selectedImage);
                  // ignore: use_build_context_synchronously
                  Navigator.pop(context);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildColorPicker(
    Color selectedColor,
    ValueChanged<Color> onColorChanged,
  ) {
    return Column(
      children: [
        ColorPicker(
          pickerColor: selectedColor,
          onColorChanged: onColorChanged,
          enableAlpha: false, // turn off opacity slider if you like
          displayThumbColor: true, // show thumb with current color
          showLabel: false,
          pickerAreaHeightPercent: 0.7, // make the color wheel big
        ),
        SizedBox(
          height: 30,
          child: Slider(
            value: HSVColor.fromColor(selectedColor).value,
            onChanged: (value) {
              final hsv = HSVColor.fromColor(selectedColor).withValue(value);
              onColorChanged(hsv.toColor());
            },
            activeColor: Colors.black, // Set the active line color to black
            inactiveColor: Colors.black26, // Optionally, set the inactive line color
          ),
        ),
      ],
    );
  }

  void _showAddFolderSheet(BuildContext context) {
    XFile? selectedImage;
    String? errorMessage;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Container(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'New Folder',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 24),
                    if (errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Text(
                          errorMessage!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    TextFormField(
                      controller: _folderNameController,
                      decoration: const InputDecoration(
                        labelText: 'Folder Name',
                        prefixIcon: Icon(Icons.folder),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildColorPicker(_selectedColor, (color) {
                      setModalState(() => _selectedColor = color);
                    }),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.image, color: Colors.black),
                      label: const Text(
                        'Pick Folder Image',
                        style: TextStyle(color: Colors.black),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.black,
                        side: const BorderSide(color: Colors.black),
                      ),
                      onPressed: () async {
                        final pickedFile = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                        );
                        if (pickedFile != null) {
                          setModalState(() {
                            selectedImage = pickedFile;
                          });
                        }
                      },
                    ),
                    if (selectedImage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: kIsWeb
                            ? Image.network(
                                selectedImage!.path,
                                height: 100,
                                fit: BoxFit.cover,
                              )
                            : Image.file(
                                File(selectedImage!.path),
                                height: 100,
                                fit: BoxFit.cover,
                              ),
                      ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: FilledButton(
                            onPressed: () async {
                              if (_folderNameController.text.isEmpty ||
                                  selectedImage == null) {
                                setModalState(() {
                                  errorMessage = 'All fields are required';
                                });
                                return;
                              }
                              await _createFolder({
                                'name': _folderNameController.text,
                                'color': _selectedColor,
                              }, selectedImage);
                              // ignore: use_build_context_synchronously
                              Navigator.pop(context);
                              _folderNameController.clear();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: _selectedColor,
                            ),
                            child: Text(
                              'Create',
                              style: TextStyle(
                                color: _getTextColor(_selectedColor),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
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
      drawer: AppNavigationPmo(currentRoute: ClientFoldersPmoScreen.routeName),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddFolderSheet(context),
        backgroundColor: _selectedColor,
        child: Icon(Icons.add, color: _getTextColor(_selectedColor)),
      ),
      body: _buildFolderList(),
    );
  }
}
