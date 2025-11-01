import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../widgets/app_navigation_client.dart';
import '../widgets/header.dart';

// Visit model class
class Visit {
  final String id;
  final String title;
  final DateTime start;
  final DateTime end;
  final String status;
  final String siteName;
  final String address;
  final String contractType; // New field
  final String contractNature; // New field
  final String contractSLA; // New field
  final DateTime contractStartDate; // New field
  final DateTime contractEndDate; // New field
  final List<dynamic> technicians; // New field (list of technicians)

  Visit({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.status,
    required this.siteName,
    required this.address,
    required this.contractType,
    required this.contractNature,
    required this.contractSLA,
    required this.contractStartDate,
    required this.contractEndDate,
    required this.technicians,
  });

  factory Visit.fromJson(Map<String, dynamic> json) => Visit(
    id: json['id'],
    title: json['title'],
    start: DateTime.parse(json['start']),
    end: DateTime.parse(json['end']),
    status: json['status'],
    siteName: json['siteName'],
    address: json['address'],
    contractType: json['contractType'] ?? 'N/A',
    contractNature: json['contractNature'] ?? 'N/A',
    contractSLA: json['contractSLA'] ?? 'N/A',
    contractStartDate: DateTime.parse(json['contractStartDate']),
    contractEndDate: DateTime.parse(json['contractEndDate']),
    technicians: json['technicians'] ?? [],
  );
}

class CalendarClientScreen extends StatefulWidget {
  static const routeName = '/calendar';

  const CalendarClientScreen({super.key});

  @override
  State<CalendarClientScreen> createState() => _CalendarClientScreenState();
}

class _CalendarClientScreenState extends State<CalendarClientScreen> {
  DateTime _currentDate = DateTime.now();
  final TextEditingController _dateController = TextEditingController();
  int? _searchedDay;
  List<Visit> _visits = [];
  bool _isLoading = true;
  String? _clientId;

  @override
  void initState() {
    super.initState();
    _updateControllerDate();
    _fetchClientVisits();
  }

