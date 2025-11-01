import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../widgets/app_navigation_drawer.dart';
import '../widgets/Headeradmin.dart';
import 'package:provider/provider.dart';
import 'package:ff/providers/user_provider.dart';
import '../../services/api_service.dart';
import 'package:intl/intl.dart';
import 'dart:async';

void main() {
  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => UserProvider())],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OPM Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.grey[50],
        appBarTheme: AppBarTheme(
          elevation: 0,
          backgroundColor: Colors.red[700],
          iconTheme: const IconThemeData(color: Colors.white),
          titleTextStyle: TextStyle(
            color: Colors.grey[800],
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          toolbarHeight: 70,
        ),
      ),
      home: const AdmidashboardScreen(),
    );
  }
}

class AdmidashboardScreen extends StatefulWidget {
  static const routeName = '/dashboard';
  const AdmidashboardScreen({super.key});

  @override
  State<AdmidashboardScreen> createState() => _AdmidashboardScreenState();
}

class _AdmidashboardScreenState extends State<AdmidashboardScreen>
    with TickerProviderStateMixin {
  int _currentPageIndex = 0;
  final PageController _pageController = PageController();
  List<dynamic> _topTechnicians = [];
  List<dynamic> _recentTickets = [];
  DateTime? _selectedSearchDate;
  List<dynamic> _filteredTickets = [];
  bool _isLoading = false;

  // Animation controllers
  late AnimationController _pieAnimationController;
  late Animation<double> _pieAnimation;
  
  late AnimationController _barAnimationController;
  late Animation<double> _barAnimation;
  
  Map<String, dynamic> _stats = {
    'total': 0,
    'inProgress': 0,
    'resolved': 0,
    'closed': 0,
    'distribution': {'In Progress': 0, 'Resolved': 0, 'Closed': 0},
  };

  @override
  void initState() {
    super.initState();
    
    // Initialize pie chart animation
    _pieAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _pieAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _pieAnimationController,
        curve: Curves.easeOutCubic,
      ),
    );
    
    // Initialize bar chart animation
    _barAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _barAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _barAnimationController,
        curve: Curves.easeOutCubic,
      ),
    );
    
    _loadDashboardStats();
    _loadTopTechnicians();
    _loadRecentTickets();
  }

  @override
  void dispose() {
    _pieAnimationController.dispose();
    _barAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentTickets() async {
    try {
      final tickets = await ApiService.getRecentTickets();
      setState(() => _recentTickets = tickets);
    } catch (e) {
      print('Error loading recent tickets: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load recent tickets: $e')),
      );
    }
  }

  Future<void> _loadTopTechnicians() async {
    try {
      final technicians = await ApiService.getTopTechnicians();
      setState(() => _topTechnicians = technicians);
      
      // Start bar chart animation after data loads
      if (technicians.isNotEmpty) {
        _barAnimationController.reset();
        _barAnimationController.forward();
      }
    } catch (e) {
      print('Error loading technicians: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to load technicians: $e')));
    }
  }

  Future<void> _loadDashboardStats() async {
    try {
      final response = await ApiService.getDashboardStats();

      // Debug print to verify response structure
      print('Raw response: $response');

      setState(() {
        _stats = {
          'total': response['allTicketsCount'] ?? 0,
          'inProgress': response['ticketsInProgressCount'] ?? 0,
          'resolved': response['validTicketCount'] ?? 0,
          'closed': response['closedTicketCount'] ?? 0,
          'distribution': {
            'In Progress': response['ticketsInProgressCount'] ?? 0,
            'Resolved': response['validTicketCount'] ?? 0,
            'Closed': response['closedTicketCount'] ?? 0,
          },
        };

        // Additional debug print
        print('Processed stats: $_stats');
      });
      
      // Start pie chart animation after data loads
      if ((response['allTicketsCount'] ?? 0) > 0) {
        _pieAnimationController.reset();
        _pieAnimationController.forward();
      }
    } catch (e) {
      print('Error loading stats: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load dashboard data: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const Headeradmin(
        title: 'Dashboard',
        subtitle: 'OPM Management System',
      ),
      drawer: const AppNavigationAdmin(
        currentRoute: AdmidashboardScreen.routeName,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildQuickStats(),
                        const SizedBox(height: 24),
                        _buildChartSection(),
                        const SizedBox(height: 24),
                        _buildTechnicianChartSection(),
                        const SizedBox(height: 32),
                        _buildTicketListHeader(),
                      ]),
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

  Widget _buildTechnicianChartSection() {
    // Generate random colors if needed (or use a predefined palette)
    final colors = [Colors.blue, Colors.green, Colors.orange, Colors.purple];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Top 4 Technicians per tickets',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: _topTechnicians.isEmpty
                ? _buildEmptyState()
                : AnimatedBuilder(
                    animation: _barAnimation,
                    builder: (context, child) {
                      return BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          barTouchData: BarTouchData(enabled: true),
                          titlesData: FlTitlesData(
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (value, meta) {
                                  final index = value.toInt();
                                  if (index < 0 || index >= _topTechnicians.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      _topTechnicians[index]['firstName'] ?? 'Tech',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey[700],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                },
                                reservedSize: 40,
                              ),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (value, meta) {
                                  return Text(
                                    value.toInt().toString(),
                                    style: TextStyle(
                                      color: Colors.grey[700],
                                      fontSize: 12,
                                    ),
                                  );
                                },
                              ),
                            ),
                            topTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          gridData: FlGridData(show: false),
                          barGroups: _topTechnicians
                              .asMap()
                              .entries
                              .map(
                                (entry) => BarChartGroupData(
                                  x: entry.key,
                                  barRods: [
                                    BarChartRodData(
                                      toY: ((entry.value['ticketCount'] as num?)?.toDouble() ?? 0) * _barAnimation.value,
                                      color: colors[entry.key % colors.length],
                                      width: 20,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                ),
                              )
                              .toList(),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
          _buildTechnicianLegend(),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.group_off, size: 40, color: Colors.grey),
          SizedBox(height: 10),
          Text('No technician data available'),
        ],
      ),
    );
  }

  Widget _buildTechnicianLegend() {
    final colors = [Colors.blue, Colors.green, Colors.orange, Colors.purple];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Technician Legend',
          style: TextStyle(color: Colors.grey[700], fontSize: 12),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 20,
          runSpacing: 10,
          children: _topTechnicians
              .asMap()
              .entries
              .map(
                (entry) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: colors[entry.key % colors.length],
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${entry.value['firstName']} (${entry.value['ticketCount']})',
                      style: TextStyle(
                        color: Colors.grey[700],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildQuickStats() {
    return SizedBox(
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _buildStatItem(
            Icons.assignment,
            '${_stats['total']}',
            'Total Tickets',
            Colors.lightBlue,
          ),
          _buildStatItem(
            Icons.timelapse,
            '${_stats['inProgress']}',
            'In Progress',
            Colors.orange,
          ),
          _buildStatItem(
            Icons.check_circle,
            '${_stats['resolved']}',
            'Resolved',
            Colors.green,
          ),
          _buildStatItem(
            Icons.lock_outline, // Icon representing something closed
            '${_stats['closed']}',
            'Closed',
            Colors.grey,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    IconData icon,
    String value,
    String label,
    Color color,
  ) {
    return Container(
      width: 160,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                label,
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChartSection() {
    final distribution = _stats['distribution'] as Map<String, dynamic>;
    final total = distribution.values.fold(
      0,
      (sum, value) => sum + (value as int),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ticket Distribution',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: AnimatedBuilder(
              animation: _pieAnimation,
              builder: (context, child) {
                // Create sections only for statuses with tickets
                final sections = <PieChartSectionData>[];

                if (distribution['In Progress'] > 0) {
                  sections.add(
                    _buildPieSection(
                      'In Progress',
                      distribution['In Progress'] * _pieAnimation.value,
                      total,
                      Colors.orange,
                    ),
                  );
                }

                if (distribution['Resolved'] > 0) {
                  sections.add(
                    _buildPieSection(
                      'Resolved',
                      distribution['Resolved'] * _pieAnimation.value,
                      total,
                      Colors.green,
                    ),
                  );
                }

                if (distribution['Closed'] > 0) {
                  sections.add(
                    _buildPieSection(
                      'Closed',
                      distribution['Closed'] * _pieAnimation.value,
                      total,
                      Colors.grey,
                    ),
                  );
                }

                // Show message if no tickets
                if (sections.isEmpty) {
                  return Center(
                    child: Text(
                      'No tickets found',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  );
                }

                return PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 50,
                    sections: sections,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          _buildChartLegend(distribution),
        ],
      ),
    );
  }

  PieChartSectionData _buildPieSection(
    String status,
    double value,
    int total,
    Color color,
  ) {
    final percentage = total > 0 ? (value / total * 100).toStringAsFixed(1) : '0';
    return PieChartSectionData(
      value: value,
      color: color,
      title: '$percentage%',
      radius: 30,
      titleStyle: const TextStyle(color: Colors.white, fontSize: 12),
    );
  }

  Widget _buildChartLegend(Map<String, dynamic> distribution) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildLegendItem(
          'In Progress',
          Colors.orange,
          distribution['In Progress'],
        ),
        _buildLegendItem('Resolved', Colors.green, distribution['Resolved']),
        _buildLegendItem('Closed', Colors.grey, distribution['Closed']),
      ],
    );
  }

  Widget _buildLegendItem(String text, Color color, int? count) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          '$text (${count ?? 0})',
          style: TextStyle(color: Colors.grey[700], fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildTicketListHeader() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _currentPageIndex == 0
                  ? 'View Tickets (4 Recent)' //0000000000000000000000000
                  : 'Search by Date',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.arrow_left,
                    color:
                        _currentPageIndex == 0
                            ? Colors.grey
                            : Theme.of(context).primaryColor,
                    size: 32,
                  ),
                  onPressed:
                      () => _pageController.previousPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.arrow_right,
                    color:
                        _currentPageIndex == 1
                            ? Colors.grey
                            : Theme.of(context).primaryColor,
                    size: 32,
                  ),
                  onPressed:
                      () => _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      ),
                ),
              ],
            ),
          ],
        ),
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.6, // Increased height
          child: PageView(
            controller: _pageController,
            onPageChanged: (index) => setState(() => _currentPageIndex = index),
            children: [_buildTicketList(), _buildDateSearchBar()],
          ),
        ),
      ],
    );
  }

  Widget _buildDateSearchBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.calendar_month, size: 20, color: Colors.blue),
          Text(
            'Select Date to View Tickets',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
            Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 14),
              label: Text(
                _selectedSearchDate != null
                  ? DateFormat('yyyy-MM-dd').format(_selectedSearchDate!)
                  : 'Pick Date',
                style: const TextStyle(fontSize: 14),
              ),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
              ),
              onPressed: _showDatePicker,
              ),
              const SizedBox(width: 16),
              if (_selectedSearchDate != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
                decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                children: [
                  const Icon(Icons.confirmation_number, size: 16, color: Colors.blue),
                  const SizedBox(width: 4),
                  Text(
                  '${_filteredTickets.length} found',
                  style: const TextStyle(fontSize: 13, color: Colors.blue, fontWeight: FontWeight.w600),
                  ),
                ],
                ),
              ),
            ],
            ),
          const SizedBox(height: 5),
          if (_isLoading)
            const CircularProgressIndicator()
          else if (_selectedSearchDate != null)
            Expanded(child: _buildFilteredTicketsByDate()),
        ],
      ),
    );
  }

  Widget _buildFilteredTicketsByDate() {
  if (_isLoading) {
    return const Center(child: CircularProgressIndicator());
  }

  if (_filteredTickets.isEmpty) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.assignment_outlined, size: 60, color: Colors.grey),
        const SizedBox(height: 24),
        Text(
          _selectedSearchDate == null
              ? 'Select a date to view tickets'
              : 'No tickets found for selected date',
          style: TextStyle(color: Colors.grey[600], fontSize: 16),
        ),
      ],
    );
  }

  return ListView.builder(
    itemCount: _filteredTickets.length,
    itemBuilder: (context, index) => _buildFilteredTicketCard(_filteredTickets[index]),
  );
}

