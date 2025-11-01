import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../widgets/headeradmin.dart';
import './folder_detail.dart';
import '../../services/api_service.dart';
import '../../models/support_item.dart';

const String baseUrl = 'http://10.0.2.2:3000/api';

class Equipment {
  final String id;
  final String nomPice;
  final String SN;
  final String? supportName;
  final String? supportId;
  final String daysLeftContract;
  final String daysLeftSupport;
  final String status;

  Equipment({
    required this.id,
    required this.nomPice,
    required this.SN,
    this.supportName,
    this.supportId,
    required this.daysLeftContract,
    required this.daysLeftSupport,
    required this.status,
  });
}

class SoftwareEquipment {
  final String id;
  final String name;
  final String version;
  final String constructor;
  final String? supportName;
  final String? supportId;
  final String daysLeftContract;
  final String daysLeftSupport;
  final String status;

  SoftwareEquipment({
    required this.id,
    required this.name,
    required this.version,
    required this.constructor,
    this.supportName,
    this.supportId,
    required this.daysLeftContract,
    required this.daysLeftSupport,
    required this.status,
  });
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    'constructor': constructor,
    'supportName': supportName,
    'supportId': supportId,
    'daysLeftContract': daysLeftContract,
    'daysLeftSupport': daysLeftSupport,
    'status': status,
  };
}

class SiteInformationScreen extends StatefulWidget {
  final Site site;
  final String contractName;
  final String contractId;
  final Contract contract;
  const SiteInformationScreen({
    super.key,
    required this.site,
    required this.contractName,
    required this.contractId,
    required this.contract,
  });

  @override
  State<SiteInformationScreen> createState() => _SiteInformationScreenState();
}

class _SiteInformationScreenState extends State<SiteInformationScreen> {
  // Pagination controls
  int _currentHardPage = 0;
  final int _itemsPerPageHard = 4;
  int _currentSoftPage = 0;
  final int _itemsPerPageSoft = 4;

  // Controllers for hard equipment
  final TextEditingController _hardNameController = TextEditingController();
  final TextEditingController _hardSerialController = TextEditingController();
  final TextEditingController _hardEndDateController = TextEditingController();

  // Controllers for soft equipment
  final TextEditingController _softNameController = TextEditingController();
  final TextEditingController _softSerialController = TextEditingController();
  final TextEditingController _softEndDateController = TextEditingController();

  // Holds fetched supports
  List<TypeSupport> _availableSupports = [];

  List<Equipment> get _currentHardEquipmentList {
    final start = _currentHardPage * _itemsPerPageHard;
    final end = start + _itemsPerPageHard;
    return _hardEquipmentList.sublist(
      start.clamp(0, _hardEquipmentList.length),
      end.clamp(0, _hardEquipmentList.length),
    );
  }

  List<SoftwareEquipment> get _currentSoftEquipmentList {
    final start = _currentSoftPage * _itemsPerPageSoft;
    final end = start + _itemsPerPageSoft;
    return _softEquipmentList.sublist(
      start.clamp(0, _softEquipmentList.length),
      end.clamp(0, _softEquipmentList.length),
    );
  }

  final List<Equipment> _hardEquipmentList = [];
  final List<SoftwareEquipment> _softEquipmentList = [];

  @override
  void initState() {
    super.initState();
    _fetchSupports();
    _loadExistingEquipment();
  }

