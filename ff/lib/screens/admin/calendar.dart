import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as path;
import 'package:intl/intl.dart';
import '../widgets/app_navigation_drawer.dart';
import '../widgets/Headeradmin.dart';

class CalendarScreen extends StatefulWidget {
  static const routeName = '/calendar';

  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _currentDate = DateTime.now();
  final TextEditingController _dateController = TextEditingController();
  int? _searchedDay;
  List<Map<String, dynamic>> _visits = [];
  bool _visitsLoading = true;
  Map<String, dynamic>? _selectedVisit;
  List<Map<String, dynamic>> _pendingVisits = [];
  List<Map<String, dynamic>> _inProgressVisits = [];
  List<Map<String, dynamic>> _doneVisits = [];

  @override
  void initState() {
    super.initState();
    _updateControllerDate();
    _fetchPreventiveVisits();
  }

  Future<void> _fetchPreventiveVisits() async {
    try {
      final response = await http.get(
        Uri.parse(
          'http://10.0.2.2:3000/api/vistepreventive/getlistvisiteprevForAdmin',
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _visits = List<Map<String, dynamic>>.from(data['rows']);

          // Categorize visits by status
          _pendingVisits =
              _visits
                  .where((v) => v['status'].toLowerCase() == 'pending')
                  .toList();
          _inProgressVisits =
              _visits
                  .where((v) => v['status'].toLowerCase() == 'in progress')
                  .toList();
          _doneVisits =
              _visits
                  .where((v) => v['status'].toLowerCase() == 'done')
                  .toList();

          _visitsLoading = false;
        });
      }
    } catch (e) {
      setState(() => _visitsLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading visits: ${e.toString()}')),
      );
    }
  }

  Future<void> _downloadAndSavePdf(String url) async {
    final dir = await getApplicationDocumentsDirectory();
    final savePath = '${dir.path}/${path.basename(url)}';

    await Dio().download(
      url,
      savePath,
      options: Options(
        receiveTimeout: Duration(milliseconds: 15000),
        sendTimeout: Duration(milliseconds: 15000),
      ),
    );

    await OpenFile.open(savePath);
  }

  List<Map<String, dynamic>> _getVisitsForDay(DateTime day) {
    return _visits.where((visit) {
      final start = DateTime.parse(visit['start']);
      final end = DateTime.parse(visit['end']);
      return day.isAfter(start.subtract(const Duration(days: 1))) &&
          day.isBefore(end.add(const Duration(days: 1)));
    }).toList();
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
    return Scaffold(
      appBar: const Headeradmin(
        title: 'Calendar',
        subtitle: 'OPM Management System',
      ),
      drawer: AppNavigationAdmin(currentRoute: CalendarScreen.routeName),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          children: [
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

  Widget _buildStatusIndicators() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStatusPill('Pending', Colors.orange, _pendingVisits.length),
          _buildStatusPill(
            'In Progress',
            Colors.blue,
            _inProgressVisits.length,
          ),
          _buildStatusPill('Done', Colors.green, _doneVisits.length),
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
      final isToday = _isToday(day);
      final isSearchedDay = _searchedDay != null && day == _searchedDay;
      final dayVisits = _getVisitsForDay(date);

      dayWidgets.add(
        Container(
          alignment: Alignment.center,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () {
                if (dayVisits.isNotEmpty) {
                  showVisitBottomSheet(
                    dayVisits.first,
                  ); // Replace setState with this
                }
              },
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
                  if (dayVisits.isNotEmpty) _buildVisitIndicator(dayVisits),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 1.1,
          ),
          itemCount: dayWidgets.length,
          itemBuilder: (context, index) => dayWidgets[index],
        ),
      ],
    );
  }

  void showVisitBottomSheet(Map<String, dynamic> visit) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) => FractionallySizedBox(
            heightFactor: 0.75,
            child: _buildVisitContent(visit),
          ),
    );
  }

  Widget _buildVisitIndicator(List<Map<String, dynamic>> visits) {
    // Get unique statuses for the day
    final statuses = visits.map((v) => v['status'].toLowerCase()).toSet();

    return Positioned(
      bottom: 4,
      left: 8,
      right: 8,
      child: Column(
        children:
            statuses.map((status) {
              final color = _getStatusColor(status);
              return Container(
                height: 3,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              );
            }).toList(),
      ),
    );
  }

  Widget _buildVisitContent(Map<String, dynamic> visit) {
    final statusColor = _getStatusColor(visit['status']);

    // Date formatting
    final visitStart = DateFormat('MMM dd, yyyy').format(DateTime.parse(visit['start']));
    final visitEnd = DateFormat('MMM dd, yyyy').format(DateTime.parse(visit['end']));
    final contractStart = DateFormat('MMM dd, yyyy').format(DateTime.parse(visit['contractStartDate']));
    final contractEnd = DateFormat('MMM dd, yyyy').format(DateTime.parse(visit['contractEndDate']));

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Draggable handle
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            height: 5,
            width: 60,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 25),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  statusColor.withOpacity(0.12),
                  statusColor.withOpacity(0.05),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(28),
                topRight: Radius.circular(28),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'Visit Title: ${visit['title']}'
                            .replaceAll(visit['siteName'], '')
                            .replaceAll(visit['address'], '')
                            .trim(),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                        ),
                        maxLines: 2,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withOpacity(0.15),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    visit['status'].toUpperCase(),
                    style: TextStyle(
                      color: statusColor.darker(0.2),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Content
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoSection(
                    icon: Icons.event_outlined,
                    title: 'Visit Dates',
                    content: '$visitStart - $visitEnd',
                  ),
                  const Divider(height: 32, thickness: 1),
                  _buildInfoSection(
                    icon: Icons.location_on_outlined,
                    title: 'Site Details',
                    content: '${visit['siteName']}\n${visit['address']}',
                  ),
                  const Divider(height: 32, thickness: 1),
                  _buildInfoSection(
                    icon: Icons.description_outlined,
                    title: 'Contract Details',
                    content:
                        'Type: ${visit['contractType']}\n'
                        'Nature: ${visit['contractNature']}\n'
                        'Dates: $contractStart - $contractEnd\n'
                        'SLA: ${visit['contractSLA']} hours',
                  ),
                  const Divider(height: 32, thickness: 1),
                  if (visit['technicians'] != null && visit['technicians'].isNotEmpty)
                    _buildTechniciansSection(visit['technicians'], statusColor),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 16, top: 8),
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.description_outlined, color: Colors.white),
                      label: const Text(
                        'Create Rapport',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 2,
                        shadowColor: Theme.of(context).primaryColor.withOpacity(0.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () async {
                        // Show loading indicator
                        showDialog(
                          context: context,
                          barrierDismissible: false,
                          builder: (context) => Center(
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 12,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 16),
                                  Text('Generating rapport...'),
                                ],
                              ),
                            ),
                          ),
                        );

                        try {
                          // Call your backend endpoint
                          final response = await http.post(
                            Uri.parse('http://10.0.2.2:3000/api/vistepreventive/createRapport'),
                            body: jsonEncode({
                              'visitId': visit['id'],
                              'tasks': 'Preventive maintenance tasks',
                              'followUp': 'Routine check completed',
                            }),
                            headers: {'Content-Type': 'application/json'},
                          );

                          Navigator.pop(context); // Dismiss loading

                          if (response.statusCode == 200) {
                            final data = jsonDecode(response.body);
                            await _downloadAndSavePdf(data['docurl']);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Rapport downloaded successfully!'),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                backgroundColor: Colors.green[700],
                              ),
                            );
                          }
                        } catch (e) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error: ${e.toString()}'),
                              behavior: SnackBarBehavior.floating,
                              backgroundColor: Colors.red[700],
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTechniciansSection(List<dynamic> technicians, Color statusColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.engineering_outlined, size: 24, color: Colors.grey[700]),
            const SizedBox(width: 16),
            Text(
              'Assigned Technicians',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: technicians.map<Widget>((tech) {
              final name = '${tech['firstName']} ${tech['lastName']}';
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: [
                    BoxShadow(
                      color: statusColor.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Chip(
                  avatar: CircleAvatar(
                    backgroundColor: statusColor.withOpacity(0.2),
                    child: Text(
                      name.substring(0, 1),
                      style: TextStyle(
                        color: statusColor.darker(0.2),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  label: Text(name),
                  backgroundColor: Colors.white,
                  side: BorderSide(color: statusColor.withOpacity(0.2), width: 1),
                  labelStyle: TextStyle(
                    color: Colors.grey[800],
                    fontWeight: FontWeight.w500,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  elevation: 0,
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection({
    required IconData icon,
    required String title,
    required String content,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 24, color: Colors.grey[600]),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  content,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.black87,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
