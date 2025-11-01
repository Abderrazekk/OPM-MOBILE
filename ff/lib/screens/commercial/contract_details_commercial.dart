import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../widgets/Header.dart';

class Technicien {
  final String id;
  final String firstName;
  final String lastName;

  Technicien({
    required this.id,
    required this.firstName,
    required this.lastName,
  });

  factory Technicien.fromJson(Map<String, dynamic> json) {
    return Technicien(
      id: json['_id'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
    );
  }
}

class Commercial {
  final String id;
  final String firstName;
  final String lastName;

  Commercial({
    required this.id,
    required this.firstName,
    required this.lastName,
  });

  factory Commercial.fromJson(Map<String, dynamic> json) {
    return Commercial(
      id: json['_id'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
    );
  }
}

class ContractDetailsCommercialScreen extends StatefulWidget {
  static const routeName = '/contract-details';
  final String contractId;
  final String contractName;
  final String siteName;
  final String contractType;
  final String contractNature;
  final DateTime startDate;
  final DateTime endDate;
  final String dueDate;
  final String sla;

  ContractDetailsCommercialScreen({
    super.key,
    required this.contractId,
    required this.contractName,
    required this.siteName,
    required this.contractType,
    required this.contractNature,
    required this.startDate,
    required this.endDate,
    required this.dueDate,
    required this.sla,
  });