  Future<void> _loadExistingEquipment() async {
    try {
      final response = await http.get(
        Uri.parse('${ApiService.baseUrl}/site/getSiteById/${widget.site.id}'),
        headers: await ApiService.getHeaders(),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final siteData =
            data['rows'] ?? {}; // Modified to match your backend response

        _hardEquipmentList.clear();
        _softEquipmentList.clear();

        // Process hard equipment
        if (siteData['listEquipment'] is List) {
          for (var eq in siteData['listEquipment']) {
            try {
              // Handle nested TypeSupport structure
              final typeSupport =
                  (eq['TypeSupport'] is List && eq['TypeSupport'].isNotEmpty)
                      ? eq['TypeSupport'][0]
                      : null;

              final endContractDate = DateTime.parse(eq['endDateContract']);

              _hardEquipmentList.add(
                Equipment(
                  id: eq['_id'],
                  nomPice: eq['nomPice'] ?? 'No Name',
                  SN: eq['SN'] ?? 'N/A',
                  supportName: typeSupport?['supportName'] ?? 'No Support',
                  supportId: typeSupport?['_id'] ?? '',
                  daysLeftContract: _calculateDaysLeftFromDateTime(
                    endContractDate,
                  ),
                  daysLeftSupport: _formatSupportDates(
                    typeSupport?['startDateSupport']?.toString() ?? '',
                    typeSupport?['endDateSupport']?.toString() ?? '',
                  ),
                  status: _determineStatus(endContractDate),
                ),
              );
            } catch (e) {
              print('Error processing equipment: $e');
            }
          }
        }

        if (siteData['listEquipmentSoft'] is List) {
          for (var eq in siteData['listEquipmentSoft']) {
            try {
              final typeSupport =
                  (eq['TypeSupport'] is List && eq['TypeSupport'].isNotEmpty)
                      ? eq['TypeSupport'][0]
                      : null;

              final endContractDate = DateTime.parse(eq['endDateContract']);

              _softEquipmentList.add(
                SoftwareEquipment(
                  id: eq['_id'],
                  name: eq['equipmentName'] ?? 'No Name',
                  version: eq['version'] ?? 'N/A',
                  constructor:
                      eq['constructure'] ??
                      'Unknown', // Match backend field name
                  supportName: typeSupport?['supportName'] ?? 'No Support',
                  supportId: typeSupport?['_id'] ?? '',
                  daysLeftContract: _calculateDaysLeftFromDateTime(
                    endContractDate,
                  ),
                  daysLeftSupport: _formatSupportDates(
                    typeSupport?['startDateSupport']?.toString() ?? '',
                    typeSupport?['endDateSupport']?.toString() ?? '',
                  ),
                  status: _determineStatus(endContractDate),
                ),
              );
            } catch (e) {
              print('Error processing soft equipment: $e');
            }
          }
        }

        setState(() {});
      }
    } catch (e) {
      print('Error loading equipment: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load equipment: ${e.toString()}')),
      );
    }
  }

  // Helper functions
  String _calculateDaysLeftFromDateTime(DateTime endDate) {
    final diff = endDate.difference(DateTime.now()).inDays;
    return diff > 0 ? '$diff days' : 'Expired';
  }

  String _formatSupportDates(String start, String end) {
    try {
      // Use direct DateTime parsing for ISO format
      final startDate = DateTime.parse(start).toLocal();
      final endDate = DateTime.parse(end).toLocal();

      return '${DateFormat('dd/MM/yyyy').format(startDate)} - ${DateFormat('dd/MM/yyyy').format(endDate)}';
    } catch (e) {
      print('Date Format Error: $e');
      return 'Invalid dates';
    }
  }

  String _determineStatus(DateTime endDate) {
    final daysLeft = endDate.difference(DateTime.now()).inDays;
    if (daysLeft < 0) return 'Expired';
    return daysLeft <= 30 ? 'Expiring' : 'Active';
  }

  Future<TypeSupport?> _getSupportDetails(String supportId) async {
    try {
      final response = await http.get(
        Uri.parse('${ApiService.baseUrl}/typeSupport/$supportId'),
        headers: await ApiService.getHeaders(),
      );
      return TypeSupport.fromJson(json.decode(response.body));
    } catch (e) {
      return null;
    }
  }

  Future<void> _fetchSupports() async {
    try {
      final url =
          '${ApiService.baseUrl}/contract/getSupportsByContractId/${widget.contractId}';
      print('[DEBUG] Fetching supports from: $url');

      final response = await http.get(
        Uri.parse(url),
        headers: await ApiService.getHeaders(),
      );

      print('[DEBUG] Response status: ${response.statusCode}');
      print('[DEBUG] Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        // Correction 1: Vérification profonde + filtrage des null
        final rawSupports =
            (data['rows'] as List?)?.where((item) => item != null).toList() ??
            [];

        print('[DEBUG] Raw supports (après filtrage): $rawSupports');

        // Correction 2: Validation supplémentaire des entrées
        final supports =
            rawSupports
                .whereType<Map<String, dynamic>>()
                .where(
                  (item) => item['_id'] != null && item['supportName'] != null,
                )
                .toList();

        print('[DEBUG] Supports valides trouvés: ${supports.length}');

        setState(() {
          _availableSupports =
              supports.map<TypeSupport>((json) {
                return TypeSupport.fromJson(json);
              }).toList();
        });
      } else {
        throw Exception(
          'Erreur HTTP ${response.statusCode}: ${response.reasonPhrase}',
        );
      }
    } catch (e) {
      print('[ERREUR] Fetch supports: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erreur de chargement des supports: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

@override
Widget build(BuildContext context) {
  // Determine which tables to show based on contract type
  bool showHardTable = widget.contract.type == "SUPPORT AND MAINTENANCE HARD" || 
                      widget.contract.type == "SUPPORT AND MAINTENANCE SOFT AND HARD" ||
                      widget.contract.type == "INFOGERANCE";

  bool showSoftTable = widget.contract.type == "SUPPORT AND MAINTENANCE SOFT" || 
                      widget.contract.type == "SUPPORT AND MAINTENANCE SOFT AND HARD" ||
                      widget.contract.type == "INFOGERANCE";

  return Scaffold(
    appBar: Headeradmin(title: "Site Details"),
    backgroundColor: Colors.white,
    body: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildSiteNameCard(),
            const SizedBox(height: 20),
            
            // Conditionally show hard equipment table
            if (showHardTable) ...[
              _buildHardEquipmentCard(),
              const SizedBox(height: 20),
            ],
            
            // Conditionally show soft equipment table
            if (showSoftTable) ...[
              _buildSoftEquipmentCard(),
              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    ),
  );
}

  Widget _buildSiteNameCard() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      color: Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 22),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: Colors.blue[200],
              child: Icon(Icons.location_on, color: Colors.blue[800], size: 34),
            ),
            const SizedBox(width: 22),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.site.name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.place, color: Colors.blueGrey[400], size: 18),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          widget.site.address,
                          style: TextStyle(
                            fontSize: 15,
                            color: Colors.blueGrey[700],
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.assignment,
                        color: Colors.blueGrey[400],
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Contract: ',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.blueGrey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          widget.contractName,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.blue[900],
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHardEquipmentCard() {
    final totalPages = (_hardEquipmentList.length / _itemsPerPageHard).ceil();
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.build, color: Colors.blue[800], size: 28),
                    const SizedBox(width: 12),
                    const Text(
                      'List of Hard Equipment',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.add_circle_outline, color: Colors.blue[800]),
                  onPressed: _showAddHardEquipmentDialog,
                  iconSize: 28,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildEquipmentTable(_currentHardEquipmentList, Colors.blue[800]!),
            const SizedBox(height: 10),
            _buildPaginationControls(
              currentPage: _currentHardPage,
              totalPages: totalPages,
              onPageChanged: (p) => setState(() => _currentHardPage = p),
              color: Colors.blue[800]!,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSoftEquipmentCard() {
    final totalPages = (_softEquipmentList.length / _itemsPerPageSoft).ceil();
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.laptop_windows,
                      color: Colors.blue[800],
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'List of Soft Equipment',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.add_circle_outline, color: Colors.blue[800]),
                  onPressed: _showAddSoftEquipmentDialog,
                  iconSize: 28,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSoftEquipmentTable(
              _currentSoftEquipmentList,
              Colors.blue[800]!,
            ),
            const SizedBox(height: 10),
            _buildPaginationControls(
              currentPage: _currentSoftPage,
              totalPages: totalPages,
              onPageChanged: (p) => setState(() => _currentSoftPage = p),
              color: Colors.blue[800]!,
            ),
          ],
        ),
      ),
    );
  }

  void _deleteSoftEquipment(SoftwareEquipment eq) async {
    try {
      await http.post(
        Uri.parse('${ApiService.baseUrl}/equipment/deleteSoftEquipment'),
        headers: await ApiService.getHeaders(),
        body: json.encode({'_id': eq.id, 'siteId': widget.site.id}),
      );
      await _loadExistingEquipment();
      setState(() {});
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Delete failed: ${e.toString()}')));
    }
  }

  Widget _buildPaginationControls({
    required int currentPage,
    required int totalPages,
    required ValueChanged<int> onPageChanged,
    required Color color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        IconButton(
          icon: Icon(
            Icons.navigate_before,
            color: currentPage > 0 ? color : Colors.grey,
          ),
          onPressed:
              currentPage > 0 ? () => onPageChanged(currentPage - 1) : null,
        ),
        Text(
          'Page ${currentPage + 1} of $totalPages',
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
        IconButton(
          icon: Icon(
            Icons.navigate_next,
            color: currentPage < totalPages - 1 ? color : Colors.grey,
          ),
          onPressed:
              currentPage < totalPages - 1
                  ? () => onPageChanged(currentPage + 1)
                  : null,
        ),
      ],
    );
  }

  Widget _buildEquipmentTable(List<Equipment> list, Color color) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: DataTable(
              columnSpacing: 28,
              dataRowHeight: 64,
              headingRowHeight: 48,
              headingTextStyle: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 14,
                letterSpacing: 0.2,
              ),
              dataTextStyle: const TextStyle(
                fontSize: 13,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
              decoration: const BoxDecoration(color: Colors.transparent),
              columns: [
                _buildDataColumn('Name', color),
                _buildDataColumn('Serial #', color),
                _buildDataColumn('Support Name', color),
                _buildDataColumn('Support ID', color),
                _buildDataColumn('Days Left\nContract', color),
                _buildDataColumn('Days Left\nSupport', color),
                _buildDataColumn('Status', color),
                _buildDataColumn('Action', color),
              ],
              rows:
                  list.isEmpty
                      ? [
                        DataRow(
                          cells: List.generate(
                            8,
                            (index) => const DataCell(
                              Center(
                                child: Text(
                                  'No data',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]
                      : list.map((eq) {
                        return DataRow(
                          color: MaterialStateProperty.resolveWith<Color?>((
                            Set<MaterialState> states,
                          ) {
                            if (states.contains(MaterialState.selected)) {
                              return Colors.blue[50];
                            }
                            return null;
                          }),
                          cells: [
                            DataCell(
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: color.withOpacity(0.12),
                                    child: Icon(
                                      Icons.memory,
                                      color: color,
                                      size: 18,
                                    ),
                                    radius: 16,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      eq.nomPice,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DataCell(Text(eq.SN)),
                            DataCell(
                              Text(
                                eq.supportName ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                eq.supportId ?? '',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.blueGrey,
                                ),
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue[50],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  eq.daysLeftContract,
                                  style: TextStyle(
                                    color:
                                        eq.daysLeftContract == 'Expired'
                                            ? Colors.red[700]
                                            : color,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue[50],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  eq.daysLeftSupport,
                                  style: const TextStyle(
                                    color: Colors.indigo,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(_buildStatusBadge(eq.status)),
                            DataCell(
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: Colors.red[700],
                                  size: 22,
                                ),
                                tooltip: 'Delete',
                                splashRadius: 22,
                                onPressed: () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder:
                                        (ctx) => AlertDialog(
                                          title: const Text('Confirm Deletion'),
                                          content: Text(
                                            'Are you sure you want to delete this equipment?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed:
                                                  () => Navigator.of(
                                                    ctx,
                                                  ).pop(false),
                                              child: const Text('Cancel'),
                                            ),
                                            ElevatedButton(
                                              onPressed:
                                                  () => Navigator.of(
                                                    ctx,
                                                  ).pop(true),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Colors.red[700],
                                              ),
                                              child: const Text('Delete'),
                                            ),
                                          ],
                                        ),
                                  );
                                  if (confirmed == true) {
                                    _deleteEquipment(eq);
                                  }
                                },
                              ),
                            ),
                          ],
                        );
                      }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSoftEquipmentTable(List<SoftwareEquipment> list, Color color) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: DataTable(
              columnSpacing: 28,
              dataRowHeight: 64,
              headingRowHeight: 48,
              headingTextStyle: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 14,
                letterSpacing: 0.2,
              ),
              dataTextStyle: const TextStyle(
                fontSize: 13,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
              decoration: const BoxDecoration(color: Colors.transparent),
              columns: [
                _buildDataColumn('Name', color),
                _buildDataColumn('Version', color),
                _buildDataColumn('Constructor', color),
                _buildDataColumn('Support Name', color),
                _buildDataColumn('Days Left\nContract', color),
                _buildDataColumn('Days Left\nSupport', color),
                _buildDataColumn('Status', color),
                _buildDataColumn('Action', color),
              ],
              rows:
                  list.isEmpty
                      ? [
                        DataRow(
                          cells: List.generate(
                            8,
                            (index) => const DataCell(
                              Center(
                                child: Text(
                                  'No data',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]
                      : list.map((eq) {
                        return DataRow(
                          color: MaterialStateProperty.resolveWith<Color?>((
                            Set<MaterialState> states,
                          ) {
                            if (states.contains(MaterialState.selected)) {
                              return Colors.blue[50];
                            }
                            return null;
                          }),
                          cells: [
                            DataCell(
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: color.withOpacity(0.12),
                                    child: Icon(
                                      Icons.laptop_windows,
                                      color: color,
                                      size: 18,
                                    ),
                                    radius: 16,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      eq.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DataCell(Text(eq.version)),
                            DataCell(Text(eq.constructor)),
                            DataCell(
                              Text(
                                eq.supportName ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue[50],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  eq.daysLeftContract,
                                  style: TextStyle(
                                    color:
                                        eq.daysLeftContract == 'Expired'
                                            ? Colors.red[700]
                                            : color,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue[50],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  eq.daysLeftSupport,
                                  style: const TextStyle(
                                    color: Colors.indigo,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(_buildStatusBadge(eq.status)),
                            DataCell(
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: Colors.red[800],
                                  size: 22,
                                ),
                                tooltip: 'Delete',
                                splashRadius: 22,
                                onPressed: () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder:
                                        (ctx) => AlertDialog(
                                          title: const Text('Confirm Deletion'),
                                          content: const Text(
                                            'Are you sure you want to delete this equipment?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed:
                                                  () => Navigator.of(
                                                    ctx,
                                                  ).pop(false),
                                              child: const Text(
                                                'Cancel',
                                                style: TextStyle(
                                                  color: Colors.black,
                                                ),
                                              ),
                                            ),
                                            ElevatedButton(
                                              onPressed:
                                                  () => Navigator.of(
                                                    ctx,
                                                  ).pop(true),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Colors.red[800],
                                                foregroundColor: Colors.white,
                                              ),
                                              child: const Text('Delete'),
                                            ),
                                          ],
                                        ),
                                  );
                                  if (confirmed == true) {
                                    _deleteSoftEquipment(eq);
                                  }
                                },
                              ),
                            ),
                          ],
                        );
                      }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  DataRow _buildSoftDataRow(SoftwareEquipment eq) => DataRow(
    cells: [
      DataCell(Text(eq.name)),
      DataCell(Text(eq.version)),
      DataCell(Text(eq.constructor)),
      DataCell(Text(eq.supportName ?? '')),
      DataCell(Text(eq.daysLeftContract)),
      DataCell(Text(eq.daysLeftSupport)),
      DataCell(_buildStatusBadge(eq.status)),
      DataCell(
        IconButton(
          icon: Icon(Icons.delete_outline, color: Colors.blue[800]),
          onPressed: () => _deleteSoftEquipment(eq),
        ),
      ),
    ],
  );

  DataColumn _buildDataColumn(String label, Color color) => DataColumn(
    label: Text(
      label,
      style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 12),
    ),
  );

  DataRow _buildDataRow(Equipment eq) => DataRow(
    cells: [
      DataCell(Text(eq.nomPice)),
      DataCell(Text(eq.SN)),
      DataCell(Text(eq.supportName ?? '')),
      DataCell(Text(eq.supportId ?? '')),
      DataCell(Text(eq.daysLeftContract)),
      DataCell(Text(eq.daysLeftSupport)),
      DataCell(_buildStatusBadge(eq.status)),
      DataCell(
        IconButton(
          icon: Icon(Icons.delete_outline, color: Colors.red[800]),
          onPressed: () => _deleteEquipment(eq),
        ),
      ),
    ],
  );

  Widget _buildStatusBadge(String status) {
    final c =
        status.toLowerCase() == 'active'
            ? Colors.green[600]!
            : status.toLowerCase() == 'expiring'
            ? Colors.orange[800]!
            : Colors.grey[600]!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        status,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }

  void _deleteEquipment(Equipment eq) async {
    try {
      await http.post(
        Uri.parse('${ApiService.baseUrl}/equipment/deleteEquipment'),
        headers: await ApiService.getHeaders(),
        body: json.encode({
          '_id': eq.id, // Envoyer l'ID correctement
          'siteId': widget.site.id,
        }),
      );
      setState(() => _hardEquipmentList.remove(eq));
    } catch (e) {
      // Gestion d'erreur
    }
  }

  void _showAddHardEquipmentDialog() {
    String? chosenName;
    String? chosenId;
    final TextEditingController _hardStartDateSupportController =
        TextEditingController();
    final TextEditingController _hardEndDateSupportController =
        TextEditingController();

    showDialog(
      context: context,
      builder:
          (_) => StatefulBuilder(
            builder: (ctx, setState) {
              return Dialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                insetPadding: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.all(10),
                              child: Icon(
                                Icons.memory,
                                color: Colors.blue[700],
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Add Hard Equipment',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        TextField(
                          controller: _hardNameController,
                          decoration: InputDecoration(
                            labelText: 'Equipment Name',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            prefixIcon: const Icon(
                              Icons.label_important_outlined,
                            ),
                            filled: true,
                            fillColor: Colors.grey[100],
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _hardSerialController,
                          decoration: InputDecoration(
                            labelText: 'Serial Number',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            prefixIcon: const Icon(
                              Icons.confirmation_number_outlined,
                            ),
                            filled: true,
                            fillColor: Colors.grey[100],
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _hardEndDateController,
                          readOnly: true,
                          decoration: InputDecoration(
                            labelText: 'End Date Contract',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            suffixIcon: const Icon(Icons.calendar_today),
                            filled: true,
                            fillColor: Colors.grey[100],
                          ),
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (date != null) {
                              _hardEndDateController.text = DateFormat(
                                'MM/dd/yyyy',
                              ).format(date);
                            }
                          },
                        ),
                        const SizedBox(height: 18),
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.support_agent,
                            color: Colors.blue,
                          ),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            side: BorderSide(color: Colors.blue[200]!),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: Colors.blue[50],
                          ),
                          onPressed: () async {
                            final sel = await showDialog<TypeSupport>(
                              context: context,
                              builder:
                                  (_) => SimpleDialog(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    title: const Text('Select Support'),
                                    children:
                                        _availableSupports.isEmpty
                                            ? [
                                              const ListTile(
                                                title: Text(
                                                  'No support available',
                                                ),
                                              ),
                                            ]
                                            : _availableSupports.map((s) {
                                              return SimpleDialogOption(
                                                onPressed:
                                                    () => Navigator.pop(
                                                      context,
                                                      s,
                                                    ),
                                                child: ListTile(
                                                  leading: const Icon(
                                                    Icons.support,
                                                    color: Colors.blue,
                                                  ),
                                                  title: Text(s.supportName),
                                                  subtitle: Text('ID: ${s.id}'),
                                                ),
                                              );
                                            }).toList(),
                                  ),
                            );
                            if (sel != null) {
                              setState(() {
                                chosenName = sel.supportName;
                                chosenId = sel.id;
                              });
                            }
                          },
                          label: Text(
                            chosenName == null
                                ? 'Add Support'
                                : 'Support: $chosenName (ID: $chosenId)',
                            style: TextStyle(fontWeight: FontWeight.w500, color: Colors.blue[700]!),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 44,
                                child: TextField(
                                  controller: _hardStartDateSupportController,
                                  readOnly: true,
                                  decoration: InputDecoration(
                                    labelText: 'Start Date Support',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    suffixIcon: const Icon(
                                      Icons.calendar_today,
                                    ),
                                    filled: true,
                                    fillColor: Colors.grey[100],
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 12,
                                    ),
                                  ),
                                  style: const TextStyle(fontSize: 13),
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: DateTime.now(),
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2100),
                                    );
                                    if (date != null) {
                                      _hardStartDateSupportController.text =
                                          DateFormat('MM/dd/yyyy').format(date);
                                    }
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SizedBox(
                                height: 44,
                                child: TextField(
                                  controller: _hardEndDateSupportController,
                                  readOnly: true,
                                  decoration: InputDecoration(
                                    labelText: 'End Date Support',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    suffixIcon: const Icon(
                                      Icons.calendar_today,
                                    ),
                                    filled: true,
                                    fillColor: Colors.grey[100],
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 12,
                                    ),
                                  ),
                                  style: const TextStyle(fontSize: 13),
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: DateTime.now(),
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2100),
                                    );
                                    if (date != null) {
                                      _hardEndDateSupportController.text =
                                          DateFormat('MM/dd/yyyy').format(date);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                icon: const Icon(
                                  Icons.save_alt,
                                  color: Colors.white,
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue[700],
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                                onPressed: () async {
                                  if (_hardNameController.text.isNotEmpty &&
                                      _hardSerialController.text.isNotEmpty &&
                                      chosenId != null) {
                                    try {
                                      final endContractDate = DateFormat(
                                        'MM/dd/yyyy',
                                      ).parse(_hardEndDateController.text);
                                      final startSupportDate = DateFormat(
                                        'MM/dd/yyyy',
                                      ).parse(
                                        _hardStartDateSupportController.text,
                                      );
                                      final endSupportDate = DateFormat(
                                        'MM/dd/yyyy',
                                      ).parse(
                                        _hardEndDateSupportController.text,
                                      );

                                      final response =
                                          await ApiService.createHardEquipment(
                                            siteId: widget.site.id,
                                            contractId: widget.contractId,
                                            nomPice: _hardNameController.text,
                                            SN: _hardSerialController.text,
                                            typeSupportId: chosenId!,
                                            startDateSupport:
                                                startSupportDate
                                                    .toIso8601String(),
                                            endDateSupport:
                                                endSupportDate
                                                    .toIso8601String(),
                                            endDateContract:
                                                endContractDate
                                                    .toIso8601String(),
                                          );

                                      if (response['err'] == false) {
                                        await _loadExistingEquipment();
                                        final totalPages =
                                            (_hardEquipmentList.length /
                                                    _itemsPerPageHard)
                                                .ceil();
                                        setState(() {
                                          _currentHardPage =
                                              totalPages > 0
                                                  ? totalPages - 1
                                                  : 0;
                                        });
                                        _clearHardControllers();
                                        Navigator.pop(context);
                                      } else {
                                        throw Exception(
                                          response['message'] ??
                                              'Unknown error',
                                        );
                                      }
                                    } catch (e) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Creation failed: ${e.toString()}',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                                label: const Text(
                                  'Save',
                                  style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.blue,
                                ),
                                style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  side: BorderSide(color: Colors.blue[200]!),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                                onPressed: () {
                                  _clearHardControllers();
                                  Navigator.pop(context);
                                },
                                label: const Text(
                                  'Close',
                                  style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.blue,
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

  void _showAddSoftEquipmentDialog() {
    String? chosenSupportName;
    String? chosenSupportId;
    final TextEditingController _versionController = TextEditingController();
    final TextEditingController _constructorController =
        TextEditingController();
    final TextEditingController _softStartDateSupportController =
        TextEditingController();
    final TextEditingController _softEndDateSupportController =
        TextEditingController();

    showDialog(
      context: context,
      builder:
          (_) => StatefulBuilder(
            builder: (ctx, setState) {
              return Dialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                insetPadding: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.all(10),
                              child: Icon(
                                Icons.laptop_windows,
                                color: Colors.blue[700],
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Add Soft Equipment',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        TextField(
                          controller: _softNameController,
                          decoration: InputDecoration(
                            labelText: 'Equipment Name',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            prefixIcon: const Icon(
                              Icons.label_important_outlined,
                            ),
                            filled: true,
                            fillColor: Colors.grey[100],
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _versionController,
                          decoration: InputDecoration(
                            labelText: 'Version',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            prefixIcon: const Icon(Icons.verified),
                            filled: true,
                            fillColor: Colors.grey[100],
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _constructorController,
                          decoration: InputDecoration(
                            labelText: 'Constructor',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            prefixIcon: const Icon(Icons.business),
                            filled: true,
                            fillColor: Colors.grey[100],
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _softEndDateController,
                          readOnly: true,
                          decoration: InputDecoration(
                            labelText: 'End Date Contract',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            suffixIcon: const Icon(Icons.calendar_today),
                            filled: true,
                            fillColor: Colors.grey[100],
                          ),
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (date != null) {
                              _softEndDateController.text = DateFormat(
                                'MM/dd/yyyy',
                              ).format(date);
                            }
                          },
                        ),
                        const SizedBox(height: 18),
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.support_agent,
                            color: Colors.blue,
                          ),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            side: BorderSide(color: Colors.blue[200]!),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: Colors.blue[50],
                          ),
                          onPressed: () async {
                            final sel = await showDialog<TypeSupport>(
                              context: context,
                              builder:
                                  (_) => SimpleDialog(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    title: const Text('Select Support'),
                                    children:
                                        _availableSupports.isEmpty
                                            ? [
                                              const ListTile(
                                                title: Text(
                                                  'No support available',
                                                ),
                                              ),
                                            ]
                                            : _availableSupports.map((s) {
                                              return SimpleDialogOption(
                                                onPressed:
                                                    () => Navigator.pop(
                                                      context,
                                                      s,
                                                    ),
                                                child: ListTile(
                                                  leading: const Icon(
                                                    Icons.support,
                                                    color: Colors.blue,
                                                  ),
                                                  title: Text(s.supportName),
                                                  subtitle: Text('ID: ${s.id}'),
                                                ),
                                              );
                                            }).toList(),
                                  ),
                            );
                            if (sel != null) {
                              setState(() {
                                chosenSupportName = sel.supportName;
                                chosenSupportId = sel.id;
                              });
                            }
                          },
                          label: Text(
                            chosenSupportName == null
                                ? 'Add Support'
                                : 'Support: $chosenSupportName (ID: $chosenSupportId)',
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 44,
                                child: TextField(
                                  controller: _softStartDateSupportController,
                                  readOnly: true,
                                  decoration: InputDecoration(
                                    labelText: 'Start Date Support',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    suffixIcon: const Icon(
                                      Icons.calendar_today,
                                    ),
                                    filled: true,
                                    fillColor: Colors.grey[100],
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 12,
                                    ),
                                  ),
                                  style: const TextStyle(fontSize: 13),
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: DateTime.now(),
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2100),
                                    );
                                    if (date != null) {
                                      _softStartDateSupportController.text =
                                          DateFormat('MM/dd/yyyy').format(date);
                                    }
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SizedBox(
                                height: 44,
                                child: TextField(
                                  controller: _softEndDateSupportController,
                                  readOnly: true,
                                  decoration: InputDecoration(
                                    labelText: 'End Date Support',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    suffixIcon: const Icon(
                                      Icons.calendar_today,
                                    ),
                                    filled: true,
                                    fillColor: Colors.grey[100],
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 12,
                                    ),
                                  ),
                                  style: const TextStyle(fontSize: 13),
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: DateTime.now(),
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2100),
                                    );
                                    if (date != null) {
                                      _softEndDateSupportController.text =
                                          DateFormat('MM/dd/yyyy').format(date);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                icon: const Icon(
                                  Icons.save_alt,
                                  color: Colors.white,
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue[700],
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                                onPressed: () async {
                                  if (_softNameController.text.isNotEmpty &&
                                      _versionController.text.isNotEmpty &&
                                      _constructorController.text.isNotEmpty &&
                                      chosenSupportId != null) {
                                    try {
                                      final response =
                                          await ApiService.createSoftEquipment(
                                            siteId: widget.site.id,
                                            contractId: widget.contractId,
                                            equipmentName:
                                                _softNameController.text,
                                            version: _versionController.text,
                                            constructure:
                                                _constructorController.text,
                                            typeSupportId: chosenSupportId!,
                                            startDateSupport:
                                                _softStartDateSupportController
                                                    .text,
                                            endDateSupport:
                                                _softEndDateSupportController
                                                    .text,
                                            endDateContract:
                                                _softEndDateController.text,
                                          );
                                      if (response['err'] == false) {
                                        await _loadExistingEquipment();
                                        final totalPages =
                                            (_softEquipmentList.length /
                                                    _itemsPerPageSoft)
                                                .ceil();
                                        setState(() {
                                          _currentSoftPage =
                                              totalPages > 0
                                                  ? totalPages - 1
                                                  : 0;
                                        });
                                        _clearSoftControllers();
                                        _versionController.clear();
                                        _constructorController.clear();
                                        _softStartDateSupportController.clear();
                                        _softEndDateSupportController.clear();
                                        Navigator.pop(context);
                                      } else {
                                        throw Exception(
                                          response['message'] ??
                                              'Unknown error',
                                        );
                                      }
                                    } catch (e) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Error: ${e.toString()}',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                                label: const Text(
                                  'Save',
                                  style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.blue,
                                ),
                                style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  side: BorderSide(color: Colors.blue[200]!),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                                onPressed: () {
                                  _clearSoftControllers();
                                  _versionController.clear();
                                  _constructorController.clear();
                                  _softStartDateSupportController.clear();
                                  _softEndDateSupportController.clear();
                                  Navigator.pop(context);
                                },
                                label: const Text(
                                  'Save',
                                  style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.blue,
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

  DateTime _parseDate(String dateString, String fieldName) {
    try {
      return DateFormat('MM/dd/yyyy').parse(dateString);
    } catch (e) {
      throw Exception('Invalid $fieldName format');
    }
  }

  String _calculateDaysLeft(String endDate) {
    if (endDate.isEmpty) return 'N/A';
    try {
      final end = DateFormat('MM/dd/yyyy').parse(endDate);
      final diff = end.difference(DateTime.now()).inDays;
      return '$diff Days';
    } catch (e) {
      return 'Date invalide';
    }
  }

  void _clearHardControllers() {
    _hardNameController.clear();
    _hardSerialController.clear();
    _hardEndDateController.clear();
  }

  void _clearSoftControllers() {
    _softNameController.clear();
    _softSerialController.clear();
    _softEndDateController.clear();
  }
}
