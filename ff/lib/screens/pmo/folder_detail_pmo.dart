import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../widgets/Header.dart';
import 'contract_details_pmo.dart';
import '../../services/contract_service.dart';
import '../admin/site_information.dart';
import '../admin/map_selector_screen.dart';
import '../../models/support_item.dart';
import '../../services/api_service.dart';
import '../admin/folder_detail.dart' show Site, Contract; // Import Site and Contract from admin/folder_detail.dart

class ContractSelectionState {
  String? selectedSiteId;
  ContractSelectionState();
}

class FolderDetailPmoScreen extends StatefulWidget {
  static const routeName = '/folder-detail';
  final String folderName;
  final String folderId;

  const FolderDetailPmoScreen({
    super.key,
    required this.folderName,
    required this.folderId,
  });

  @override
  State<FolderDetailPmoScreen> createState() => _FolderDetailPmoScreenState();
}

class _FolderDetailPmoScreenState extends State<FolderDetailPmoScreen> {
  List<Contract> contracts = [];
  Contract? selectedContract;
  final TextEditingController _contractController = TextEditingController();
  final TextEditingController _siteController = TextEditingController();
  bool _isLoading = false;
  final TextEditingController _typeController = TextEditingController();
  final TextEditingController _natureController = TextEditingController();
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  final TextEditingController _slaController = TextEditingController();
  final TextEditingController _dueDateController = TextEditingController();
  final TextEditingController _jourInfogeranceController =
      TextEditingController();
  final TextEditingController _supportIdController = TextEditingController();
  String? selectedTypeSupportId;
  List<TypeSupport> typeSupports = [];
  List<File> _selectedFiles = [];
  final _uploadFormKey = GlobalKey<FormState>();
  String? _selectedFileCategory;
  List<Map<String, dynamic>> _contractFiles = [];
  bool _loadingFiles = false;
  final Map<String, ContractSelectionState> _contractSelectionMap = {};

  @override
  void initState() {
    super.initState();
    _loadContracts();
    _loadTypeSupports();
  }

  Future<void> _loadTypeSupports() async {
    try {
      final supports = await ApiService.getAllTypeSupports();
      setState(() => typeSupports = supports);
    } catch (e) {
      _showError('Failed to load support types: $e');
    }
  }

