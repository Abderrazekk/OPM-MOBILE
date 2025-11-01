import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';
import '../../providers/auth_provider.dart';
import '../widgets/header.dart';
import 'package:ff/screens/widgets/app_navigation_technicien.dart';
import 'solution_tech.dart';
import 'package:url_launcher/url_launcher.dart';





class TechnicianSelectionDialog extends StatefulWidget {
  final List<Map<String, dynamic>> technicians;

  const TechnicianSelectionDialog({super.key, required this.technicians});

  @override
  State<TechnicianSelectionDialog> createState() => _TechnicianSelectionDialogState();
}

class _TechnicianSelectionDialogState extends State<TechnicianSelectionDialog> {
  final Map<String, bool> _selectedTechnicians = {};

  @override
  void initState() {
    super.initState();
    // Initialiser la sélection
    for (var tech in widget.technicians) {
      _selectedTechnicians[tech['_id']] = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Assigner à'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: widget.technicians.length,
          itemBuilder: (context, index) {
            final tech = widget.technicians[index];
            return CheckboxListTile(
              title: Text('${tech['firstName']} ${tech['lastName']}'),
              value: _selectedTechnicians[tech['_id']],
              onChanged: (value) {
                setState(() {
                  _selectedTechnicians[tech['_id']] = value!;
                });
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _selectedTechnicians),
          child: const Text('Assigner'),
        ),
      ],
    );
  }
}

class RapportItem {
  final String id;
  final String title;
  final String url;
  final String date;

  RapportItem({
    required this.id,
    required this.title,
    required this.url,
    required this.date,
  });

  factory RapportItem.fromJson(Map<String, dynamic> json) {
    // Format date
    String formattedDate = '';
    if (json['createdAt'] != null) {
      try {
        final date = DateTime.parse(json['createdAt']);
        formattedDate = DateFormat('dd MMM yyyy').format(date);
      } catch (e) {
        formattedDate = 'Unknown date';
      }
    }

    return RapportItem(
      id: json['_id'],
      title: json['title'] ?? 'Rapport',
      url: json['path'] ?? '',
      date: formattedDate,
    );
  }
}


class TicketItem {
  final String id;
  final String ticketNumber;
  final String assignedTo;
  final DateTime createdDate;
  final bool isExpired;
  final String description;
  final String status;
  final String clientId;
  final String equipmentId;
  final String? assignedTechId; // Added to track assigned technician ID
  final String? rapportUrl;
  final List<RapportItem> rapports;
  final String siteId;
  final String siteName;
  final String clientName;
  final List<Map<String, dynamic>> equipmentList;
  final List<Map<String, dynamic>> filesList;
  final String contractId; // Added contractId

  TicketItem({
    required this.id,
    required this.ticketNumber,
    required this.assignedTo,
    required this.createdDate,
    required this.isExpired,
    required this.description,
    required this.status,
    required this.clientId,
    required this.equipmentId,
    this.assignedTechId, // Added
    this.rapportUrl,
    required this.rapports,
    required this.siteId,
    required this.siteName,
    required this.clientName,
    required this.equipmentList,
    required this.filesList,
    required this.contractId, // Added
  });

  TicketItem copyWith({
    String? id,
    String? ticketNumber,
    String? assignedTo,
    DateTime? createdDate,
    bool? isExpired,
    String? description,
    String? status,
    String? clientId,
    String? equipmentId,
    String? assignedTechId,
    String? rapportUrl,
    List<RapportItem>? rapports,
    String? siteId,
    String? siteName,
    String? clientName,
    List<Map<String, dynamic>>? equipmentList,
    List<Map<String, dynamic>>? filesList,
    String? contractId,
  }) {
    return TicketItem(
      id: id ?? this.id,
      ticketNumber: ticketNumber ?? this.ticketNumber,
      assignedTo: assignedTo ?? this.assignedTo,
      createdDate: createdDate ?? this.createdDate,
      isExpired: isExpired ?? this.isExpired,
      description: description ?? this.description,
      status: status ?? this.status,
      clientId: clientId ?? this.clientId,
      equipmentId: equipmentId ?? this.equipmentId,
      assignedTechId: assignedTechId ?? this.assignedTechId,
      rapportUrl: rapportUrl ?? this.rapportUrl,
      rapports: rapports ?? this.rapports,
      siteId: siteId ?? this.siteId,
      siteName: siteName ?? this.siteName,
      clientName: clientName ?? this.clientName,
      equipmentList: equipmentList ?? this.equipmentList,
      filesList: filesList ?? this.filesList,
      contractId: contractId ?? this.contractId,
    );
  }

