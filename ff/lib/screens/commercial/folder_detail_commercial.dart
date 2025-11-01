import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:path/path.dart' as path;
import '../widgets/Header.dart';
import '../commercial/contract_details_commercial.dart';
import '../../models/support_item.dart';
import 'site_information_commercial.dart' as site_info_commercial;
import '../../services/api_service.dart';
import '../admin/folder_detail.dart'
    show
        Site,
        Contract; // Import Site and Contract from admin/folder_detail.dart

class ContractSelectionState {
  String? selectedSiteId;
  ContractSelectionState();
}

class FolderDetailCommercialScreen extends StatefulWidget {
  static const routeName = '/folder-detail';
  final String folderName;
  final String folderId;

  const FolderDetailCommercialScreen({
    super.key,
    required this.folderName,
    required this.folderId,
  });

  @override
  State<FolderDetailCommercialScreen> createState() =>
      _FolderDetailCommercialScreenState();
}

class _FolderDetailCommercialScreenState
    extends State<FolderDetailCommercialScreen> {
  List<Contract> contracts = [];
  Contract? selectedContract;
  bool _isLoading = false;
  List<TypeSupport> typeSupports = [];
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
                        SizedBox(width: 90),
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

                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                selectedContract = contract;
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
                                                  (context) =>
                                                      ContractDetailsCommercialScreen(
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
                                                        endDate:
                                                            contract.endDate,
                                                        dueDate:
                                                            contract.dueDate,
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
                          Row(children: [SizedBox(width: 90)]),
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

                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  // Initialize selection state if needed
                                  _contractSelectionMap.putIfAbsent(
                                    selectedContract!.id,
                                    () => ContractSelectionState(),
                                  );

                                  // Toggle selection
                                  if (isSelectedSite) {
                                    _contractSelectionMap[selectedContract!.id]!
                                        .selectedSiteId = null;
                                  } else {
                                    _contractSelectionMap[selectedContract!.id]!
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
                                        Icon(Icons.check, color: Colors.white),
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
                                                  (
                                                    context,
                                                  ) => site_info_commercial.SiteInformationCommercialScreen(
                                                    site:
                                                        site_info_commercial.Site(
                                                          id: site.id,
                                                          name: site.name,
                                                          address: site.address,
                                                        ),
                                                    contractName:
                                                        selectedContract!.name,
                                                    contractId:
                                                        selectedContract!.id,
                                                    contract:
                                                        site_info_commercial.Contract(
                                                          type:
                                                              selectedContract!
                                                                  .type,
                                                        ),
                                                  ),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                    const SizedBox(height: 16),
                    if (selectedContract != null) _buildAttachmentSection(),
                  ],
                ),
              ),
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
            // Header without Add button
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
            const SizedBox(height: 12),

            if (files.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.grey.shade50,
                ),
                child: Column(
                  children: [
                    for (var file in files)
                      ListTile(
                        leading: _getFileIcon(file['filePath'] ?? ''),
                        title: Text(
                          file['fileName'] ?? '',
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          file['category'] ?? '',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

            if (files.isEmpty)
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
                        'No attachments',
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
}