  void _loadContractFiles(String contractId) async {
    if (contractId.isEmpty) return;

    setState(() => _loadingFiles = true);
    try {
      final response = await http.get(
        Uri.parse('http://10.0.2.2:3000/api/contracts/files/$contractId'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(
          () => _contractFiles = List<Map<String, dynamic>>.from(data['files']),
        );
      }
    } catch (e) {
      _showError('Failed to load files: $e');
    } finally {
      setState(() => _loadingFiles = false);
    }
  }

  // Update contract selection
  void _onContractSelected(Contract contract) {
    setState(() => selectedContract = contract);
    _loadContractFiles(contract.id);
  }

  Future<void> _loadContracts() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.get(
        Uri.parse(
          'http://10.0.2.2:3000/api/folder/getContractsByFolderId/${widget.folderId}',
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('API Response: ${jsonEncode(data)}');
        setState(() {
          contracts =
              (data['rows'] as List)
                  .map(
                    (contract) => Contract(
                      id: contract['_id'].toString(),
                      name: contract['name'].toString(),
                      type: contract['type'].toString(),
                      nature: contract['nature'].toString(),
                      startDate: DateTime.parse(contract['startDate']),
                      endDate: DateTime.parse(contract['endDate']),
                      dueDate: contract['dueDate'].toString(),
                      sla: contract['sla'].toString(),
                      sites:
                          (contract['listSite'] as List)
                              .map(
                                (site) => Site(
                                  id: site['_id'].toString(),
                                  name: site['nomSite'].toString(),
                                  address: site['adress']?.toString() ?? '',
                                ),
                              )
                              .toList(),
                      listOfFiles: List<Map<String, dynamic>>.from(
                        contract['listOfFiles'] ?? [],
                      ),
                    ),
                  )
                  .toList();
        });
      }
    } catch (e) {
      _showError('Failed to load contracts: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  // Modern contract add dialog
  void _addNewContract() {
    showDialog(
      context: context,
      builder: (context) {
        String? selectedType;
        String? selectedNature;
        DateTime? startDate;
        DateTime? endDate;
        final _formKey = GlobalKey<FormState>();

        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              backgroundColor: Colors.white,
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.assignment_add,
                              color: Colors.blue[800],
                              size: 28,
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'New Contract',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _contractController,
                          decoration: InputDecoration(
                            labelText: 'Contract Name*',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.title),
                          ),
                          validator:
                              (value) =>
                                  value == null || value.trim().isEmpty
                                      ? 'Required'
                                      : null,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          value: selectedType,
                          decoration: InputDecoration(
                            labelText: 'type*',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.category),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: "SUPPORT AND MAINTENANCE SOFT",
                              child: Text(
                                "support and maintenance soft",
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            DropdownMenuItem(
                              value: "SUPPORT AND MAINTENANCE HARD",
                              child: Text(
                                "support and maintenance hard",
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            DropdownMenuItem(
                              value: "INFOGERANCE",
                              child: Text(
                                "infogerance",
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            DropdownMenuItem(
                              value: "SUPPORT AND MAINTENANCE SOFT AND HARD",
                              child: Text(
                                "support and maintenance soft and hard",
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ],
                          selectedItemBuilder: (context) {
                            final types = [
                              "support and maintenance soft",
                              "support and maintenance hard",
                              "infogerance",
                              "support and maintenance soft and hard",
                            ];
                            return types.map((type) {
                              return Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 160,
                                ),
                                child: Text(
                                  type,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              );
                            }).toList();
                          },
                          onChanged:
                              (value) => setState(() => selectedType = value),
                          validator:
                              (value) =>
                                  value == null || value.isEmpty
                                      ? 'Required'
                                      : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _supportIdController,
                          decoration: InputDecoration(
                            labelText: 'Support ID*',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.confirmation_number),
                          ),
                          validator:
                              (value) =>
                                  value == null || value.trim().isEmpty
                                      ? 'Required'
                                      : null,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          value: selectedTypeSupportId,
                          items:
                              typeSupports
                                  .map(
                                    (sup) => DropdownMenuItem(
                                      value: sup.id,
                                      child: Text(sup.supportName),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              (id) =>
                                  setState(() => selectedTypeSupportId = id),
                          decoration: InputDecoration(
                            labelText: 'Select Support Type*',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.support_agent),
                          ),
                          validator:
                              (value) =>
                                  value == null || value.isEmpty
                                      ? 'Required'
                                      : null,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          value: selectedNature,
                          decoration: InputDecoration(
                            labelText: 'Nature*',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.nature),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: "DEVELOPMENT",
                              child: Text("DEVELOPMENT"),
                            ),
                            DropdownMenuItem(
                              value: "SYSTEME",
                              child: Text("SYSTEME"),
                            ),
                            DropdownMenuItem(
                              value: "RESEAUX",
                              child: Text("RESEAUX"),
                            ),
                            DropdownMenuItem(
                              value: "CYBER-SECURITY",
                              child: Text("CYBER-SECURITY"),
                            ),
                            DropdownMenuItem(
                              value: "SUPPORT",
                              child: Text("SUPPORT"),
                            ),
                          ],
                          onChanged:
                              (value) => setState(() => selectedNature = value),
                          validator:
                              (value) =>
                                  value == null || value.isEmpty
                                      ? 'Required'
                                      : null,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _startDateController,
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(
                                  labelText: 'Start Date*',
                                  labelStyle: const TextStyle(fontSize: 13),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.calendar_today,
                                    size: 18,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 10,
                                  ),
                                ),
                                readOnly: true,
                                onTap: () async {
                                  final date = await showDatePicker(
                                    context: context,
                                    initialDate: DateTime.now(),
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100),
                                  );
                                  if (date != null) {
                                    _startDateController.text = DateFormat(
                                      'yyyy-MM-dd',
                                    ).format(date);
                                    setState(() => startDate = date);
                                    if (endDate != null) {
                                      if (endDate!.isBefore(date)) {
                                        _slaController.text = 'Invalid dates';
                                      }
                                    }
                                  }
                                },
                                validator:
                                    (value) =>
                                        value == null || value.trim().isEmpty
                                            ? 'Required'
                                            : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: _endDateController,
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(
                                  labelText: 'End Date*',
                                  labelStyle: const TextStyle(fontSize: 13),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.calendar_month,
                                    size: 18,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 10,
                                  ),
                                ),
                                readOnly: true,
                                onTap: () async {
                                  final initialDate =
                                      startDate ?? DateTime.now();
                                  final date = await showDatePicker(
                                    context: context,
                                    initialDate: initialDate,
                                    firstDate: startDate ?? DateTime(2000),
                                    lastDate: DateTime(2100),
                                  );
                                  if (date != null) {
                                    _endDateController.text = DateFormat(
                                      'yyyy-MM-dd',
                                    ).format(date);
                                    setState(() => endDate = date);
                                    if (startDate != null) {
                                      if (date.isBefore(startDate!)) {
                                        _slaController.text = 'Invalid dates';
                                      }
                                    }
                                  }
                                },
                                validator:
                                    (value) =>
                                        value == null || value.trim().isEmpty
                                            ? 'Required'
                                            : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _slaController,
                                decoration: InputDecoration(
                                  labelText: 'SLA*',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  prefixIcon: const Icon(Icons.timelapse),
                                ),
                                validator:
                                    (value) =>
                                        value == null || value.trim().isEmpty
                                            ? 'Required'
                                            : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value:
                                    _dueDateController.text.isNotEmpty
                                        ? _dueDateController.text
                                        : null,
                                decoration: InputDecoration(
                                  labelText: 'Due*',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  prefixIcon: const Icon(Icons.event),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: '3 months',
                                    child: Text('3 mo'),
                                  ),
                                  DropdownMenuItem(
                                    value: '6 months',
                                    child: Text('6 mo'),
                                  ),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    _dueDateController.text = value ?? '';
                                  });
                                },
                                validator:
                                    (value) =>
                                        value == null || value.isEmpty
                                            ? 'Required'
                                            : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (selectedType == 'INFOGERANCE')
                          TextFormField(
                            controller: _jourInfogeranceController,
                            decoration: InputDecoration(
                              labelText: 'Jour Infogerance*',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              prefixIcon: const Icon(Icons.info_outline),
                            ),
                            validator:
                                (value) =>
                                    selectedType == 'INFOGERANCE' &&
                                            (value == null ||
                                                value.trim().isEmpty)
                                        ? 'Required'
                                        : null,
                          ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.grey[700],
                                textStyle: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancel'),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue[800],
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 12,
                                ),
                              ),
                              icon: const Icon(
                                Icons.check_circle_outline,
                                size: 20,
                              ),
                              label: const Text('Create'),
                              onPressed: () async {
                                if (_formKey.currentState!.validate()) {
                                  if (_slaController.text == 'Invalid dates') {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'End date cannot be before start date',
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                    return;
                                  }
                                  try {
                                    final response =
                                        await ContractService.createContract(
                                          folderId: widget.folderId,
                                          name: _contractController.text,
                                          type: selectedType!,
                                          nature: selectedNature!,
                                          startDate: startDate!,
                                          endDate: endDate!,
                                          sla: _slaController.text,
                                          dueDate: _dueDateController.text,
                                          jourInfogerance:
                                              _jourInfogeranceController.text,
                                          listTypeSupport:
                                              selectedTypeSupportId!,
                                          idSupport: _supportIdController.text,
                                        );
                                    if (response['err'] == false) {
                                      _contractController.clear();
                                      _typeController.clear();
                                      _natureController.clear();
                                      _startDateController.clear();
                                      _endDateController.clear();
                                      _slaController.clear();
                                      _dueDateController.clear();
                                      _jourInfogeranceController.clear();
                                      await _loadContracts();
                                      Navigator.pop(context);
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Contract created successfully!',
                                          ),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(e.toString()),
                                        backgroundColor: Colors.red,
                                        duration: const Duration(seconds: 5),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Modern Add Site Dialog
  void _addSiteToContract() {
    final TextEditingController _siteNameController = TextEditingController();
    final TextEditingController _siteAddressController =
        TextEditingController();
    String? latitude;
    String? longitude;

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          backgroundColor: Colors.white,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.add_location_alt,
                        color: Colors.blue[800],
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Add Site',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _siteNameController,
                    decoration: InputDecoration(
                      labelText: 'Site Name*',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      prefixIcon: const Icon(Icons.location_city),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const MapSelectorScreen(),
                        ),
                      );
                      if (result != null && mounted) {
                        _siteAddressController.text = result['address'];
                        latitude = result['latitude']?.toString();
                        longitude = result['longitude']?.toString();
                        (context as Element).markNeedsBuild();
                      }
                    },
                    child: AbsorbPointer(
                      child: TextFormField(
                        controller: _siteAddressController,
                        decoration: InputDecoration(
                          labelText: 'Select Address*',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          prefixIcon: const Icon(Icons.map),
                          suffixIcon: const Icon(Icons.keyboard_arrow_right),
                        ),
                        readOnly: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.grey[700],
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[800],
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 12,
                          ),
                        ),
                        icon: const Icon(Icons.check_circle_outline, size: 20),
                        label: const Text('Add'),
                        onPressed: () async {
                          if (_siteNameController.text.isNotEmpty &&
                              _siteAddressController.text.isNotEmpty &&
                              selectedContract != null) {
                            try {
                              final response = await http.post(
                                Uri.parse(
                                  'http://10.0.2.2:3000/api/contract/addSite',
                                ),
                                headers: {'Content-Type': 'application/json'},
                                body: jsonEncode({
                                  '_id': selectedContract!.id,
                                  'site': {
                                    'nomSite': _siteNameController.text,
                                    'adress': _siteAddressController.text,
                                    'latitude': latitude ?? '',
                                    'longitude': longitude ?? '',
                                  },
                                }),
                              );

                              if (response.statusCode == 200) {
                                await _loadContracts();
                                _siteNameController.clear();
                                _siteAddressController.clear();
                                Navigator.pop(context);
                              }
                            } catch (e) {
                              _showError('Failed to add site: $e');
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: Header(title: widget.folderName),
      backgroundColor: Colors.white,
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _buildSectionHeader('Contracts', Icons.description),
                        SizedBox(
                          width: 90,
                          child: FilledButton.icon(
                            onPressed: _addNewContract,
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 20,
                            ),
                            label: const Text('Add'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.blue[800],
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 1,
                              shadowColor: Colors.blue.withOpacity(0.2),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Contracts list
                    if (contracts.isNotEmpty)
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: contracts.length,
                        itemBuilder: (context, index) {
                          final contract = contracts[index];
                          final isSelected =
                              selectedContract?.id == contract.id;
                          final selectedSiteId =
                              _contractSelectionMap[contract.id]
                                  ?.selectedSiteId;
                          final hasSelectedSite = selectedSiteId != null;

                          // If selected, use blue background and white text/icons
                          final cardColor =
                              isSelected ? Colors.blue[800] : Colors.white;
                          final textColor =
                              isSelected ? Colors.white : Colors.black;
                          final subtitleColor =
                              isSelected ? Colors.blue[50] : Colors.grey[600];
                          final iconColor =
                              isSelected ? Colors.white : Colors.grey[800];
                          final infoIconColor =
                              isSelected ? Colors.white70 : Colors.grey[600];

                          return Dismissible(
                            key: Key(contract.id),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: Colors.red.shade50,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child: const Icon(
                                Icons.delete,
                                color: Colors.red,
                              ),
                            ),
                            confirmDismiss: (direction) async {
                              return await showDialog<bool>(
                                context: context,
                                builder:
                                    (context) => AlertDialog(
                                      title: const Text('Confirm Delete'),
                                      content: const Text(
                                        'Are you sure you want to delete this contract?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed:
                                              () =>
                                                  Navigator.pop(context, false),
                                          child: const Text('Cancel'),
                                        ),
                                        TextButton(
                                          onPressed:
                                              () =>
                                                  Navigator.pop(context, true),
                                          child: const Text(
                                            'Yes',
                                            style: TextStyle(color: Colors.red),
                                          ),
                                        ),
                                      ],
                                    ),
                              );
                            },
                            onDismissed: (direction) async {
                              try {
                                await ContractService.deleteContract(
                                  contractId: contract.id,
                                  folderId: widget.folderId,
                                );
                                setState(() {
                                  contracts.removeWhere(
                                    (c) => c.id == contract.id,
                                  );
                                  if (selectedContract?.id == contract.id) {
                                    selectedContract =
                                        contracts.isNotEmpty
                                            ? contracts.first
                                            : null;
                                  }
                                });
                              } catch (e) {
                                _showError('Failed to delete contract: $e');
                              }
                            },
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  selectedContract = contract;
                                  _loadContractFiles(contract.id);
                                });
                              },
                              child: Card(
                                elevation: 2,
                                margin: const EdgeInsets.only(bottom: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                color: cardColor,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color:
                                              isSelected
                                                  ? Colors.blue[700]
                                                  : Colors.grey[50],
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.assignment,
                                          color: iconColor,
                                          size: 28,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              contract.name,
                                              style: TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w600,
                                                color: textColor,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons.location_on,
                                                      size: 16,
                                                      color: infoIconColor,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      '${contract.sites.length}',
                                                      style: TextStyle(
                                                        color: subtitleColor,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(width: 12),
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons.attach_file,
                                                      size: 16,
                                                      color: infoIconColor,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      '${contract.fileCount}',
                                                      style: TextStyle(
                                                        color: subtitleColor,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Navigation icon to contract details
                                      if (isSelected && hasSelectedSite)
                                        IconButton(
                                          icon: Icon(
                                            Icons.arrow_forward,
                                            color: Colors.white,
                                          ),
                                          onPressed: () {
                                            final selectedSite = contract.sites
                                                .firstWhere(
                                                  (s) => s.id == selectedSiteId,
                                                );
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder:
                                                    (
                                                      context,
                                                    ) => ContractDetailsScreen(
                                                      contractId: contract.id,
                                                      contractName:
                                                          contract.name,
                                                      siteName:
                                                          selectedSite.name,
                                                      contractType:
                                                          contract.type,
                                                      contractNature:
                                                          contract.nature,
                                                      startDate:
                                                          contract.startDate,
                                                      endDate: contract.endDate,
                                                      dueDate: contract.dueDate,
                                                      sla: contract.sla,
                                                    ),
                                              ),
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      )
                    else
                      const Center(
                        child: Text(
                          'No contracts available',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),

                    // Show sites section only when a contract is selected
                    if (selectedContract != null) ...[
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _buildSectionHeader('Sites', Icons.location_on),
                          Row(
                            children: [
                              SizedBox(
                                width: 90,
                                child: FilledButton.icon(
                                  onPressed: _addSiteToContract,
                                  icon: const Icon(
                                    Icons.add_location_alt_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Add'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.blue[800],
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    elevation: 1,
                                    shadowColor: Colors.blue.withOpacity(0.2),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (selectedContract!.sites.isNotEmpty)
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: selectedContract!.sites.length,
                          itemBuilder: (context, siteIndex) {
                            final site = selectedContract!.sites[siteIndex];
                            final isSelectedSite =
                                _contractSelectionMap[selectedContract!.id]
                                    ?.selectedSiteId ==
                                site.id;

                            final cardColor =
                                isSelectedSite
                                    ? Colors.blue[800]
                                    : Colors.white;
                            final textColor =
                                isSelectedSite ? Colors.white : Colors.black;
                            final subtitleColor =
                                isSelectedSite
                                    ? Colors.blue[50]
                                    : Colors.grey[600];
                            final iconColor =
                                isSelectedSite
                                    ? Colors.white
                                    : Colors.grey[800];

                            return Dismissible(
                              key: Key(site.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                color: Colors.red.shade50,
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                child: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                              ),
                              confirmDismiss: (direction) async {
                                return await showDialog<bool>(
                                  context: context,
                                  builder:
                                      (context) => AlertDialog(
                                        title: const Text('Confirm Delete'),
                                        content: const Text(
                                          'Are you sure you want to delete this site?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed:
                                                () => Navigator.pop(
                                                  context,
                                                  false,
                                                ),
                                            child: const Text('Cancel'),
                                          ),
                                          TextButton(
                                            onPressed:
                                                () => Navigator.pop(
                                                  context,
                                                  true,
                                                ),
                                            child: const Text(
                                              'Yes',
                                              style: TextStyle(
                                                color: Colors.red,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                );
                              },
                              onDismissed: (direction) async {
                                try {
                                  final siteId = site.id;
                                  final response = await http.post(
                                    Uri.parse(
                                      'http://10.0.2.2:3000/api/contract/deleteSite',
                                    ),
                                    headers: {
                                      'Content-Type': 'application/json',
                                    },
                                    body: jsonEncode({
                                      '_id': siteId,
                                      'contractId': selectedContract!.id,
                                    }),
                                  );

                                  if (response.statusCode == 200) {
                                    // Clear selection if deleting the selected site
                                    if (isSelectedSite) {
                                      setState(() {
                                        _contractSelectionMap[selectedContract!
                                                .id]
                                            ?.selectedSiteId = null;
                                      });
                                    }

                                    await _loadContracts();
                                    setState(() {
                                      // Refresh the contract list
                                      final updatedContract = contracts
                                          .firstWhere(
                                            (c) => c.id == selectedContract!.id,
                                          );
                                      selectedContract = updatedContract;
                                    });
                                  }
                                } catch (e) {
                                  _showError('Failed to delete site: $e');
                                }
                              },
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    // Initialize selection state if needed
                                    _contractSelectionMap.putIfAbsent(
                                      selectedContract!.id,
                                      () => ContractSelectionState(),
                                    );

                                    // Toggle selection
                                    if (isSelectedSite) {
                                      _contractSelectionMap[selectedContract!
                                              .id]!
                                          .selectedSiteId = null;
                                    } else {
                                      _contractSelectionMap[selectedContract!
                                              .id]!
                                          .selectedSiteId = site.id;
                                    }
                                  });
                                },
                                child: Card(
                                  elevation: 1,
                                  margin: const EdgeInsets.only(bottom: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  color: cardColor,
                                  child: ListTile(
                                    leading: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color:
                                            isSelectedSite
                                                ? Colors.blue[700]
                                                : Colors.grey[50],
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.pin_drop,
                                        color: iconColor,
                                      ),
                                    ),
                                    title: Text(
                                      site.name,
                                      style: TextStyle(
                                        fontWeight:
                                            isSelectedSite
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                        color: textColor,
                                      ),
                                    ),
                                    subtitle: Text(
                                      site.address,
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                      style: TextStyle(color: subtitleColor),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (isSelectedSite)
                                          Icon(
                                            Icons.check,
                                            color: Colors.white,
                                          ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.info_outline,
                                            color:
                                                isSelectedSite
                                                    ? Colors.white
                                                    : Colors.blue,
                                          ),
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder:
                                                    (context) =>
                                                        SiteInformationScreen(
                                                          site: site,
                                                          contractName:
                                                              selectedContract!
                                                                  .name,
                                                          contractId:
                                                              selectedContract!
                                                                  .id,
                                                          contract:
                                                              selectedContract!,
                                                        ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                    const SizedBox(height: 16),
                    //_buildSectionHeader('Attachments', Icons.attach_file),
                    const SizedBox(height: 8),
                    Center(child: _buildAttachmentSection()),
                  ],
                ),
              ),
    );
  }

  // Build list of sites for selected contract
  Widget _buildSitesList() {
    return Column(
      children:
          selectedContract!.sites.map((site) {
            final isSelected =
                _contractSelectionMap[selectedContract!.id]?.selectedSiteId ==
                site.id;

            return Dismissible(
              key: Key(site.id),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Colors.red.shade50,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(Icons.delete, color: Colors.red),
              ),
              confirmDismiss: (direction) async {
                return await showDialog<bool>(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        title: const Text('Confirm Delete'),
                        content: const Text(
                          'Are you sure you want to delete this site?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text(
                              'Yes',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                );
              },
              onDismissed: (direction) async {
                try {
                  final siteId = site.id;
                  final response = await http.post(
                    Uri.parse('http://10.0.2.2:3000/api/contract/deleteSite'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({
                      '_id': siteId,
                      'contractId': selectedContract!.id,
                    }),
                  );

                  if (response.statusCode == 200) {
                    // Clear selection if deleting the selected site
                    if (isSelected) {
                      setState(() {
                        _contractSelectionMap[selectedContract!.id]
                            ?.selectedSiteId = null;
                      });
                    }

                    await _loadContracts();
                    setState(() {
                      // Refresh the contract list
                      final updatedContract = contracts.firstWhere(
                        (c) => c.id == selectedContract!.id,
                      );
                      selectedContract = updatedContract;
                    });
                  }
                } catch (e) {
                  _showError('Failed to delete site: $e');
                }
              },
              child: Card(
                elevation: 1,
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.pin_drop, color: Colors.grey[800]),
                  ),
                  title: Text(
                    site.name,
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected ? Colors.blue[800] : Colors.black,
                    ),
                  ),
                  subtitle: Text(
                    site.address,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      color: isSelected ? Colors.blue[600] : Colors.grey[600],
                    ),
                  ),
                  trailing:
                      isSelected
                          ? Icon(Icons.check, color: Colors.green[800])
                          : null,
                  onTap: () {
                    setState(() {
                      // Initialize selection state if needed
                      _contractSelectionMap.putIfAbsent(
                        selectedContract!.id,
                        () => ContractSelectionState(),
                      );

                      // Toggle selection
                      if (isSelected) {
                        _contractSelectionMap[selectedContract!.id]!
                            .selectedSiteId = null;
                      } else {
                        _contractSelectionMap[selectedContract!.id]!
                            .selectedSiteId = site.id;
                      }
                    });
                  },
                ),
              ),
            );
          }).toList(),
    );
  }

  // Remaining helper methods
  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.blue[800], size: 28),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
          ),
        ),
      ],
    );
  }

  Widget _buildAttachmentSection() {
    final files = selectedContract?.listOfFiles ?? [];

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with Add button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.attach_file, color: Colors.blue[800]),
                    const SizedBox(width: 8),
                    const Text(
                      'Attachments',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                Material(
                  color: Colors.blue[800],
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _showAddFilesDialog,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Icon(
                        Icons.add_to_photos,
                        color: Colors.white,
                      ), // "add file" icon
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_loadingFiles)
              LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.grey.shade100,
              ),

            if (files.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.grey.shade50,
                ),
                child: Column(
                  children: [
                    for (var file in files)
                      Dismissible(
                        key: Key(file['_id']),
                        background: Container(
                          color: Colors.red.shade50,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(Icons.delete, color: Colors.red),
                        ),
                        confirmDismiss: (direction) async {
                          return await showDialog(
                            context: context,
                            builder:
                                (context) => AlertDialog(
                                  title: const Text('Delete File'),
                                  content: const Text('Are you sure?'),
                                  actions: [
                                    TextButton(
                                      onPressed:
                                          () => Navigator.pop(context, false),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed:
                                          () => Navigator.pop(context, true),
                                      child: const Text(
                                        'Delete',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  ],
                                ),
                          );
                        },
                        onDismissed:
                            (direction) =>
                                _deleteFile(file['_id'], file['path']),
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: _getFileIcon(file['fileName']),
                            ),
                          ),
                          title: Text(
                            file['title'] ?? 'Untitled',
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                file['fileName'] ?? '',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              if (file['uploadedAt'] != null)
                                Text(
                                  'Uploaded ${DateFormat('MMM d, y').format(DateTime.parse(file['uploadedAt']))}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                            ],
                          ),
                          trailing: IconButton(
                            icon: Icon(
                              Icons.download,
                              color: Theme.of(context).primaryColor,
                            ),
                            onPressed: () => _downloadFile(file['path']),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

            if (files.isEmpty && !_loadingFiles)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.folder_open,
                        size: 48,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No attachments yet',
                        style: TextStyle(color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showAddFilesDialog() {
    _selectedFiles = [];
    _selectedFileCategory = null;
    File? _previewFile;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder:
              (context, setState) => Dialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                backgroundColor: Colors.white,
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 28,
                    ),
                    child: Form(
                      key: _uploadFormKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.cloud_upload,
                                color: Colors.blue[800],
                                size: 28,
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Upload Files',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          DropdownButtonFormField<String>(
                            value: _selectedFileCategory,
                            decoration: InputDecoration(
                              labelText: 'Category*',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              prefixIcon: const Icon(Icons.category),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'contratSigneFiles',
                                child: Text('Signed Contract'),
                              ),
                              DropdownMenuItem(
                                value: 'matriceDescaladeFiles',
                                child: Text('Escalation Matrix'),
                              ),
                              DropdownMenuItem(
                                value: 'autreFiles',
                                child: Text('Other Files'),
                              ),
                            ],
                            onChanged:
                                (value) => setState(
                                  () => _selectedFileCategory = value,
                                ),
                            validator:
                                (value) =>
                                    value == null
                                        ? 'Please select a category'
                                        : null,
                          ),
                          const SizedBox(height: 18),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.attach_file),
                            label: const Text('Select Files'),
                            onPressed: () async {
                              final result = await FilePicker.platform
                                  .pickFiles(allowMultiple: true);
                              if (result != null) {
                                setState(() {
                                  _selectedFiles =
                                      result.paths
                                          .map((path) => File(path!))
                                          .toList();
                                  // Set preview file to the first selected file
                                  _previewFile =
                                      _selectedFiles.isNotEmpty
                                          ? _selectedFiles.first
                                          : null;
                                });
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 18,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              side: BorderSide(color: Colors.blue[800]!),
                              foregroundColor: Colors.blue[800],
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (_selectedFiles.isNotEmpty) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Selected Files:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey[800],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children:
                                  _selectedFiles
                                      .map(
                                        (file) => GestureDetector(
                                          onTap: () {
                                            setState(() {
                                              _previewFile = file;
                                            });
                                          },
                                          child: Chip(
                                            label: Text(
                                              path.basename(file.path),
                                              style: const TextStyle(
                                                fontSize: 13,
                                              ),
                                            ),
                                            backgroundColor:
                                                _previewFile == file
                                                    ? Colors.blue[100]
                                                    : Colors.blue[50],
                                            deleteIcon: const Icon(
                                              Icons.close,
                                              size: 16,
                                            ),
                                            onDeleted: () {
                                              setState(() {
                                                _selectedFiles.remove(file);
                                                if (_previewFile == file) {
                                                  _previewFile =
                                                      _selectedFiles.isNotEmpty
                                                          ? _selectedFiles.first
                                                          : null;
                                                }
                                              });
                                            },
                                          ),
                                        ),
                                      )
                                      .toList(),
                            ),
                            const SizedBox(height: 16),
                            if (_previewFile != null)
                              _buildFilePreview(_previewFile!),
                            const SizedBox(height: 16),
                          ],
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.grey[700],
                                  textStyle: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Cancel'),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue[800],
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 12,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 20,
                                ),
                                label: const Text('Upload'),
                                onPressed: () async {
                                  if (_uploadFormKey.currentState!.validate()) {
                                    if (_selectedFiles.isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Please select at least one file',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    await _uploadFiles();
                                    Navigator.pop(context);
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        );
      },
    );
  }

  Widget _buildFilePreview(File file) {
    final ext = path.extension(file.path).toLowerCase();
    if (['.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp'].contains(ext)) {
      return Container(
        width: 180,
        height: 180,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.blue[200]!),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            file,
            fit: BoxFit.contain,
            errorBuilder:
                (context, error, stackTrace) => Center(
                  child: Icon(Icons.broken_image, color: Colors.red, size: 48),
                ),
          ),
        ),
      );
    } else if (ext == '.pdf') {
      return Column(
        children: [
          Icon(Icons.picture_as_pdf, color: Colors.red, size: 48),
          const SizedBox(height: 8),
          Text(path.basename(file.path)),
        ],
      );
    } else if (ext == '.doc' || ext == '.docx') {
      return Column(
        children: [
          Icon(Icons.description, color: Colors.blue, size: 48),
          const SizedBox(height: 8),
          Text(path.basename(file.path)),
        ],
      );
    } else if (ext == '.xls' || ext == '.xlsx') {
      return Column(
        children: [
          Icon(Icons.table_chart, color: Colors.green, size: 48),
          const SizedBox(height: 8),
          Text(path.basename(file.path)),
        ],
      );
    } else {
      return Column(
        children: [
          Icon(Icons.insert_drive_file, color: Colors.grey, size: 48),
          const SizedBox(height: 8),
          Text(path.basename(file.path)),
        ],
      );
    }
  }

  // Helper function to get file icons
  Widget _getFileIcon(String filePath) {
    final ext = path.extension(filePath).toLowerCase();
    Color iconColor = Colors.blue.shade700;

    switch (ext) {
      case '.pdf':
        return Icon(Icons.picture_as_pdf, color: Colors.red, size: 28);
      case '.doc':
      case '.docx':
        return Icon(Icons.description, color: Colors.blue, size: 28);
      case '.xls':
      case '.xlsx':
        return Icon(Icons.table_chart, color: Colors.green, size: 28);
      case '.jpg':
      case '.jpeg':
      case '.png':
        return Icon(Icons.image, color: Colors.amber, size: 28);
      default:
        return Icon(Icons.insert_drive_file, size: 28, color: iconColor);
    }
  }

  void _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result != null) {
      setState(
        () => _selectedFiles = result.paths.map((path) => File(path!)).toList(),
      );
    }
  }

  Future<void> _uploadFiles() async {
    if (!_uploadFormKey.currentState!.validate()) return;
    if (_selectedFiles.isEmpty) {
      _showError('Please select at least one file');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final uri = Uri.parse(
        'http://10.0.2.2:3000/api/contract/addlistFileContract',
      );

      var request =
          http.MultipartRequest('POST', uri)
            ..headers['Authorization'] =
                'Bearer YOUR_AUTH_TOKEN' // Add your auth token
            ..fields['_id'] = selectedContract!.id;

      for (final file in _selectedFiles) {
        final fileStream = http.ByteStream(Stream.castFrom(file.openRead()));
        final length = await file.length();

        request.files.add(
          http.MultipartFile(
            _selectedFileCategory!,
            fileStream,
            length,
            filename: path.basename(file.path),
          ),
        );
      }

      final response = await request.send();
      final respStr = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        await _loadContracts(); // Refresh contract data
        setState(() {
          _selectedFiles = [];
          _selectedFileCategory = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Files uploaded successfully!')),
        );
      } else {
        _showError('Upload failed: ${jsonDecode(respStr)['message']}');
      }
    } catch (e) {
      _showError('Upload error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _downloadFile(String filePath) async {
    final uri = Uri.parse(filePath);
    final response = await http.get(uri);

    if (response.statusCode == 200) {
      final fileName = path.basename(filePath);
      final savePath = await getExternalStorageDirectory();
      final file = File('${savePath?.path}/$fileName');

      await file.writeAsBytes(response.bodyBytes);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('File saved to: ${file.path}')));
    } else {
      _showError('Download failed');
    }
  }

  Future<void> _deleteFile(String? fileId, String? filePath) async {
    if (fileId == null || filePath == null || selectedContract?.id == null)
      return;

    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/contract/deleteContractFile'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fileId': fileId,
          'contractId': selectedContract!.id,
        }),
      );

      if (response.statusCode == 200) {
        // Refresh the file list
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File deleted successfully')),
          );
          setState(() {
            // Remove the file from local state immediately
            selectedContract?.listOfFiles?.removeWhere(
              (f) => f is Map<String, dynamic> && f['_id'] == fileId,
            );
          });
        }
      } else {
        throw Exception('Failed to delete file');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error deleting file: $e')));
      }
    }
  }
}