  factory TicketItem.fromJson(Map<String, dynamic> json) {
    String? techId;
    if (json['technicienId'] != null &&
        json['technicienId'].isNotEmpty &&
        json['technicienId'][0] != null) {
      techId = json['technicienId'][0]['_id']?.toString();
    }

    List<RapportItem> rapports = [];
    if (json['rapportId'] != null && json['rapportId'] is List) {
      rapports =
          (json['rapportId'] as List).map((rapportJson) {
            return RapportItem.fromJson(rapportJson);
          }).toList();
    }
    final siteId = json['siteId']?['_id']?.toString() ?? '';
    final siteName = json['siteId']?['name']?.toString() ?? 'Unknown Site';

    // Client information
    final clientName =
        json['clientId'] != null
            ? '${json['clientId']['firstName']} ${json['clientId']['lastName']}'
            : 'Unknown Client';

    // Equipment information
    final List<Map<String, dynamic>> equipmentList = [];
    if (json['equipmentHardId'] != null) {
      equipmentList.add({
        'name': json['equipmentHardId']['nomPice'] ?? 'Unknown',
        'sn': json['equipmentHardId']['SN'] ?? 'Unknown',
        'type': 'Hardware',
        'supportId': json['equipmentHardId']['_id'] ?? 'Unknown',
      });
    }
    if (json['equipmentSoftId'] != null) {
      equipmentList.add({
        'name': json['equipmentSoftId']['equipmentName'] ?? 'Unknown',
        'sn': json['equipmentSoftId']['version'] ?? 'Unknown',
        'type': 'Software',
        'supportId': json['equipmentSoftId']['_id'] ?? 'Unknown',
      });
    }

    // Files information
    final List<Map<String, dynamic>> filesList = [];
    if (json['listOfFiles'] != null && json['listOfFiles'] is List) {
      for (var file in json['listOfFiles']) {
        filesList.add({
          'name': file['title'] ?? 'Untitled',
          'url': file['path'] ?? '',
        });
      }
    }

    // Get contractId from JSON (adjust the key as per your backend)
     final contractId = json['contractId']?['_id']?.toString() ?? 
                     json['contractId']?.toString() ?? 
                     '';

    return TicketItem(
      id: json['_id'],
      ticketNumber: json['number'] ?? 'N/A',
      assignedTo:
          json['technicienId'] != null && json['technicienId'].isNotEmpty
              ? '${json['technicienId'][0]['firstName']} ${json['technicienId'][0]['lastName']}'
              : 'Not Assigned',
      assignedTechId: techId, // Added
      createdDate: DateTime.parse(json['creationDate']),
      isExpired: json['isExpired'] ?? false,
      description: json['description'] ?? '',
      status: json['status'] ?? 'Not Assigned',
      clientId: json['clientId']?['_id']?.toString() ?? '',
      equipmentId:
          json['equipmentHardId']?['_id']?.toString() ??
          json['equipmentSoftId']?['_id']?.toString() ??
          '',
      rapportUrl: json['rapportUrl'],
      rapports: rapports,
      siteId: siteId,
      siteName: siteName,
      clientName: clientName,
      equipmentList: equipmentList,
      filesList: filesList,
      contractId: contractId,
    );
  }
}

class StatItem {
  final String title;
  int count;
  final IconData icon;
  final Color color;

  StatItem(this.title, this.count, this.icon, this.color);
}

class TicketListScreen extends StatefulWidget {
  static const routeName = 'ticket-list';
  const TicketListScreen({super.key});

  @override
  State<TicketListScreen> createState() => _TicketListScreenState();
}

class _TicketListScreenState extends State<TicketListScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  final ScrollController _scrollController = ScrollController();
  bool _showScrollIndicator = true;
  bool _isSearching = false;
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  String? _errorMessage;
  String? _currentFilterStatus;

  List<StatItem> ticketStats = [
    StatItem('All Tickets', 0, Icons.grid_view, Colors.blue),
    StatItem('Not Assigned', 0, Icons.assignment_late, Colors.orange),
    StatItem('Assigned', 0, Icons.assignment_ind, Colors.green),
    StatItem('In Progress', 0, Icons.autorenew, Colors.purple),
    StatItem('Resolved', 0, Icons.verified, Colors.lightBlue),
    StatItem('Closed', 0, Icons.check_circle, Colors.teal),
    StatItem('Deleted', 0, Icons.delete, Colors.red),
  ];

  List<TicketItem> _tickets = [];

  void _updateTicketWithRapport(String ticketId, RapportItem newRapport) {
    setState(() {
      final ticketIndex = _tickets.indexWhere((t) => t.id == ticketId);

      if (ticketIndex != -1) {
        final updatedTicket = _tickets[ticketIndex].copyWith(
          rapports: [..._tickets[ticketIndex].rapports, newRapport],
        );

        _tickets[ticketIndex] = updatedTicket;
        _updateStatsCounters();
      }
    });
  }

  Map<String, bool> _teamLeaderStatus = {};
  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _scrollController.addListener(_handleScroll);
    _fetchTickets();
     _loadTeamLeaderStatus();
  }

  Future<void> _downloadRapport(String url) async {
    try {
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error opening rapport: ${e.toString()}')),
      );
    }
  }

  Future<void> _fetchTickets() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.userId;

      if (userId == null) {
        throw Exception('User not authenticated');
      }

      final response = await ApiService.getAllTicketByTech(userId);

      final tickets =
          response.map((ticketData) {
            return TicketItem.fromJson(ticketData);
          }).toList();

      setState(() {
        _tickets = tickets;
        _updateStatsCounters();
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading tickets: ${e.toString()}';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
      await _loadTeamLeaderStatus();
    }
  }