  Future<void> _fetchClientVisits() async {
    // Get client ID from authentication provider
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    _clientId = authProvider.userId; // Use userId getter

    if (_clientId == null) {
      setState(() => _isLoading = false);
      _showError('Client ID not available');
      return;
    }

    try {
      final response = await http.get(
        Uri.parse(
          'http://10.0.2.2:3000/api/vistepreventive/getlistvisiteprevForClient/$_clientId',
        ),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _visits =
              (data['rows'] as List)
                  .map((json) => Visit.fromJson(json))
                  .toList();
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
        _showError('Failed to load visits');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showError('Error loading visits: ${e.toString()}');
    }
  }

  List<Visit> _getVisitsForDay(DateTime day) {
    return _visits.where((visit) {
      return day.isAfter(visit.start.subtract(const Duration(days: 1))) &&
          day.isBefore(visit.end.add(const Duration(days: 1)));
    }).toList();
  }

  void _showVisitsBottomSheet(List<Visit> visits) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder:
          (context) => Container(
            padding: const EdgeInsets.all(16),
            height: MediaQuery.of(context).size.height * 0.8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Visits on ${DateFormat('MMM dd, yyyy').format(visits[0].start)}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: visits.length,
                    itemBuilder:
                        (context, index) => Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Title and status row
                                Row(
                                  children: [
                                    Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: _getStatusColor(
                                          visits[index].status,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                      // Remove site name and address from the title if present
                                      visits[index].title
                                        .replaceAll(visits[index].siteName, '')
                                        .replaceAll(visits[index].address, '')
                                        .replaceAll('  ', ' ')
                                        .trim(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                      ),
                                    ),
                                    Text(
                                      visits[index].status,
                                      style: TextStyle(
                                        color: _getStatusColor(
                                          visits[index].status,
                                        ),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                // Site details
                                Text(
                                  visits[index].siteName,
                                  style: TextStyle(color: Colors.grey[700]),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  visits[index].address,
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                                const SizedBox(height: 12),

                                // Contract details
                                const Divider(),
                                const Text(
                                  'Contract Details',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Type: ',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(visits[index].contractType),
                                  ],
                                ),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Nature: ',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(visits[index].contractNature),
                                  ],
                                ),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'SLA: ',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text('${visits[index].contractSLA} hours'),
                                  ],
                                ),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Period: ',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      '${DateFormat.yMMMd().format(visits[index].contractStartDate)} - '
                                      '${DateFormat.yMMMd().format(visits[index].contractEndDate)}',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                // Technicians
                                if (visits[index].technicians.isNotEmpty) ...[
                                  const Divider(),
                                  const Text(
                                    'Assigned Technicians',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children:
                                        visits[index].technicians.map<Widget>((
                                          tech,
                                        ) {
                                          final name =
                                              '${tech['firstName']} ${tech['lastName']}';
                                          return Chip(
                                            label: Text(name),
                                            backgroundColor: Colors.blue[50],
                                          );
                                        }).toList(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'in progress':
        return Colors.blue;
      case 'done':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  void _previousMonth() => setState(() {
    _currentDate = DateTime(_currentDate.year, _currentDate.month - 1, 1);
    _searchedDay = null;
    _updateControllerDate();
  });

  void _nextMonth() => setState(() {
    _currentDate = DateTime(_currentDate.year, _currentDate.month + 1, 1);
    _searchedDay = null;
    _updateControllerDate();
  });

  void _updateControllerDate() {
    final date = _currentDate;
    _dateController.text =
        '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  void _handleDateSearch(String value) {
    final parts = value.split('/');
    if (parts.isEmpty) return;

    try {
      // Year validation
      final year = int.tryParse(parts[0]);
      if (year == null || year < 1) {
        _showError('Invalid year');
        return;
      }

      // Month handling
      int month;
      if (parts.length >= 2) {
        final parsedMonth = int.tryParse(parts[1]);
        if (parsedMonth == null || parsedMonth < 1 || parsedMonth > 12) {
          _showError('Invalid month (1-12)');
          return;
        }
        month = parsedMonth;
      } else {
        month = _currentDate.month;
      }

      // Day handling
      int? day;
      if (parts.length >= 3) {
        day = int.tryParse(parts[2]);
        if (day == null) {
          _showError('Invalid day');
          return;
        }
        final lastDay = DateTime(year, month + 1, 0).day;
        if (day < 1 || day > lastDay) {
          _showError('Invalid day for month');
          return;
        }
      }

      setState(() {
        _currentDate = DateTime(year, month, 1);
        _searchedDay = day;
        _dateController.text =
            '${year.toString().padLeft(4, '0')}/${month.toString().padLeft(2, '0')}'
            '${day != null ? '/${day.toString().padLeft(2, '0')}' : ''}';
      });
    } catch (e) {
      _showError('Invalid date format (YYYY/MM/DD)');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[400],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: const Header(
        title: 'Calendar',
        subtitle: 'OPM Management System',
      ),
      drawer: AppNavigationClient(currentRoute: CalendarClientScreen.routeName),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          children: [
            _buildHeader(),
            const SizedBox(height: 16),
            _buildDateInputField(),
            const SizedBox(height: 16),
            _buildStatusIndicators(),
            const SizedBox(height: 24),
            Expanded(child: _buildCalendarGrid()),
            _buildNavigationButtons(),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIndicators() {
    // Count visits by status
    final pendingCount = _visits.where((v) => v.status == 'Pending').length;
    final inProgressCount =
        _visits.where((v) => v.status == 'In progress').length;
    final doneCount = _visits.where((v) => v.status == 'Done').length;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStatusPill('Pending', Colors.orange, pendingCount),
          _buildStatusPill('In Progress', Colors.blue, inProgressCount),
          _buildStatusPill('Done', Colors.green, doneCount),
        ],
      ),
    );
  }

  Widget _buildStatusPill(String label, Color baseColor, int count) {
    final pillColor = baseColor.withOpacity(0.15);
    final textColor = baseColor.darker(0.3);

    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: pillColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              count.toString(),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateInputField() {
    return Column(
      children: [
        TextField(
          controller: _dateController,
          keyboardType: TextInputType.datetime,
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            hintText: 'YYYY/MM/DD',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            filled: true,
            fillColor: Colors.grey[50],
            contentPadding: const EdgeInsets.symmetric(
              vertical: 16,
              horizontal: 24,
            ),
            suffixIcon: IconButton(
              icon: Icon(Icons.search, color: Theme.of(context).primaryColor),
              onPressed: () => _handleDateSearch(_dateController.text),
            ),
          ),
          onSubmitted: _handleDateSearch,
        ),
        _buildTodayButton(),
      ],
    );
  }

  Widget _buildTodayButton() {
    final today = DateTime.now();
    final todayString =
        '${today.year}/${today.month.toString().padLeft(2, '0')}/${today.day.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(top: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Theme.of(context).primaryColor.withOpacity(0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 18,
                  color: Theme.of(context).primaryColor,
                ),
                const SizedBox(width: 8),
                Text(
                  'Today: $todayString',
                  style: TextStyle(
                    color: Theme.of(context).primaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            icon: Icon(Icons.rotate_left, size: 20, color: Colors.white),
            label: const Text(
              'Jump to Today',
              style: TextStyle(color: Colors.white),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              elevation: 2,
              shadowColor: Theme.of(context).primaryColor.withOpacity(0.2),
            ),
            onPressed: () {
              final now = DateTime.now();
              setState(() {
                _currentDate = DateTime(now.year, now.month, 1);
                _searchedDay = now.day;
                _dateController.text =
                    '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _getMonthName(_currentDate.month),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.grey[800],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _currentDate.year.toString(),
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey[700],
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarGrid() {
    final firstDay = DateTime(_currentDate.year, _currentDate.month, 1);
    final daysInMonth =
        DateTime(_currentDate.year, _currentDate.month + 1, 0).day;
    int startingWeekday = firstDay.weekday % 7;

    List<Widget> dayWidgets = [];

    // Weekday headers
    for (String day in ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']) {
      dayWidgets.add(
        Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            day,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color:
                  day == 'Sun' || day == 'Sat'
                      ? Colors.red[400]
                      : Colors.grey[600],
            ),
          ),
        ),
      );
    }

    // Empty days
    for (int i = 0; i < startingWeekday; i++) {
      dayWidgets.add(const SizedBox.shrink());
    }

    // Day numbers with visit indicators
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(_currentDate.year, _currentDate.month, day);
      final isSearchedDay = _searchedDay != null && day == _searchedDay;
      final isToday = _isToday(day);
      final dayVisits = _getVisitsForDay(date);

      dayWidgets.add(
        Container(
          alignment: Alignment.center,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap:
                  dayVisits.isNotEmpty
                      ? () => _showVisitsBottomSheet(dayVisits)
                      : null,
              child: Stack(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color:
                          isToday
                              ? Theme.of(context).primaryColor.withOpacity(0.15)
                              : isSearchedDay
                              ? Theme.of(context).primaryColor.withOpacity(0.2)
                              : null,
                      shape: BoxShape.circle,
                      border:
                          isToday
                              ? Border.all(
                                color: Theme.of(context).primaryColor,
                                width: 1.5,
                              )
                              : null,
                      boxShadow:
                          isToday
                              ? [
                                BoxShadow(
                                  color: Theme.of(
                                    context,
                                  ).primaryColor.withOpacity(0.1),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                              : null,
                    ),
                    child: Text(
                      day.toString(),
                      style: TextStyle(
                        fontWeight:
                            isToday ? FontWeight.w600 : FontWeight.normal,
                        color: _getDayColor(date),
                        fontSize: isToday ? 15 : 14,
                      ),
                    ),
                  ),
                  // Visit indicators (colored dots)
                  if (dayVisits.isNotEmpty)
                    Positioned(
                      bottom: 2,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (int i = 0; i < dayVisits.length && i < 3; i++)
                            Container(
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                color: _getStatusColor(dayVisits[i].status),
                                shape: BoxShape.circle,
                              ),
                            ),
                          if (dayVisits.length > 3)
                            Text(
                              '+${dayVisits.length - 3}',
                              style: const TextStyle(fontSize: 8),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 1.1,
      ),
      itemCount: dayWidgets.length,
      itemBuilder: (context, index) => dayWidgets[index],
    );
  }

  Color _getDayColor(DateTime date) {
    final isSearched = _searchedDay != null && date.day == _searchedDay;
    final isToday = _isToday(date.day);

    if (isToday || isSearched) {
      return Theme.of(context).primaryColor;
    }
    if (date.weekday == DateTime.sunday || date.weekday == DateTime.saturday) {
      return Colors.red[400]!;
    }
    return date.month == DateTime.now().month &&
            date.year == DateTime.now().year
        ? Colors.grey[800]!
        : Colors.grey[600]!;
  }

  bool _isToday(int day) {
    final now = DateTime.now();
    return day == now.day &&
        _currentDate.month == now.month &&
        _currentDate.year == now.year;
  }

  Widget _buildNavigationButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildNavButton(Icons.chevron_left, _previousMonth),
          const SizedBox(width: 24),
          _buildNavButton(Icons.chevron_right, _nextMonth),
        ],
      ),
    );
  }

  Widget _buildNavButton(IconData icon, VoidCallback onPressed) {
    return IconButton(
      icon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Theme.of(context).primaryColor),
      ),
      iconSize: 28,
      onPressed: onPressed,
      splashRadius: 24,
    );
  }

  String _getMonthName(int month) =>
      [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December',
      ][month - 1];
}

extension ColorDarker on Color {
  Color darker(double factor) {
    return Color.fromRGBO(
      (red * (1 - factor)).clamp(0, 255).toInt(),
      (green * (1 - factor)).clamp(0, 255).toInt(),
      (blue * (1 - factor)).clamp(0, 255).toInt(),
      1,
    );
  }
}
