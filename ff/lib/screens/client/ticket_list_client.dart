import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/header.dart';
import 'package:ff/screens/widgets/app_navigation_client.dart';
import 'package:ff/services/api_service.dart';
import 'package:ff/providers/auth_provider.dart';
import 'solution_client.dart';

/// Model for a ticket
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
  final String siteId;
  final String siteName;
  final String clientName;
  final List<Map<String, dynamic>> equipmentList;
  final List<Map<String, dynamic>> filesList;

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

/// A model for the stats at the top
class StatItem {
  final String title;
  int count;
  final IconData icon;
  final Color color;

  StatItem(this.title, this.count, this.icon, this.color);
}

class TicketListClientScreen extends StatefulWidget {
  static const routeName = 'ticket-list';
  const TicketListClientScreen({super.key});

  @override
  State<TicketListClientScreen> createState() => _TicketListClientScreenState();
}

class _TicketListClientScreenState extends State<TicketListClientScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  final ScrollController _scrollController = ScrollController();
  bool _showScrollIndicator = true;
  bool _isSearching = false;
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  String? _currentFilterStatus;

  List<TicketItem> _tickets = [];
  List<StatItem> ticketStats = [
    StatItem('All Tickets', 0, Icons.grid_view, Colors.blue),
    StatItem('Not Assigned', 0, Icons.assignment_late, Colors.purple),
    StatItem('Assigned', 0, Icons.assignment_ind, Colors.green),
    StatItem('In Progress', 0, Icons.autorenew, Colors.orange),
    StatItem('Resolved', 0, Icons.verified, Colors.lightBlue),
    StatItem('Closed', 0, Icons.check_circle, Colors.teal),
    StatItem('Deleted', 0, Icons.delete, Colors.red),
  ];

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
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.userId;
      final role = authProvider.role;

      List<dynamic> response;

      if (role == 'clientManager') {
        response = await ApiService.getAllTicketByClientManager(userId!);
      } else {
        response = await ApiService.getAllTicketByClient(userId!);
      }

      final tickets =
          response.map((ticket) {
            // Prepare equipmentId
            final equipmentId =
                ticket['equipmentHardId']?['_id']?.toString() ??
                ticket['equipmentSoftId']?['_id']?.toString() ??
                '';

            // Prepare siteId and siteName
            final siteId = ticket['siteId']?['_id']?.toString() ?? '';
            final siteName =
                ticket['siteId']?['name']?.toString() ?? 'Unknown Site';

            // Prepare clientName
            final clientName =
                ticket['clientId'] != null
                    ? '${ticket['clientId']['firstName']} ${ticket['clientId']['lastName']}'
                    : 'Unknown Client';

            // Prepare equipmentList
            final List<Map<String, dynamic>> equipmentList = [];
            if (ticket['equipmentHardId'] != null) {
              equipmentList.add({
                'name': ticket['equipmentHardId']['nomPice'] ?? 'Unknown',
                'sn': ticket['equipmentHardId']['SN'] ?? 'Unknown',
                'type': 'Hardware',
                'supportId': ticket['equipmentHardId']['_id'] ?? 'Unknown',
              });
            }
            if (ticket['equipmentSoftId'] != null) {
              equipmentList.add({
                'name': ticket['equipmentSoftId']['equipmentName'] ?? 'Unknown',
                'sn': ticket['equipmentSoftId']['version'] ?? 'Unknown',
                'type': 'Software',
                'supportId': ticket['equipmentSoftId']['_id'] ?? 'Unknown',
              });
            }

            // Prepare filesList
            final List<Map<String, dynamic>> filesList = [];
            if (ticket['listOfFiles'] != null &&
                ticket['listOfFiles'] is List) {
              for (var file in ticket['listOfFiles']) {
                filesList.add({
                  'name': file['title'] ?? 'Untitled',
                  'url': file['path'] ?? '',
                });
              }
            }

            return TicketItem(
              id: ticket['_id'],
              ticketNumber: ticket['number'],
              assignedTo:
                  (ticket['technicienId'] != null &&
                          ticket['technicienId'].isNotEmpty)
                      ? '${ticket['technicienId'][0]['firstName']} ${ticket['technicienId'][0]['lastName']}'
                      : 'Not Assigned',
              createdDate: DateTime.parse(ticket['creationDate']),
              isExpired: ticket['isExpired'] ?? false,
              description: ticket['description'],
              status: ticket['status'] ?? 'Not Assigned',
              clientId: ticket['clientId']?['_id'] ?? '',
              equipmentId: equipmentId,
              siteId: siteId,
              siteName: siteName,
              clientName: clientName,
              equipmentList: equipmentList,
              filesList: filesList,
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
        Colors.purple,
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
        Colors.orange,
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
        Colors.grey,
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
      builder: (context) => const TicketForm(),
    ).then((_) => _fetchTickets()); // Rafraîchir la liste après création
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

  Future<void> _downloadFile(String url) async {
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not open file: $url')));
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
      drawer: const AppNavigationClient(
        currentRoute: TicketListClientScreen.routeName,
      ),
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
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: Row(
        children: [
          const Text(
            'Tickets List',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const Spacer(),
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: _isSearching ? 180 : 50,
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
                        contentPadding: EdgeInsets.symmetric(horizontal: 8),
                        isDense: true,
                      ),
                      onChanged: (value) {},
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                IconButton(
                  icon: Icon(_isSearching ? Icons.close : Icons.search),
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
          const SizedBox(width: 12),
          ElevatedButton.icon(
            icon: const Icon(Icons.add, size: 20),
            label: const SizedBox.shrink(),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              minimumSize: const Size(0, 40),
            ),
            onPressed: _showAddTicketDialog,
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
    final isAssigned =
        ticket.status == 'Assigned' ||
        ticket.status == 'In Progress' ||
        ticket.status == 'Resolved' ||
        ticket.status == 'Closed';

    final resolvedColor = Colors.lightBlue;
    final closedColor = Colors.grey;

    final backgroundColor =
        isDeleted
            ? Colors.red.shade100
            : isResolved
            ? resolvedColor.withOpacity(0.05)
            : isClosed
            ? closedColor.withOpacity(0.05)
            : Colors.white;

    final textColor =
        isDeleted
            ? Colors.red
            : isResolved
            ? resolvedColor.shade800
            : isClosed
            ? closedColor.shade800
            : Colors.black87;

    final iconColor =
        isDeleted
            ? Colors.red.shade400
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

              // Action buttons with modern styling
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  // Chat button (only for assigned tickets)
                  if (ticket.status == 'In Progress' ||
                      ticket.status == 'Resolved')
                    Tooltip(
                      message: 'Chat',
                      child: OutlinedButton.icon(
                        icon: const Icon(
                          Icons.chat_bubble_outline,
                          size: 20,
                          color: Colors.green,
                        ),
                        label: const Text(
                          'Chat',
                          style: TextStyle(color: Colors.green),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (context) => SolutionChatClientScreen(
                                    ticketId: ticket.id,
                                  ),
                            ),
                          );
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
                            color: Colors.green.withOpacity(0.3),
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
  }

  // Add these helper methods to your class
  Color _getStatusColor(String status) {
    switch (status) {
      case 'Not Assigned':
        return Colors.purple.shade50;
      case 'Assigned':
        return Colors.green.shade50;
      case 'In Progress':
        return Colors.orange.shade50;
      case 'Resolved':
        return Colors.lightBlue.shade50;
      case 'Closed':
        return Colors.grey.shade50;
      default:
        return Colors.black;
    }
  }

  Color _getStatusTextColor(String status) {
    switch (status) {
      case 'Not Assigned':
        return Colors.purple.shade800;
      case 'Assigned':
        return Colors.green.shade800;
      case 'In Progress':
        return Colors.orange.shade800;
      case 'Resolved':
        return Colors.lightBlue.shade800;
      case 'Closed':
        return Colors.grey.shade800; //teal
      default:
        return Colors.black;
    }
  }
}

class TicketForm extends StatefulWidget {
  const TicketForm({super.key});

  @override
  State<TicketForm> createState() => _TicketFormState();
}

class _TicketFormState extends State<TicketForm> {
  final _formKey = GlobalKey<FormState>();
  Map<String, dynamic>? _selectedEquipment;
  PlatformFile? _selectedFile;
  List<dynamic> _equipments = [];
  bool _isLoadingEquipments = true;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchEquipments();
  }

  Future<void> _fetchEquipments() async {
    try {
      print('Fetching equipments for client...');
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final clientId = authProvider.userId;

      if (clientId != null) {
        print('Client ID: $clientId');
        final equipments = await ApiService.getClientEquipments(clientId);

        // Log de débogage
        print('Received ${equipments.length} equipments:');
        equipments.forEach((eq) => print(eq));

        setState(() {
          _equipments = equipments;
          _isLoadingEquipments = false;
        });
      } else {
        print('Client ID is null!');
        setState(() => _isLoadingEquipments = false);
      }
    } catch (e) {
      print('Equipment fetch error: $e');
      setState(() => _isLoadingEquipments = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error loading equipment: $e')));
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result != null) {
      setState(() => _selectedFile = result.files.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const blue = Colors.blue;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Text(
                    'New Ticket',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: blue,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: 'Title',
                    prefixIcon: const Icon(Icons.title_outlined, color: blue),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: blue, width: 2),
                    ),
                  ),
                  validator:
                      (value) => value?.isEmpty ?? true ? 'Required' : null,
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _descController,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    prefixIcon: const Icon(
                      Icons.description_outlined,
                      color: blue,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: blue, width: 2),
                    ),
                    alignLabelWithHint: true,
                  ),
                  maxLines: 4,
                  validator:
                      (value) => value?.isEmpty ?? true ? 'Required' : null,
                ),
                const SizedBox(height: 18),
                // Equipment selection
                _isLoadingEquipments
                    ? const Center(child: CircularProgressIndicator())
                    : _equipments.isEmpty
                    ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        "No equipment available",
                        style: TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    )
                    : Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: blue.withOpacity(0.5),
                          width: 1.2,
                        ),
                        color: blue.withOpacity(0.03),
                      ),
                      child: DropdownButtonFormField<Map<String, dynamic>>(
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Select Equipment',
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: blue,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                        ),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: blue,
                        ),
                        items:
                            _equipments.map<
                              DropdownMenuItem<Map<String, dynamic>>
                            >((eq) {
                              return DropdownMenuItem<Map<String, dynamic>>(
                                value: eq,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 60,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor: blue.withOpacity(0.08),
                                        child: const Icon(
                                          Icons.devices_other,
                                          color: blue,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              eq['name'],
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 15,
                                                color: blue,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${eq['type']} • ${eq['sn']}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: blue.withOpacity(0.7),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                        onChanged:
                            (value) =>
                                setState(() => _selectedEquipment = value),
                        validator: (value) => value == null ? 'Required' : null,
                        value: _selectedEquipment,
                        selectedItemBuilder: (context) {
                          return _equipments.map<Widget>((eq) {
                            final isSelected = _selectedEquipment == eq;
                            return Container(
                              constraints: const BoxConstraints(minHeight: 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.devices_other,
                                    size: 18,
                                    color: blue,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      eq['name'],
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        fontSize: 14,
                                        color:
                                            isSelected
                                                ? blue
                                                : theme
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.color,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList();
                        },
                      ),
                    ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _pickFile,
                      icon: const Icon(
                        Icons.attach_file,
                        size: 18,
                        color: Colors.white,
                      ),
                      label: const Text('Browse'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        backgroundColor: blue,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        _selectedFile?.name ?? 'No file selected',
                        style: TextStyle(
                          color: _selectedFile != null ? blue : Colors.grey,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        foregroundColor: blue.withOpacity(0.7),
                        textStyle: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      child: const Text('Close'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _isLoadingEquipments ? null : _submitForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState?.validate() ?? false) {
      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final clientId = authProvider.userId;

        if (clientId == null) throw Exception('Client ID not found');
        if (_selectedEquipment == null)
          throw Exception('Equipment not selected');

        // Récupérer contractId depuis l'équipement
        final contractId = _selectedEquipment!['contractId'];

        if (contractId == null) {
          throw Exception('Contract ID missing in equipment data');
        }

        await ApiService.createTicket(
          title: _titleController.text,
          description: _descController.text,
          clientId: clientId,
          equipmentId: _selectedEquipment!['id'],
          contractId: contractId, // Envoyé au backend
          files: _selectedFile != null ? [_selectedFile!] : [],
        );

        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ticket created successfully')),
        );
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }
}