Widget _buildFilteredTicketCard(Map<String, dynamic> ticket) {
  final status = ticket['status'] ?? 'Unknown';
  final statusColor = _getStatusColor(status);
  final ticketNumber = ticket['ticketNumber'] ?? '#Unknown';
  final creationDate = ticket['creationDate'] != null
      ? DateFormat('MMM dd, yyyy - HH:mm').format(
          DateTime.parse(ticket['creationDate']).toLocal())
      : 'Unknown date';

  return Card(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Colors.grey[200]!),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: Container(
        width: 4,
        height: 40,
        decoration: BoxDecoration(
          color: statusColor,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      title: Text(
        ticketNumber,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(creationDate),
      trailing: _buildStatusChip(status, statusColor),
    ),
  );
}

  Future<void> _showDatePicker() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );

    if (selectedDate != null) {
      setState(() {
        _selectedSearchDate = selectedDate;
        _filteredTickets = [];
        _isLoading = true;
      });

      try {
        final tickets = await ApiService.getTicketsByDate(selectedDate);
        setState(() {
          _filteredTickets = tickets;
          _isLoading = false;
        });
      } catch (e) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load tickets: $e')));
      }
    }
  }

  Widget _buildTicketList() {
    if (_recentTickets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment, size: 60, color: Colors.grey[300]),
            SizedBox(height: 16),
            Text(
              'No recent tickets',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _recentTickets.length,
      itemBuilder: (context, index) => _buildTicketCard(_recentTickets[index]),
    );
  }

  Widget _buildTicketCard(Map<String, dynamic> ticket) {
    final status = ticket['status'] ?? 'Unknown';
    final statusColor = _getStatusColor(status);
    final ticketNumber = ticket['ticketNumber'] ?? '#Unknown';
    final lastUpdate =
        ticket['lastStatusUpdate'] != null
            ? _formatRelativeTime(ticket['lastStatusUpdate'])
            : 'Unknown time';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[200]!),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 4,
          height: 40,
          decoration: BoxDecoration(
            color: statusColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        title: Text(
          ticketNumber,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text('Last updated: $lastUpdate'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [_buildStatusChip(status, statusColor)],
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status, Color color) {
  return ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 80),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        status,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );
}

  String _formatRelativeTime(String dateString) {
  try {
    final date = DateTime.parse(dateString).toLocal();
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 30) {
      return DateFormat('MMM dd, yyyy').format(date);
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  } catch (e) {
    return 'Unknown time';
  }
}

  Color _getStatusColor(String status) {
    switch (status) {
      case 'In Progress':
        return Colors.orange;
      case 'Resolved':
        return Colors.green;
      case 'Closed':
        return Colors.grey;
      default:
        return Colors.black;
    }
  }
}