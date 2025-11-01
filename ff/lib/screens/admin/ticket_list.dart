import 'dart:convert';
import 'package:ff/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../widgets/Headeradmin.dart';
import 'solution_chat.dart';

class TicketItem {
  final String id;
  final String ticketNumber;
  final String title;
  final String assignedTo;
  final DateTime createdDate;
  final bool isExpired;
  final String description;
  final String status;
  final String clientId;
  final String equipmentId;
  final String? assignedTechId; // Added to track assigned technician ID
  final String? rapportUrl;
  final String siteId;
  final String siteName;
  final String clientName;
  final List<Map<String, dynamic>> equipmentList;
  final List<Map<String, dynamic>> filesList;

  TicketItem({
    required this.id,
    required this.ticketNumber,
    required this.title,
    required this.assignedTo,
    required this.createdDate,
    required this.isExpired,
    required this.description,
    required this.status,
    required this.clientId,
    required this.equipmentId,
    this.assignedTechId, // Added
    this.rapportUrl,
    required this.siteId,
    required this.siteName,
    required this.clientName,
    required this.equipmentList,
    required this.filesList,
  });

  factory TicketItem.fromJson(Map<String, dynamic> json) {
    String? techId;
    if (json['technicienId'] != null &&
        json['technicienId'].isNotEmpty &&
        json['technicienId'][0] != null) {
      techId = json['technicienId'][0]['_id']?.toString();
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

    return TicketItem(
      id: json['_id'],
      ticketNumber: json['number'] ?? 'N/A',
      title: json['title'] ?? '',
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
      siteId: siteId,
      siteName: siteName,
      clientName: clientName,
      equipmentList: equipmentList,
      filesList: filesList,
    );
  }

  TicketItem copyWith({
    String? status,
    String? assignedTo,
    String? assignedTechId, // Added
    String? rapportUrl, // Added
  }) {
    return TicketItem(
      id: id,
      ticketNumber: ticketNumber,
      title: title,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedTechId: assignedTechId ?? this.assignedTechId, // Added
      createdDate: createdDate,
      isExpired: isExpired,
      description: description,
      status: status ?? this.status,
      clientId: clientId,
      equipmentId: equipmentId,
      rapportUrl: rapportUrl ?? this.rapportUrl, // Added
      siteId: siteId,
      siteName: siteName,
      clientName: clientName,
      equipmentList: equipmentList,
      filesList: filesList,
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
  final String contractId;
  const TicketListScreen({super.key, required this.contractId});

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
  final TextEditingController _deleteReasonController = TextEditingController();

  String? _currentFilterStatus;

  List<StatItem> ticketStats = [
    StatItem('All Tickets', 0, Icons.grid_view, Colors.blue),
    StatItem('Not Assigned', 0, Icons.assignment_late, Colors.orange),
    StatItem('Assigned', 0, Icons.assignment_ind, Colors.green),
    StatItem('In Progress', 0, Icons.autorenew, Colors.purple),
    StatItem('Resolved', 0, Icons.verified, Colors.lightBlue), // New status
    StatItem('Closed', 0, Icons.check_circle, Colors.teal),
    StatItem('Deleted', 0, Icons.delete, Colors.red),
  ];

  List<TicketItem> _tickets = [];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _scrollController.addListener(_handleScroll);
    _fetchTickets();
  }

  Future<void> _fetchTickets() async {
    setState(() => _isLoading = true);

    try {
      final response = await ApiService.getAllTicketByContract(
        widget.contractId,
      );
      final List<dynamic> ticketData = response;

      final tickets =
          ticketData.map((ticket) {
            final date = DateTime.parse(ticket['creationDate']);

            return TicketItem(
              id: ticket['_id'],
              ticketNumber: ticket['number'],
              title: ticket['title'] ?? '', // <-- Added this line
              assignedTo:
                  (ticket['technicienId'] != null &&
                          ticket['technicienId'].isNotEmpty)
                      ? '${ticket['technicienId'][0]['firstName']} ${ticket['technicienId'][0]['lastName']}'
                      : 'Not Assigned',
              createdDate: date,
              isExpired: ticket['isExpired'] ?? false,
              description: ticket['description'],
              status: ticket['status'] ?? 'Not Assigned',
              clientId: ticket['clientId']?['_id'] ?? '',
              equipmentId:
                  ticket['equipmentHardId']?['_id'] ??
                  ticket['equipmentSoftId']?['_id'] ??
                  '',
              siteId: ticket['siteId']?['_id']?.toString() ?? '',
              siteName: ticket['siteId']?['name']?.toString() ?? 'Unknown Site',
              clientName:
                  ticket['clientId'] != null
                      ? '${ticket['clientId']['firstName']} ${ticket['clientId']['lastName']}'
                      : 'Unknown Client',
              equipmentList: [
                if (ticket['equipmentHardId'] != null)
                  {
                    'name': ticket['equipmentHardId']['nomPice'] ?? 'Unknown',
                    'sn': ticket['equipmentHardId']['SN'] ?? 'Unknown',
                    'type': 'Hardware',
                    'supportId': ticket['equipmentHardId']['_id'] ?? 'Unknown',
                  },
                if (ticket['equipmentSoftId'] != null)
                  {
                    'name':
                        ticket['equipmentSoftId']['equipmentName'] ?? 'Unknown',
                    'sn': ticket['equipmentSoftId']['version'] ?? 'Unknown',
                    'type': 'Software',
                    'supportId': ticket['equipmentSoftId']['_id'] ?? 'Unknown',
                  },
              ],
              filesList:
                  ticket['listOfFiles'] != null && ticket['listOfFiles'] is List
                      ? (ticket['listOfFiles'] as List)
                          .map<Map<String, dynamic>>(
                            (file) => {
                              'name': file['title'] ?? 'Untitled',
                              'url': file['path'] ?? '',
                            },
                          )
                          .toList()
                      : [],
            );
          }).toList();

      setState(() {
        _tickets = tickets;
        _updateStatsCounters();
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading tickets: ${e.toString()}')),
      );
    } finally {
      setState(() => _isLoading = false);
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
        'Resolved', // New status counter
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

  void _showAddTicketDialog() {
    showDialog(
      context: context,
      builder: (context) => TicketForm(contractId: widget.contractId),
    ).then((_) {
      _fetchTickets();
    });
  }

  void _showEditTicketDialog(TicketItem ticket) {
    showDialog(
      context: context,
      builder:
          (context) =>
              TicketForm(contractId: widget.contractId, ticket: ticket),
    ).then((_) {
      _fetchTickets();
    });
  }

  void _showDeleteConfirmationDialog(TicketItem ticket) {
    _deleteReasonController.clear();
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete Ticket'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Are you sure you want to delete this ticket?'),
                const SizedBox(height: 16),
                TextField(
                  controller: _deleteReasonController,
                  decoration: const InputDecoration(
                    labelText: 'Reason for deletion',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (_deleteReasonController.text.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please enter a reason')),
                    );
                    return;
                  }

                  try {
                    await ApiService.deleteTicket(
                      ticket.id,
                      _deleteReasonController.text,
                    );
                    Navigator.pop(context);
                    _fetchTickets();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Ticket deleted successfully'),
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error deleting ticket: ${e.toString()}'),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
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
                    _buildSectionTitle('Title'),
                    Text(ticket.title, style: const TextStyle(fontSize: 16)),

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

  // Add this method to handle file downloads
  Future<void> _downloadFile(String url) async {
    // You can use url_launcher or another package to handle downloads
    // For example, using url_launcher:
    // import 'package:url_launcher/url_launcher.dart';
    if (url.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('File URL is empty')));
      return;
    }
    try {
      // Uncomment the following lines if you have url_launcher in your dependencies
      // if (await canLaunch(url)) {
      //   await launch(url);
      // } else {
      //   throw 'Could not launch $url';
      // }
      // For now, just show a snackbar
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Download started for: $url')));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error downloading file: $e')));
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _deleteReasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const Headeradmin(title: 'Tickets'),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStatsSection(),
            _buildListHeader(),
            const SizedBox(height: 8),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _buildTicketList(),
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
                color: stat.color.withOpacity(0.08),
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
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: _isSearching ? 300 : 70,
            curve: Curves.easeInOut,
            height: 40,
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
                  splashRadius: 20,
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              minimumSize: const Size(40, 40),
              maximumSize: const Size(40, 40),
            ),
            onPressed: _showAddTicketDialog,
            child: const Icon(Icons.add, size: 20),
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
      child: ListView.builder(
        itemCount: filteredTickets.length,
        itemBuilder:
            (context, index) => _buildTicketItem(filteredTickets[index]),
      ),
    );
  }

  Widget _buildTicketItem(TicketItem ticket) {
    final isDeleted = ticket.status == 'Deleted';
    final isResolved = ticket.status == 'Resolved';
    final isClosed = ticket.status == 'Closed';
    final resolvedColor = Colors.lightBlue;
    final closedColor = Colors.teal;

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

    // Status icons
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
                        // Status icon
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

                  // Modern status badge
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

              // Compact information layout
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

              // Description with expandable functionality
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
                          '${ticket.title} : ', // Combined title + description
                          style: TextStyle(
                            color: textColor,
                            height: 1.4,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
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

              // Action buttons with modern styling
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  Tooltip(
                    message: 'Edit',
                    child: OutlinedButton.icon(
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: isDeleted ? Colors.grey : Colors.yellow.shade700,
                      ),
                      label: Text(
                        'Edit',
                        style: TextStyle(
                          color:
                              isDeleted ? Colors.grey : Colors.yellow.shade700,
                        ),
                      ),
                      onPressed:
                          isDeleted
                              ? null
                              : () => _showEditTicketDialog(ticket),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(
                          color: (isDeleted
                                  ? Colors.grey
                                  : Colors.yellow.shade700)
                              .withOpacity(0.3),
                        ),
                      ),
                    ),
                  ),

                  Tooltip(
                    message: 'Delete',
                    child: OutlinedButton.icon(
                      icon: Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: isDeleted ? Colors.red : Colors.red.shade700,
                      ),
                      label: Text(
                        'Delete',
                        style: TextStyle(
                          color: isDeleted ? Colors.red : Colors.red.shade700,
                        ),
                      ),
                      onPressed:
                          isDeleted
                              ? null
                              : () => _showDeleteConfirmationDialog(ticket),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(
                          color: (isDeleted ? Colors.red : Colors.red.shade700)
                              .withOpacity(0.3),
                        ),
                      ),
                    ),
                  ),

                  Tooltip(
                    message: 'Chat',
                    child: OutlinedButton.icon(
                      icon: Icon(
                        Icons.chat_bubble_outline,
                        size: 20,
                        color:
                            (ticket.status == 'In Progress' ||
                                    ticket.status == 'Resolved' ||
                                    ticket.status == 'Closed')
                                ? Colors.green
                                : Colors.white,
                      ),
                      label: Text(
                        'Chat',
                        style: TextStyle(
                          color:
                              (ticket.status == 'In Progress' ||
                                      ticket.status == 'Resolved' ||
                                      ticket.status == 'Closed')
                                  ? Colors.green
                                  : Colors.white,
                        ),
                      ),
                      onPressed:
                          (ticket.status == 'In Progress' ||
                                  ticket.status == 'Resolved' ||
                                  ticket.status == 'Closed')
                              ? () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) => SolutionChatScreen(
                                          ticketId: ticket.id,
                                        ),
                                  ),
                                );
                              }
                              : null,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(
                          color: (ticket.status == 'In Progress' ||
                                      ticket.status == 'Resolved' ||
                                      ticket.status == 'Closed'
                                  ? Colors.green
                                  : Colors.white)
                              .withOpacity(0.3),
                        ),
                      ),
                    ),
                  ),

                  // Details button
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Add these helper methods to your class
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
}

