import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../widgets/header.dart';
import 'folder_detail_commercial.dart';
import '../../services/api_service.dart';
import '../../models/support_item.dart';

// TODO: Replace the following with the correct import if Site is defined elsewhere
class Site {
  final String id;
  final String name;
  final String address;
  Site({required this.id, required this.name, required this.address});
}

// TODO: Replace the following with the correct import if Contract is defined elsewhere
class Contract {
  final String type;
  Contract({required this.type});
}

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

class SiteInformationCommercialScreen extends StatefulWidget {
  final Site site;
  final String contractName;
  final String contractId;
  final Contract contract;
  const SiteInformationCommercialScreen({
    super.key,
    required this.site,
    required this.contractName,
    required this.contractId,
    required this.contract,
  });

  @override
  State<SiteInformationCommercialScreen> createState() =>
      _SiteInformationCommercialScreenState();
}

class _SiteInformationCommercialScreenState
    extends State<SiteInformationCommercialScreen> {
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
    bool showHardTable =
        widget.contract.type == "SUPPORT AND MAINTENANCE HARD" ||
        widget.contract.type == "SUPPORT AND MAINTENANCE SOFT AND HARD" ||
        widget.contract.type == "INFOGERANCE";

    bool showSoftTable =
        widget.contract.type == "SUPPORT AND MAINTENANCE SOFT" ||
        widget.contract.type == "SUPPORT AND MAINTENANCE SOFT AND HARD" ||
        widget.contract.type == "INFOGERANCE";

    return Scaffold(
      appBar: Header(title: "Site Details"),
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
                  onPressed: null,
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
                  onPressed: null,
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
          onPressed: null,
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