  @override
  State<ContractDetailsCommercialScreen> createState() =>
      _ContractDetailsCommercialScreenState();
}

class _ContractDetailsCommercialScreenState
    extends State<ContractDetailsCommercialScreen> {
  String _companyName = '';
  final DateFormat dateFormat = DateFormat('MM/dd/yyyy');
  Map<String, dynamic> _contractDetails = {};
  bool _isLoading = true;
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _pmvs = [];
  List<Map<String, dynamic>> _teamMembers = [];

  @override
  void initState() {
    super.initState();
    _loadContractDetails();
  }

  Future<void> _loadContractDetails() async {
    try {
      final details = await _fetchContractDetails();
      if (details['rows'] == null) throw 'Contract data is empty';

      final folderId = details['rows']['folderId']?.toString() ?? '';
      if (folderId.isNotEmpty) {
        final folderResponse = await http.get(
          Uri.parse('http://10.0.2.2:3000/api/folder/getFolderById/$folderId'),
        );
        if (folderResponse.statusCode == 200) {
          final folderData = jsonDecode(folderResponse.body);
          _companyName = folderData['rows']['name']?.toString() ?? '';
        }
      }

      if (mounted) {
        setState(() {
          _contractDetails = details;
          _teamMembers = _parseTeamMembers(details);
          _customers = _parseCustomers(details);
          _pmvs = _parsePMVs(details);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<Map<String, dynamic>> _parsePMVs(Map<String, dynamic> contractData) {
    final pmvs = contractData['rows']?['Vistepreventive'] as List? ?? [];
    return pmvs.map<Map<String, dynamic>>((pmv) {
      return {
        'id': pmv['_id']?.toString() ?? '',
        'title': pmv['title'] ?? '',
        'startDate': pmv['startDate'] != null
            ? DateFormat('yyyy-MM-dd').format(DateTime.parse(pmv['startDate']))
            : '',
        'endDate': pmv['endDate'] != null
            ? DateFormat('yyyy-MM-dd').format(DateTime.parse(pmv['endDate']))
            : '',
        'status': pmv['status'] ?? 'Pending',
        'siteName': pmv['siteID']?['nomSite'] ?? '',
        'technicians': (pmv['technicians'] as List? ?? []).map((tech) {
          return {
            'id': tech['_id']?.toString() ?? '',
            'name': '${tech['firstName']} ${tech['lastName']}',
          };
        }).toList(),
      };
    }).toList();
  }

  Future<Map<String, dynamic>> _fetchContractDetails() async {
    try {
      final response = await http.get(
        Uri.parse(
          'http://10.0.2.2:3000/api/contract/getContractById/${widget.contractId}',
        ),
      );
      final responseBody = jsonDecode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw 'HTTP Error: ${response.statusCode}';
    } catch (e) {
      throw 'Fetch error: $e';
    }
  }

  List<Map<String, dynamic>> _parseTeamMembers(
    Map<String, dynamic> contractData,
  ) {
    final List<Map<String, dynamic>> members = [];

    // Récupérer les techniciens
    final technicians = (contractData['rows']?['technicians'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(
          (t) => {
            'id': t['technician']?['_id']?.toString() ?? '',
            'name':
                '${t['technician']?['firstName']} ${t['technician']?['lastName']}',
            'role': 'Technician',
            'isTeamLeader': t['teamLeader'] ?? false,
          },
        )
        .toList();

    members.addAll(technicians);

    // Récupérer le commercial existant
    final commercial =
        contractData['rows']?['commercial'] as Map<String, dynamic>?;
    if (commercial != null) {
      members.add({
        'id': commercial['_id']?.toString() ?? '',
        'name': '${commercial['firstName']} ${commercial['lastName']}',
        'role': 'Commercial',
        'isTeamLeader': false,
      });
    }

    return members;
  }

  List<Map<String, dynamic>> _parseCustomers(
    Map<String, dynamic> contractData,
  ) {
    final clients = contractData['rows']?['clients'] as List? ?? [];
    return clients.map<Map<String, dynamic>>((client) {
      return {
        'id': client['_id']?.toString() ?? '',
        'name': '${client['firstName']} ${client['lastName']}',
        'email': client['email'] ?? 'Email non fourni',
        'phone': client['phoneNumber']?.toString() ?? 'Non renseigné',
        'role': client['role'] ?? 'clientUser',
        'status': (client['valid'] ?? false) ? 'Actif' : 'Inactif',
      };
    }).toList();
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange[100]!;
      case 'in progress':
        return Colors.blue[100]!;
      case 'done':
        return Colors.green[100]!;
      default:
        return Colors.grey[100]!;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: const Header(title: 'Contract Details'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildContractHeader(),
            const SizedBox(height: 32),
            _buildContractInformation(),
            const SizedBox(height: 32),
            _buildSlaSection(),
            const SizedBox(height: 32),
            _buildTeamManagementSection(),
            const SizedBox(height: 32),
            _buildCustomerManagementSection(),
            const SizedBox(height: 32),
            _buildPmvSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildContractHeader() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Centered header title
            Text(
              '${widget.contractType} - ${widget.contractNature}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                color: Colors.blueGrey[900],
                fontWeight: FontWeight.bold,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 30),
            // Bottom row with details
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Contract details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.contractName} - ${widget.siteName}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.blueGrey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContractInformation() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_today, color: Colors.blue[800], size: 22),
                const SizedBox(width: 8),
                Text(
                  'Contract Timeline',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildDateRow('Start Date', dateFormat.format(widget.startDate)),
            _buildDivider(),
            _buildDateRow('End Date', dateFormat.format(widget.endDate)),
            _buildDivider(),
            _buildDateRow('Due Date', widget.dueDate),
          ],
        ),
      ),
    );
  }

  Widget _buildDateRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.blueGrey[600],
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: Colors.blueGrey[900],
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(height: 1, color: Colors.grey[200], thickness: 1);
  }

  Widget _buildSlaSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.av_timer, color: Colors.blue[800], size: 22),
                const SizedBox(width: 8),
                Text(
                  'Service Level Agreement',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[100]!, width: 1),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.blue[800], size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.sla} Hours',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue[800],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamManagementSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.people_alt, color: Colors.blue[800]),
                const SizedBox(width: 8),
                Text(
                  'Team Management',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Role')),
                  DataColumn(label: Text('Team Leader')),
                ],
                rows: _teamMembers.map((member) {
                  final isCommercial = member['role'] == 'Commercial';

                  return DataRow(
                    cells: [
                      DataCell(Text(member['name'] ?? '')),
                      DataCell(Text(member['role'] ?? '')),
                      DataCell(
                        isCommercial
                            ? const SizedBox()
                            : Text(
                                member['isTeamLeader'] == true
                                    ? 'Yes'
                                    : 'No',
                              ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
            if (_teamMembers.isEmpty)
              Container(
                height: 100,
                alignment: Alignment.center,
                child: Text(
                  'No team members found',
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerManagementSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.group, color: Colors.blue[800], size: 24),
                const SizedBox(width: 12),
                Text(
                  'Customer Management',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Email')),
                  DataColumn(label: Text('Phone')),
                  DataColumn(label: Text('Role')),
                  DataColumn(label: Text('Status')),
                ],
                rows: _customers.map((client) {
                  return DataRow(
                    cells: [
                      DataCell(Text(client['name'] ?? 'No name')),
                      DataCell(Text(client['email'] ?? 'No email')),
                      DataCell(Text(client['phone']?.toString() ?? 'No phone')),
                      DataCell(Text(
                        client['role'] == 'clientUser' ? 'User' : 'Manager',
                      )),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: client['status'] == 'Active'
                                ? Colors.green[100]
                                : Colors.red[100],
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(client['status'] ?? 'Unknown'),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPmvSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.engineering, color: Colors.blue[800], size: 24),
                const SizedBox(width: 12),
                Text(
                  'Preventive Maintenance Visit',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Title')),
                  DataColumn(label: Text('Start Date')),
                  DataColumn(label: Text('End Date')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Site')),
                  DataColumn(label: Text('Assigned To')),
                ],
                rows: _pmvs.map((visit) {
                  return DataRow(
                    cells: [
                      DataCell(Text(visit['title'])),
                      DataCell(Text(visit['startDate'])),
                      DataCell(Text(visit['endDate'])),
                      DataCell(
                        Chip(
                          label: Text(visit['status']),
                          backgroundColor: _getStatusColor(visit['status']),
                        ),
                      ),
                      DataCell(Text(visit['siteName'])),
                      DataCell(
                        Wrap(
                          spacing: 4,
                          children: (visit['technicians'] as List)
                              .map<Widget>(
                                (tech) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: Text(
                                    tech['name'],
                                    style: const TextStyle(
                                      color: Colors.blueGrey,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}