class TicketForm extends StatefulWidget {
  final String contractId;
  final TicketItem? ticket;
  const TicketForm({super.key, required this.contractId, this.ticket});

  @override
  State<TicketForm> createState() => _TicketFormState();
}

class _TicketFormState extends State<TicketForm> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedClientId;
  String? _selectedEquipmentId;
  List<PlatformFile> _selectedFiles = [];
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  bool _isLoading = false;
  bool _isEditMode = false;

  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _equipments = [];

  @override
  void initState() {
    super.initState();
    _isEditMode = widget.ticket != null;

    if (_isEditMode) {
      _titleController.text = widget.ticket!.description;
      _descController.text = widget.ticket!.description;
      _selectedClientId = widget.ticket!.clientId;
      _selectedEquipmentId = widget.ticket!.equipmentId;
    }

    _loadClients();
  }

  Future<void> _loadClients() async {
    try {
      setState(() => _isLoading = true);
      final token = await ApiService.getToken();

      final response = await http.get(
        Uri.parse(
          '${ApiService.baseUrl}/contract/getContractById/${widget.contractId}',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final rawClients = data['rows']['clients'] ?? [];
        final clientIds =
            rawClients is List<String>
                ? rawClients
                : rawClients.map<String>((c) => c['_id'].toString()).toList();

        if (clientIds.isNotEmpty) {
          await _loadClientDetails(clientIds);
          await _loadEquipments();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No clients found for this contract')),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading clients: ${e.toString()}')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadClientDetails(List<String> clientIds) async {
    try {
      final token = await ApiService.getToken();
      final clients = await Future.wait(
        clientIds.map((clientId) async {
          final response = await http.get(
            Uri.parse('${ApiService.baseUrl}/client/getClientById/$clientId'),
            headers: {'Authorization': 'Bearer $token'},
          );

          if (response.statusCode == 200) {
            final clientData = json.decode(response.body);
            return {
              'id': clientId,
              'name': '${clientData['firstName']} ${clientData['lastName']}',
              'email': clientData['email'],
            };
          }
          return null;
        }),
      );

      setState(() {
        _clients = clients.whereType<Map<String, dynamic>>().toList();
        if (_clients.isNotEmpty && !_isEditMode) {
          _selectedClientId = _clients.first['id'];
        }
      });
    } catch (e) {
      throw Exception('Failed to load client details: $e');
    }
  }

  Future<void> _loadEquipments() async {
    try {
      setState(() => _isLoading = true);
      final token = await ApiService.getToken();

      final response = await http.get(
        Uri.parse(
          '${ApiService.baseUrl}/contract/getListEquipmentByContract/${widget.contractId}',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> rawEquipmentList = data['rows'] ?? [];

        // Flatten equipment lists
        List<Map<String, dynamic>> flatEquipments = [];

        for (var siteEquipment in rawEquipmentList) {
          if (siteEquipment['listEquipmentHard'] != null) {
            for (var hardEq in siteEquipment['listEquipmentHard']) {
              flatEquipments.add({
                'id': hardEq['_id'],
                'name': hardEq['nomPice'] ?? 'Unknown Hardware',
                'type': 'Hardware',
                'sn': hardEq['SN'] ?? 'N/A',
              });
            }
          }

          if (siteEquipment['listEquipmentSoft'] != null) {
            for (var softEq in siteEquipment['listEquipmentSoft']) {
              flatEquipments.add({
                'id': softEq['_id'],
                'name': softEq['equipmentName'] ?? 'Unknown Software',
                'type': 'Software',
                'sn': softEq['version'] ?? 'N/A',
              });
            }
          }
        }

        setState(() {
          _equipments = flatEquipments;
          if (_equipments.isNotEmpty && !_isEditMode) {
            _selectedEquipmentId = _equipments.first['id'];
          }
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Equipment error: ${e.toString()}')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _onClientChanged(String? clientId) async {
    if (clientId == null) return;

    setState(() {
      _selectedClientId = clientId;
      _selectedEquipmentId = null;
      _isLoading = true;
    });

    setState(() => _isLoading = false);
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result != null) {
      setState(() => _selectedFiles = result.files);
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedClientId == null || _selectedEquipmentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a client and equipment')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_isEditMode) {
        await ApiService.updateTicket(
          ticketId: widget.ticket!.id,
          title: _titleController.text,
          description: _descController.text,
          clientId: _selectedClientId!,
          equipmentId: _selectedEquipmentId!,
          files: _selectedFiles,
        );
      } else {
        await ApiService.createTicket(
          title: _titleController.text,
          description: _descController.text,
          clientId: _selectedClientId!,
          equipmentId: _selectedEquipmentId!,
          contractId: widget.contractId,
          files: _selectedFiles,
        );
      }

      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Ticket ${_isEditMode ? 'updated' : 'created'} successfully!',
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  bool _canSubmit() {
    return _titleController.text.isNotEmpty &&
        _descController.text.isNotEmpty &&
        _selectedClientId != null &&
        _selectedEquipmentId != null;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Center(
                    child: Text(
                      _isEditMode ? 'Edit Ticket' : 'Create Ticket',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Colors.blueGrey.shade900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_isLoading)
                    LinearProgressIndicator(
                      minHeight: 3,
                      backgroundColor: Colors.blue.shade50,
                      color: Colors.blue.shade400,
                    ),
                  const SizedBox(height: 14),

                  // Title
                  Material(
                    elevation: 0,
                    borderRadius: BorderRadius.circular(12),
                    child: TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'Title*',
                        prefixIcon: const Icon(Icons.title_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                      ),
                      validator:
                          (value) =>
                              value?.isEmpty ?? true ? 'Required field' : null,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Description
                  Material(
                    elevation: 0,
                    borderRadius: BorderRadius.circular(12),
                    child: TextFormField(
                      controller: _descController,
                      decoration: InputDecoration(
                        labelText: 'Description*',
                        prefixIcon: const Icon(Icons.description_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                      ),
                      maxLines: 3,
                      validator:
                          (value) =>
                              value?.isEmpty ?? true ? 'Required field' : null,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Client Dropdown
                  Material(
                    elevation: 0,
                    borderRadius: BorderRadius.circular(12),
                    child: DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'Client*',
                        prefixIcon: const Icon(Icons.person_outline),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                      ),
                      value: _selectedClientId,
                      items:
                          _clients
                              .map(
                                (client) => DropdownMenuItem<String>(
                                  value: client['id'],
                                  child: Text(client['name']),
                                ),
                              )
                              .toList(),
                      onChanged: _clients.isEmpty ? null : _onClientChanged,
                      validator:
                          (value) => value == null ? 'Select a client' : null,
                      isExpanded: true,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Equipment Dropdown
                  _equipments.isEmpty
                      ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Row(
                          children: [
                            Icon(Icons.memory, color: Colors.grey.shade400),
                            const SizedBox(width: 8),
                            const Text(
                              "No equipment available",
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                      : Material(
                        elevation: 0,
                        borderRadius: BorderRadius.circular(12),
                        child: DropdownButtonFormField<String>(
                          decoration: InputDecoration(
                            labelText: 'Equipment*',
                            prefixIcon: const Icon(Icons.memory),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 16,
                            ),
                          ),
                          value: _selectedEquipmentId,
                          items:
                              _equipments
                                  .map(
                                    (equip) => DropdownMenuItem<String>(
                                      value: equip['id'],
                                      child: Text(
                                        '${equip['name']} (${equip['type']} • ${equip['sn']})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              (value) =>
                                  setState(() => _selectedEquipmentId = value),
                          validator:
                              (value) =>
                                  value == null ? 'Select equipment' : null,
                          isExpanded: true,
                        ),
                      ),
                  const SizedBox(height: 12),

                  // File Picker
                  Row(
                    children: [
                      ElevatedButton.icon(
                        icon: const Icon(Icons.attach_file, size: 18),
                        label: const Text('Attach Files'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade50,
                          foregroundColor: Colors.blue.shade700,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        onPressed: _isLoading ? null : _pickFiles,
                      ),
                      const SizedBox(width: 8),
                      if (_selectedFiles.isNotEmpty)
                        Text(
                          '${_selectedFiles.length} file(s)',
                          style: TextStyle(
                            color: Colors.blue.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                  if (_selectedFiles.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children:
                          _selectedFiles
                              .map(
                                (file) => Chip(
                                  label: Text(
                                    file.name,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  onDeleted:
                                      () => setState(
                                        () => _selectedFiles.remove(file),
                                      ),
                                  backgroundColor: Colors.blue.shade50,
                                  deleteIconColor: Colors.red.shade400,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                  ],
                  const SizedBox(height: 22),

                  // Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed:
                            _isLoading ? null : () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.blueGrey.shade600,
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        icon: Icon(
                          _isEditMode
                              ? Icons.save_outlined
                              : Icons.add_circle_outline,
                          size: 20,
                        ),
                        label: Text(_isEditMode ? 'Update' : 'Create'),
                        onPressed:
                            _canSubmit() && !_isLoading ? _submitForm : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          foregroundColor: Colors.white,
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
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
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }
}