Future<void> _loadTeamLeaderStatus() async {
  final authProvider = Provider.of<AuthProvider>(context, listen: false);
  final userId = authProvider.userId;
  
  if (userId == null) return;

  final contractIds = _tickets
      .map((t) => t.contractId)
      .where((id) => id.isNotEmpty)
      .toSet();
  
  for (final contractId in contractIds) {
    try {
      final isLeader = await ApiService.isUserTeamLeader(contractId, userId);
      authProvider.updateTeamLeaderStatus(contractId, isLeader);
    } catch (e) {
      print('Error loading team leader status: $e');
    }
  }
}

  void _updateStatsCounters() {
    final stats = [
      StatItem('All Tickets', _tickets.length, Icons.grid_view, Colors.blue),
      StatItem(
        'Not Assigned',
        _tickets.where((t) => t.status == 'Not Assigned').length,
        Icons.assignment_late,
        Colors.orange,
      ),
      StatItem(
        'Assigned',
        _tickets.where((t) => t.status == 'Assigned').length,
        Icons.assignment_ind,
        Colors.green,
      ),
      StatItem(
        'In Progress',
        _tickets.where((t) => t.status == 'In Progress').length,
        Icons.autorenew,
        Colors.purple,
      ),
      StatItem(
        'Resolved',
        _tickets.where((t) => t.status == 'Resolved').length,
        Icons.verified,
        Colors.lightBlue,
      ),
      StatItem(
        'Closed',
        _tickets.where((t) => t.status == 'Closed').length,
        Icons.check_circle,
        Colors.teal,
      ),
      StatItem(
        'Deleted',
        _tickets.where((t) => t.status == 'Deleted').length,
        Icons.delete,
        Colors.red,
      ),
    ];

    setState(() => ticketStats = stats);
  }

  void _handleScroll() {
    if (_scrollController.position.pixels > 0 && _showScrollIndicator) {
      setState(() {
        _showScrollIndicator = false;
        _animationController.stop();
      });
    } else if (_scrollController.position.pixels == 0 &&
        !_showScrollIndicator) {
      setState(() {
        _showScrollIndicator = true;
        _animationController.repeat(reverse: true);
      });
    }
  }

  void _showTicketDetailsBottomSheet(BuildContext context, TicketItem ticket) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 1.0,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: SingleChildScrollView(
                controller: scrollController,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    _buildSectionTitle('Ticket Number'),
                    Text(
                      ticket.ticketNumber,
                      style: const TextStyle(fontSize: 16),
                    ),

                    const SizedBox(height: 24),
                    _buildSectionTitle('Description'),
                    Text(
                      ticket.description,
                      style: const TextStyle(fontSize: 16),
                    ),

                    const SizedBox(height: 24),
                    _buildSectionTitle('Site Name'),
                    Text(
                      ticket.siteName,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),

                    const SizedBox(height: 24),
                    _buildSectionTitle('Date of Creation'),
                    Text(
                      DateFormat(
                        'dd MMMM, yyyy, hh:mm:ss a',
                      ).format(ticket.createdDate),
                      style: const TextStyle(fontSize: 16),
                    ),

                    const SizedBox(height: 24),
                    _buildSectionTitle('Status'),
                    Chip(
                      label: Text(ticket.status),
                      backgroundColor: _getStatusColor(ticket.status),
                      labelStyle: TextStyle(
                        color: _getStatusTextColor(ticket.status),
                      ),
                    ),

                    const SizedBox(height: 24),
                    _buildSectionTitle('Client'),
                    Text(
                      ticket.clientName,
                      style: const TextStyle(fontSize: 16),
                    ),

                    const SizedBox(height: 24),
                    _buildSectionTitle('Equipments'),
                    _buildEquipmentTable(
                      ticket.equipmentList
                          .map(
                            (e) => e.map(
                              (key, value) =>
                                  MapEntry(key, value?.toString() ?? ''),
                            ),
                          )
                          .toList(),
                    ),

                    const SizedBox(height: 24),
                    _buildSectionTitle('Ticket Files'),
                    _buildFilesList(ticket.filesList),

                    const SizedBox(height: 32),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilesList(List<Map<String, dynamic>> files) {
    if (files.isEmpty) {
      return const Text(
        'No Attached Files',
        style: TextStyle(color: Colors.grey),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children:
          files.map((file) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.attach_file),
              title: Text(file['name']),
              trailing: IconButton(
                icon: const Icon(Icons.download),
                onPressed: () => _downloadFile(file['url']),
              ),
            );
          }).toList(),
    );
  }

  // Add this method for file download
  Future<void> _downloadFile(String url) async {
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not open file: $url')));
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Not Assigned':
        return Colors.orange.shade50;
      case 'Assigned':
        return Colors.green.shade50;
      case 'In Progress':
        return Colors.purple.shade50;
      case 'Resolved':
        return Colors.lightBlue.shade50;
      case 'Closed':
        return Colors.teal.shade50;
      default:
        return Colors.grey.shade200;
    }
  }

  Color _getStatusTextColor(String status) {
    switch (status) {
      case 'Not Assigned':
        return Colors.orange.shade800;
      case 'Assigned':
        return Colors.green.shade800;
      case 'In Progress':
        return Colors.purple.shade800;
      case 'Resolved':
        return Colors.lightBlue.shade800;
      case 'Closed':
        return Colors.teal.shade800;
      default:
        return Colors.grey.shade800;
    }
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }

  Widget _buildEquipmentTable(List<Map<String, String>> equipments) {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade300),
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(3),
        2: FlexColumnWidth(3),
        3: FlexColumnWidth(1.5),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(color: Colors.grey.shade100),
          children: const [
            Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                'NAME',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                'SN/VERSION',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                'TYPE SUPPORT',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                'SUPPORT ID',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        ...equipments.map(
          (eq) => TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(eq['name']!),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(eq['sn']!),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(eq['type']!),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(eq['supportId']!),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const Header(title: 'Tickets'),
      drawer: const AppNavigationDrawer(
        currentRoute: TicketListScreen.routeName,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_errorMessage != null)
              Center(
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              )
            else ...[
              _buildStatsSection(),
              _buildListHeader(),
              const SizedBox(height: 8),
              _buildTicketList(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatsSection() {
    return SizedBox(
      height: 120,
      child: Stack(
        children: [
          ListView.builder(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            itemCount: ticketStats.length,
            itemBuilder:
                (context, index) => SizedBox(
                  width: 110,
                  child: _buildStatCard(ticketStats[index]),
                ),
          ),
          if (_showScrollIndicator)
            Positioned(
              right: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.3, 0),
                    end: const Offset(0, 0),
                  ).animate(_animationController),
                  child: Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.blue.withOpacity(0.8),
                    size: 24,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatCard(StatItem stat) {
    final isActive =
        _currentFilterStatus == stat.title ||
        (_currentFilterStatus == null && stat.title == 'All Tickets');

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isActive ? stat.color.withOpacity(0.1) : Colors.white,
            border: isActive ? Border.all(color: stat.color, width: 2) : null,
            boxShadow: [
              BoxShadow(
                color: stat.color.withOpacity(isActive ? 0.15 : 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                setState(() {
                  if (stat.title == 'All Tickets') {
                    _currentFilterStatus = null;
                  } else {
                    _currentFilterStatus = stat.title;
                  }
                });
              },
              splashColor: stat.color.withOpacity(0.08),
              highlightColor: stat.color.withOpacity(0.03),
              child: Padding(
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color:
                                isActive
                                    ? stat.color.withOpacity(0.2)
                                    : stat.color.withOpacity(0.13),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            stat.icon,
                            color:
                                isActive
                                    ? stat.color
                                    : stat.color.withOpacity(0.8),
                            size: 18,
                          ),
                        ),
                        const Spacer(),
                        _buildStatusIndicator(stat.count),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat.title,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isActive ? stat.color : Colors.grey.shade800,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${stat.count}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color:
                                isActive
                                    ? stat.color
                                    : stat.color.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusIndicator(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: count > 0 ? Colors.blue.shade50 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        count.toString(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: count > 0 ? Colors.blue.shade800 : Colors.grey.shade600,
        ),
      ),
    );
  }

  Widget _buildListHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Tickets List',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(
            width: 8,
          ), // Add a small space between title and search bar
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: _isSearching ? 250 : 60, // Minimized width
            curve: Curves.easeInOut,
            margin: const EdgeInsets.only(
              right: 1,
            ), // Move search bar a bit to the left
            child: Row(
              children: [
                if (_isSearching)
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        hintText: 'Search...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 0),
                        isDense: true,
                      ),
                      onChanged: (value) {},
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                IconButton(
                  icon: Icon(_isSearching ? Icons.arrow_back : Icons.search),
                  onPressed: () {
                    setState(() {
                      _isSearching = !_isSearching;
                      if (!_isSearching) _searchController.clear();
                    });
                  },
                  iconSize: 30,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketList() {
    final filteredTickets =
        _currentFilterStatus == null
            ? _tickets
            : _tickets.where((ticket) {
              if (_currentFilterStatus == 'All Tickets') return true;
              return ticket.status == _currentFilterStatus;
            }).toList();

    return Expanded(
      child: RefreshIndicator(
        onRefresh: _fetchTickets,
        child: ListView.builder(
          itemCount: filteredTickets.length,
          itemBuilder:
              (context, index) => _buildTicketItem(filteredTickets[index]),
        ),
      ),
    );
  }

Future<void> _assignTicket(TicketItem ticket) async {
  try {
    // Récupérer les techniciens du contrat
    final technicians = await _fetchContractTechnicians(ticket.contractId);
    
    if (technicians.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun technicien disponible pour ce contrat')),
      );
      return;
    }

    // Afficher la boîte de dialogue de sélection
    final selectedTechnicians = await showDialog<Map<String, bool>>(
      context: context,
      builder: (context) => TechnicianSelectionDialog(technicians: technicians),
    );

    if (selectedTechnicians == null) return;

    // Récupérer les IDs sélectionnés
    final selectedIds = selectedTechnicians.entries
        .where((entry) => entry.value)
        .map((entry) => entry.key)
        .toList();

    if (selectedIds.isEmpty) return;

    // Effectuer l'assignation via l'API
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = await authProvider.getToken();
    await ApiService.assignTicket(ticket.id, selectedIds, token);
    
    // Mettre à jour l'état local
    setState(() {
      final index = _tickets.indexWhere((t) => t.id == ticket.id);
      if (index != -1) {
        // Mettre à jour avec les noms des techniciens
        final technicianNames = technicians
            .where((t) => selectedIds.contains(t['_id']))
            .map((t) => '${t['firstName']} ${t['lastName']}')
            .join(', ');
            
        _tickets[index] = ticket.copyWith(
          status: 'Assigned',
          assignedTo: technicianNames,
        );
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ticket assigné avec succès!')),
    );
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Échec de l\'assignation: ${e.toString()}')),
    );
  }
}


Future<List<Map<String, dynamic>>> _fetchContractTechnicians(String contractId) async {
  try {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = await authProvider.getToken();
    return await ApiService.getContractTechnicians(contractId, token);
  } catch (e) {
    print("[ERROR] Error fetching technicians: $e");
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error loading technicians: ${e.toString()}')),
    );
    return [];
  }
}

Future<void> _assignTicketToTechnicians(TicketItem ticket) async {
  try {
    // Récupérer les techniciens du contrat
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = await authProvider.getToken();
    final technicians = await ApiService.getContractTechnicians(ticket.contractId, token);
    
    if (technicians.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun technicien disponible dans ce contrat')),
      );
      return;
    }

    List<String> selectedTechnicianIds = [];

    bool? result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Assigner à'),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: technicians.length,
                  itemBuilder: (context, index) {
                    final tech = technicians[index];
                    final fullName = '${tech['firstName']} ${tech['lastName']}';
                    
                    return CheckboxListTile(
                      title: Text(fullName),
                      value: selectedTechnicianIds.contains(tech['_id']),
                      onChanged: (bool? value) {
                        setState(() {
                          if (value == true) {
                            selectedTechnicianIds.add(tech['_id']);
                          } else {
                            selectedTechnicianIds.remove(tech['_id']);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Annuler'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Assigner'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == true && selectedTechnicianIds.isNotEmpty) {
      await ApiService.assignTicket(ticket.id, selectedTechnicianIds, token);
      
      setState(() {
        final index = _tickets.indexWhere((t) => t.id == ticket.id);
        if (index != -1) {
          // Mettre à jour avec les noms des techniciens
          final technicianNames = technicians
              .where((t) => selectedTechnicianIds.contains(t['_id']))
              .map((t) => '${t['firstName']} ${t['lastName']}')
              .join(', ');
              
          _tickets[index] = ticket.copyWith(
            status: 'Assigned',
            assignedTo: technicianNames,
          );
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket assigné avec succès')),
      );
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Erreur: ${e.toString()}')),
    );
  }
}
  void _openChat(TicketItem ticket) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SolutionChatTechScreen(ticketId: ticket.id),
      ),
    );
  }

  void _openRapport(TicketItem ticket) {
    showDialog(
      context: context,
      builder:
          (context) => RapportForm(
            ticket: ticket,
            onRapportCreated: (newRapport) {
              _updateTicketWithRapport(ticket.id, newRapport);
            },
          ),
    );
  }

  Future<void> _startWorkingOnTicket(TicketItem ticket) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.userId!;

      // Call the manageTicket API
      await ApiService.manageTicket(ticket.id, userId);

      // Update local state
      setState(() {
        final index = _tickets.indexWhere((t) => t.id == ticket.id);
        if (index != -1) {
          _tickets[index] = ticket.copyWith(status: 'In Progress');
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You are now working on this ticket!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update ticket: ${e.toString()}')),
      );
    }
  }

  bool _isPreventiveTicket(TicketItem ticket) {
    return ticket.description.toLowerCase().contains("preventive");
  }


  Widget _buildTicketItem(TicketItem ticket) {
    return Consumer<AuthProvider>( // <-- Ajoutez ce Consumer
    builder: (context, authProvider, _) {
    final currentUserId = authProvider.userId;
    final isCurrentUserAssigned = ticket.assignedTechId == currentUserId;

    final isDeleted = ticket.status == 'Deleted';
    final isResolved = ticket.status == 'Resolved';
    final isClosed = ticket.status == 'Closed';
    final resolvedColor = Colors.lightBlue;
    final closedColor = Colors.teal;
final isTeamLeader = authProvider.isTeamLeaderForContract(ticket.contractId);
print('Ticket: ${ticket.ticketNumber} | Contract: ${ticket.contractId} | IsTeamLeader: $isTeamLeader');
    final backgroundColor =
        isDeleted
            ? Colors.grey.shade100
            : isResolved
            ? resolvedColor.withOpacity(0.05)
            : isClosed
            ? closedColor.withOpacity(0.05)
            : Colors.white;

    final textColor =
        isDeleted
            ? Colors.grey
            : isResolved
            ? resolvedColor.shade800
            : isClosed
            ? closedColor.shade800
            : Colors.black87;

    final iconColor =
        isDeleted
            ? Colors.grey.shade400
            : isResolved
            ? resolvedColor
            : isClosed
            ? closedColor
            : Colors.grey.shade600;

    // Modern status indicators with icons
    final statusIcons = {
      'Resolved': Icons.verified_rounded,
      'Closed': Icons.lock_clock_rounded,
    };

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _showTicketDetailsBottomSheet(context, ticket),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.07),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
              if (isResolved || isClosed)
                BoxShadow(
                  color: (isResolved ? resolvedColor : closedColor).withOpacity(
                    0.10,
                  ),
                  blurRadius: 12,
                  spreadRadius: 2,
                  offset: const Offset(0, 4),
                ),
            ],
            border: Border(
              left: BorderSide(
                color:
                    (isResolved || isClosed)
                        ? (isResolved ? resolvedColor : closedColor)
                        : Colors.transparent,
                width: 4,
              ),
            ),
          ),
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row with modern status badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (isResolved || isClosed)
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: (isResolved ? resolvedColor : closedColor)
                                  .withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              statusIcons[ticket.status]!,
                              color: isResolved ? resolvedColor : closedColor,
                              size: 20,
                            ),
                          ),
                        if (isResolved || isClosed) const SizedBox(width: 12),
                        Flexible(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Ticket #${ticket.ticketNumber}',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                  ),
                                ),
                                if (ticket.isExpired)
                                  TextSpan(
                                    text: ' • Expired',
                                    style: TextStyle(
                                      color: Colors.red.shade600,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _getStatusColor(ticket.status).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isResolved || isClosed)
                          Icon(
                            isResolved ? Icons.check_circle : Icons.lock,
                            size: 16,
                            color: _getStatusTextColor(ticket.status),
                          ),
                        if (isResolved || isClosed) const SizedBox(width: 6),
                        Text(
                          ticket.status,
                          style: TextStyle(
                            color: _getStatusTextColor(ticket.status),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(color: Colors.grey.shade300, height: 1),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(Icons.person_outline, size: 18, color: iconColor),
                  const SizedBox(width: 8),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'Assigned to: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                        ),
                        TextSpan(
                          text: ticket.assignedTo,
                          style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: iconColor,
                  ),
                  const SizedBox(width: 8),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'Created: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                        ),
                        TextSpan(
                          text: DateFormat(
                            'dd MMM yyyy',
                          ).format(ticket.createdDate),
                          style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.description_outlined, size: 18, color: iconColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Description',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ticket.description,
                          style: TextStyle(color: textColor, height: 1.4),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (ticket.description.length > 80)
                          TextButton(
                            onPressed:
                                () => _showTicketDetailsBottomSheet(
                                  context,
                                  ticket,
                                ),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Read more',
                              style: TextStyle(
                                color: Colors.blue.shade600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
     if (ticket.status == 'Not Assigned' && isTeamLeader)
  Tooltip(
    message: 'Assign',
    child: OutlinedButton.icon(
      icon: Icon(Icons.assignment_ind, size: 20, color: Colors.blue),
      label: Text('Assign', style: TextStyle(color: Colors.blue)),
      onPressed: () => _assignTicket(ticket),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: Colors.blue.withOpacity(0.3)),
      ),
    ),
  ),
                  if (isCurrentUserAssigned && ticket.status == 'Assigned')
                    Tooltip(
                      message: 'Start Working',
                      child: OutlinedButton.icon(
                        icon: Icon(
                          Icons.work_outline,
                          size: 20,
                          color: const Color.fromARGB(255, 153, 0, 255),
                        ),
                        label: Text(
                          'Take Action',
                          style: TextStyle(
                            color: const Color.fromARGB(255, 153, 0, 255),
                          ),
                        ),
                        onPressed: () => _confirmStartWorking(ticket),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: BorderSide(
                            color: const Color.fromARGB(
                              255,
                              153,
                              0,
                              255,
                            ).withOpacity(0.3),
                          ),
                        ),
                      ),
                    ),
                  if (isCurrentUserAssigned &&
                      (ticket.status == 'In Progress' ||
                          isResolved ||
                          isClosed))
                    Tooltip(
                      message: 'Chat',
                      child: OutlinedButton.icon(
                        icon: Icon(
                          Icons.chat_bubble_outline,
                          size: 20,
                          color: isClosed ? Colors.grey : Colors.green,
                        ),
                        label: Text(
                          'Chat',
                          style: TextStyle(
                            color: isClosed ? Colors.grey : Colors.green,
                          ),
                        ),
                        onPressed: () {
                          if (isClosed) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (context) => SolutionChatTechScreen(
                                      ticketId: ticket.id,
                                    ),
                              ),
                            );
                          } else {
                            _openChat(ticket);
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: BorderSide(
                            color: (isClosed ? Colors.grey : Colors.green)
                                .withOpacity(0.3),
                          ),
                        ),
                      ),
                    ),
                  // Replace the existing Rapport button in _buildTicketItem with this code:
                  if (isCurrentUserAssigned &&
                      (ticket.status == 'In Progress' ||
                          isResolved ||
                          isClosed))
                    Tooltip(
                      message: 'Rapport',
                      child: OutlinedButton.icon(
                        icon: Icon(
                          Icons.description,
                          size: 20,
                          color: isClosed ? Colors.grey : Colors.deepOrange,
                        ),
                        label: Text(
                          'Rapport',
                          style: TextStyle(
                            color: isClosed ? Colors.grey : Colors.deepOrange,
                          ),
                        ),
                        onPressed: () async {
                          // Get button position
                          final RenderBox button =
                              context.findRenderObject() as RenderBox;
                          final RenderBox overlay =
                              Overlay.of(context).context.findRenderObject()
                                  as RenderBox;
                          final Offset position = button.localToGlobal(
                            Offset.zero,
                            ancestor: overlay,
                          );

                          // Show menu below the button
                          final selected = await showMenu<String>(
                            context: context,
                            position: RelativeRect.fromLTRB(
                              MediaQuery.of(context).size.width / 2 - 100,
                              MediaQuery.of(context).size.height / 2 - 50,
                              MediaQuery.of(context).size.width / 2 + 100,
                              MediaQuery.of(context).size.height / 2 + 50,
                            ),
                            items: [
                              PopupMenuItem<String>(
                                value: 'create',
                                child: Row(
                                  children: [
                                    Icon(Icons.add, color: Colors.deepOrange),
                                    const SizedBox(width: 8),
                                    const Text('Create New Rapport'),
                                  ],
                                ),
                              ),
                              PopupMenuItem<String>(
                                value: 'view',
                                child: Row(
                                  children: [
                                    Icon(Icons.list, color: Colors.deepOrange),
                                    const SizedBox(width: 8),
                                    const Text('View Rapports List'),
                                  ],
                                ),
                              ),
                            ],
                            elevation: 8,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          );

                          if (selected == 'create') {
                            _openRapport(ticket);
                          } else if (selected == 'view') {
                            _showRapportsList(ticket);
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: BorderSide(
                            color: (isClosed ? Colors.grey : Colors.deepOrange)
                                .withOpacity(0.3),
                          ),
                        ),
                      ),
                    ),
                  Tooltip(
                    message: 'Details',
                    child: OutlinedButton.icon(
                      icon: Icon(
                        Icons.info_outline,
                        size: 20,
                        color: Colors.grey.shade700,
                      ),
                      label: Text(
                        'Details',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                      onPressed:
                          () => _showTicketDetailsBottomSheet(context, ticket),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(color: Colors.grey.withOpacity(0.3)),
                      ),
                    ),
                  ),
                  if (isCurrentUserAssigned && ticket.rapportUrl != null)
                    Tooltip(
                      message: 'View Rapport',
                      child: OutlinedButton.icon(
                        icon: Icon(
                          Icons.description,
                          size: 20,
                          color: Colors.blue,
                        ),
                        label: Text(
                          'Rapport',
                          style: TextStyle(color: Colors.blue),
                        ),
                        onPressed: () => _downloadRapport(ticket.rapportUrl!),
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
    );
  }


  void _showRapportsList(TicketItem ticket) {
    if (ticket.rapports.isEmpty) {
      showDialog(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('No Rapports'),
              content: const Text('No rapports found for this ticket.'),
              actions: [
                TextButton(
                  onPressed: Navigator.of(context).pop,
                  child: const Text('OK'),
                ),
              ],
            ),
      );
      return;
    }

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Rapports List'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: ticket.rapports.length,
                itemBuilder: (context, index) {
                  final rapport = ticket.rapports[index];
                  return Card(
                    child: ListTile(
                      title: Text(rapport.title),
                      subtitle: Text(rapport.date),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.download),
                            onPressed: () => _downloadRapport(rapport.url),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () async {
                              Navigator.pop(context); // Close dialog
                              await _deleteRapport(ticket.id, rapport.id);
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: Navigator.of(context).pop,
                child: const Text('Close'),
              ),
            ],
          ),
    );
  }

  Future<void> _deleteRapport(String ticketId, String rapportId) async {
    bool confirm =
        await showDialog(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Confirm Deletion'),
                content: const Text(
                  'Are you sure you want to delete this rapport?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
        ) ??
        false;

    if (confirm) {
      try {
        await ApiService.deleteRapport(rapportId, ticketId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rapport deleted successfully')),
        );

        // Update local state
        setState(() {
          final ticketIndex = _tickets.indexWhere((t) => t.id == ticketId);
          if (ticketIndex != -1) {
            _tickets[ticketIndex].rapports.removeWhere(
              (r) => r.id == rapportId,
            );
          }
        });
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting rapport: ${e.toString()}')),
        );
      }
    }
  }

  //** confirmatioon popup mtaa in progress */
  Future<void> _confirmStartWorking(TicketItem ticket) async {
    bool confirm =
        await showDialog(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Start Working on Ticket?'),
                content: const Text(
                  'Are you sure you want to start working on this ticket?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Confirm'),
                  ),
                ],
              ),
        ) ??
        false;

    if (confirm) {
      await _startWorkingOnTicket(ticket);
    }
  }
}
// Add to the bottom of ticket_list_tech.dart (after the TicketListScreen class)

class RapportForm extends StatefulWidget {
  final TicketItem ticket;
  final Function(RapportItem) onRapportCreated;

  const RapportForm({
    super.key,
    required this.ticket,
    required this.onRapportCreated,
  });

  @override
  _RapportFormState createState() => _RapportFormState();
}

class _RapportFormState extends State<RapportForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  String? _projectFramework;
  final TextEditingController _tasksController = TextEditingController();
  final TextEditingController _followUpController = TextEditingController();
  DateTime? _startDate;
  TimeOfDay? _startTime;
  DateTime? _endDate;
  TimeOfDay? _endTime;
  String? _interventionType;
  String? _motif;

  Future<void> _pickTime(BuildContext context, bool isStart) async {
    final initialTime = TimeOfDay.now();
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );

    if (pickedTime != null) {
      setState(() {
        if (isStart) {
          _startTime = pickedTime;
        } else {
          _endTime = pickedTime;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Rapport'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // Motif (Project Framework)
              _buildDropdownField(
                label: 'Motif (Project Framework)',
                value: _motif,
                items: const [
                  'Maintenance',
                  'Installation',
                  'Repair',
                  'Inspection',
                ],
                onChanged: (value) => setState(() => _motif = value),
              ),

              const SizedBox(height: 16),

              // Type d'intervention
              _buildDropdownField(
                label: "Type d'intervention",
                value: _interventionType,
                items: const [
                  'Integration',
                  'Assistance',
                ],
                onChanged: (value) => setState(() => _interventionType = value),
              ),

              const SizedBox(height: 16),

              // Start Date & Time
              Row(
                children: [
                  Expanded(
                    child: _buildDateField(
                      label: 'Start Date',
                      date: _startDate,
                      onDateSelected:
                          (date) => setState(() => _startDate = date),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildTimeField(
                      label: 'Start Time',
                      time: _startTime,
                      onTap: () => _pickTime(context, true),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // End Date & Time
              Row(
                children: [
                  Expanded(
                    child: _buildDateField(
                      label: 'End Date',
                      date: _endDate,
                      onDateSelected: (date) => setState(() => _endDate = date),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildTimeField(
                      label: 'End Time',
                      time: _endTime,
                      onTap: () => _pickTime(context, false),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Tasks
              _buildTextField(
                label: 'List of Tasks',
                controller: _tasksController,
                maxLines: 3,
                hint: 'Enter each task on a new line',
              ),

              const SizedBox(height: 16),

              // Follow-Up
              _buildTextField(
                label: 'Follow-Up',
                controller: _followUpController,
                maxLines: 4,
                hint: 'Add notes, observations, and next steps',
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: Navigator.of(context).pop,
          child: const Text(
        'Cancel',
        style: TextStyle(color: Colors.black),
          ),
        ),
        ElevatedButton(
          onPressed: _submitForm,
          style: ElevatedButton.styleFrom(
        foregroundColor: Colors.black, // Text color
        backgroundColor: Colors.white, // Button background
        side: const BorderSide(color: Colors.black),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }

  Widget _buildTimeField({
    required String label,
    required TimeOfDay? time,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade400),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  time != null
                      ? '${time.hour}:${time.minute.toString().padLeft(2, '0')}'
                      : 'HH:MM',
                  style: TextStyle(
                    color: time != null ? Colors.black : Colors.grey.shade500,
                  ),
                ),
                const Icon(Icons.access_time, size: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: value,
          items:
              items.map((item) {
                return DropdownMenuItem(value: item, child: Text(item));
              }).toList(),
          onChanged: onChanged,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade400),
            ),
          ),
          icon: const Icon(Icons.arrow_drop_down),
        ),
      ],
    );
  }

  Widget _buildDateField({
    required String label,
    required DateTime? date,
    required ValueChanged<DateTime> onDateSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            final selectedDate = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2030),
            );
            if (selectedDate != null) {
              onDateSelected(selectedDate);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade400),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  date != null
                      ? DateFormat('dd/MM/yyyy').format(date)
                      : 'jj/mm/aaaa',
                  style: TextStyle(
                    color: date != null ? Colors.black : Colors.grey.shade500,
                  ),
                ),
                const Icon(Icons.calendar_today, size: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required int maxLines,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade400),
            ),
            contentPadding: const EdgeInsets.all(12),
          ),
        ),
      ],
    );
  }

  void _submitForm() async {
    // Validate all required form fields
    if (_formKey.currentState!.validate() &&
        _motif != null &&
        _interventionType != null &&
        _startDate != null &&
        _startTime != null &&
        _endDate != null &&
        _endTime != null) {
      try {
        // Show loading indicator
        showDialog(
          context: context,
          barrierDismissible: false,
          builder:
              (context) => const Center(child: CircularProgressIndicator()),
        );

        // Get current user ID
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final userId = authProvider.userId!;

        // Call API to create rapport
        final response = await ApiService.createRapport(
          ticketId: widget.ticket.id,
          motif: _motif!,
          tasks: _tasksController.text,
          startDate: DateFormat('yyyy-MM-dd').format(_startDate!),
          startTime:
              '${_startTime!.hour}:${_startTime!.minute.toString().padLeft(2, '0')}',
          endDate: DateFormat('yyyy-MM-dd').format(_endDate!),
          endTime:
              '${_endTime!.hour}:${_endTime!.minute.toString().padLeft(2, '0')}',
          followUp: _followUpController.text,
          interventionType: _interventionType!,
          userId: userId,
        );

        // Dismiss loading dialog
        if (context.mounted) Navigator.pop(context);

        // Check if we got a valid response
        if (response['rapport'] != null) {
          // Parse the new rapport from API response
          final newRapport = RapportItem.fromJson(response['rapport']);

          // Notify parent widget about the new rapport
          widget.onRapportCreated(newRapport);

          // Close the rapport form
          if (context.mounted) Navigator.pop(context);

          // Show success dialog
          if (context.mounted) {
            showDialog(
              context: context,
              builder:
                  (context) => RapportCreatedDialog(
                    rapportUrl: newRapport.url,
                    onDownload: () => _downloadRapport(newRapport.url),
                  ),
            );
          }
        } else {
          // Handle missing rapport data in response
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Rapport created but data missing in response'),
              ),
            );
          }
        }
      } catch (e) {
        // Dismiss any open dialogs
        if (context.mounted) Navigator.pop(context);

        // Show error message
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error creating rapport: ${e.toString()}')),
          );
        }
      }
    } else {
      // Show validation error if any required fields are missing
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields')),
      );
    }
  }

  // Helper method to update ticket with new rapport

  @override
  void dispose() {
    _tasksController.dispose();
    _followUpController.dispose();
    super.dispose();
  }

  Future<void> _downloadRapport(String url) async {
    try {
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error opening rapport: ${e.toString()}')),
      );
    }
  }
}

class RapportCreatedDialog extends StatelessWidget {
  final String rapportUrl;
  final VoidCallback onDownload;

  const RapportCreatedDialog({
    super.key,
    required this.rapportUrl,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rapport Created'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Rapport created successfully!'),
          const SizedBox(height: 20),
          if (rapportUrl.isNotEmpty)
            Text(
              'Download link:',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (rapportUrl.isNotEmpty)
            SelectableText(
              rapportUrl,
              style: const TextStyle(
                color: Colors.blue,
                decoration: TextDecoration.underline,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: Navigator.of(context).pop,
          child: const Text('OK'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            onDownload();
          },
          child: const Text('Download'),
        ),
      ],
    );
  }
}
