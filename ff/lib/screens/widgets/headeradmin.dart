import 'package:ff/providers/auth_provider.dart';
import 'package:ff/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ff/providers/theme_provider.dart';

class NotificationItem {
  final String ticketNumber;
  final String assignedTo;
  final DateTime timestamp;
  bool isRead;

  NotificationItem({
    required this.ticketNumber,
    required this.assignedTo,
    required this.timestamp,
    this.isRead = false,
  });
}

class Headeradmin extends StatefulWidget implements PreferredSizeWidget {
  final String title;
  final String subtitle;

  const Headeradmin({
    super.key,
    required this.title,
    this.subtitle = 'OPM Management System',
  });

  @override
  State<Headeradmin> createState() => _HeaderadminState();

  @override
  Size get preferredSize => const Size.fromHeight(70);
}

class _HeaderadminState extends State<Headeradmin> {

  List<dynamic> _notifications = []; // <-- Changer le type
  bool _isLoadingNotifications = false;
  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.userId == null) return;

    setState(() => _isLoadingNotifications = true);
    
    try {
      final notifications = await ApiService.getUserNotifications(authProvider.userId!);
      setState(() => _notifications = notifications);
    } catch (e) {
      print('Error loading notifications: $e');
    } finally {
      setState(() => _isLoadingNotifications = false);
    }
  }

  void _markAsRead(int index) async {
    final notification = _notifications[index];
    try {
      await ApiService.markNotificationAsRead(notification['_id']);
      setState(() {
        notification['read'] = true;
      });
    } catch (e) {
      print('Error marking notification as read: $e');
    }
  }

  void _clearAllNotifications() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    try {
      await ApiService.clearAllNotifications(authProvider.userId!);
      setState(() => _notifications.clear());
      Navigator.pop(context);
    } catch (e) {
      print('Error clearing notifications: $e');
    }
  }



  void _showNotificationsPanel(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            contentPadding: EdgeInsets.zero,
            insetPadding: const EdgeInsets.only(top: 70, right: 10),
            alignment: Alignment.topRight,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            content: Container(
              width: 350,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.8,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildNotificationsHeader(),
                    const Divider(height: 1),
                    _buildNotificationsList(),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  void _showProfilePanel(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            contentPadding: EdgeInsets.zero,
            insetPadding: const EdgeInsets.only(top: 70, right: 10),
            alignment: Alignment.topRight,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            content: Container(
              width: 300,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.4,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildProfileHeader(),
                    const Divider(height: 1),
                    _buildProfileOptions(context),
                  ],
                ),
              ),
            ),
          ),
    );
  }

 Widget _buildNotificationsHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(8),
                child: const Icon(
                  Icons.notifications,
                  color: Colors.blue,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Notifications',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Tooltip(
                message: 'Mark all as read',
                child: IconButton(
                  icon: const Icon(
                    Icons.done_all_rounded,
                    color: Colors.blueAccent,
                  ),
                  splashRadius: 22,
                  onPressed: _markAllAsRead,
                ),
              ),
              Tooltip(
                message: 'Clear all notifications',
                child: IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  splashRadius: 22,
                  onPressed: _clearAllNotifications,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _markAllAsRead() async {
    try {
      for (var notification in _notifications) {
        if (!(notification['read'] ?? false)) {
          await ApiService.markNotificationAsRead(notification['_id']);
          notification['read'] = true;
        }
      }
      setState(() {});
    } catch (e) {
      print('Error marking all notifications as read: $e');
    }
  }

  Widget _buildProfileHeader() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 24,
            backgroundImage: AssetImage('assets/images/admin_avatar.png'), // Static profile image
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'admin system', // Static first name and last name
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Text(
                'adminsystem@gmail.com', // Static email
                style: TextStyle(color: Colors.grey[600]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfileOptions(BuildContext context) {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: const Text("Profile"),
          onTap: () {
            // Redirection vers la page de profil
            Navigator.pushNamed(context, '/profile');
          },
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text("Logout"),
          onTap: () {
            // Redirection vers la page de connexion
            Navigator.pushReplacementNamed(context, '/login');
          },
        ),
      ],
    );
  }

  Widget _buildNotificationsList() {
    if (_isLoadingNotifications) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_notifications.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_off_outlined,
              size: 48,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 12),
            Text(
              'No notifications',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 400),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: _notifications.length,
        separatorBuilder:
            (context, index) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Divider(height: 1, color: Colors.grey[200]),
            ),
        itemBuilder: (context, index) {
          final notification = _notifications[index];
          final isRead = notification['read'] ?? false;
          final message = notification['message'] ?? '';
          final ticketNumber = notification['ticketId']?['number'] ?? '';
          final createdAt = DateTime.parse(notification['createdAt']);

          return Material(
            color:
                isRead
                    ? Colors.grey[50]
                    : Theme.of(context).colorScheme.primary.withOpacity(0.07),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _markAsRead(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(isRead ? 0.15 : 0.35),
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        Icons.assignment_outlined,
                        color: isRead ? Colors.grey : Colors.blue,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message,
                            style: TextStyle(
                              fontWeight:
                                  isRead ? FontWeight.normal : FontWeight.w600,
                              color: isRead ? Colors.grey[700] : Colors.black,
                              fontSize: 15,
                            ),
                          ),
                          if (ticketNumber.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'Ticket #$ticketNumber',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              _formatTime(createdAt),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isRead)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, top: 2),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            shape: BoxShape.circle,
                          ),
                        ),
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


  String _formatTime(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m ago';
    if (difference.inDays < 1) return '${difference.inHours}h ago';
    return '${difference.inDays}d ago';
  }



 @override
Widget build(BuildContext context) {
  final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
  final isDarkMode = Theme.of(context).brightness == Brightness.dark;
  final textColor = isDarkMode ? Colors.white : Colors.white;
  final iconColor = isDarkMode ? Colors.white : Colors.white;
  final notificationBadgeColor = isDarkMode ? Colors.red[700] : Colors.red;

  return AppBar(
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.title,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        Text(
          widget.subtitle,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: isDarkMode ? Colors.white70 : Colors.white,
          ),
        ),
      ],
    ),
    flexibleSpace: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDarkMode
              ? [
                  Colors.grey[900]!,
                  Colors.black,
                ]
              : [
                  Theme.of(context).primaryColor,
                  Theme.of(context).primaryColorDark,
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    ),
    backgroundColor: isDarkMode ? Colors.white : null,
    actions: [
      // Notifications Icon
Stack(
  children: [
    IconButton(
      icon: const Icon(Icons.notifications_outlined),
      color: iconColor,
      onPressed: () => _showNotificationsPanel(context),
    ),
    if (_notifications.any((n) => !n['read']))
      Positioned(
        right: 4,
        top: 4,
        child: Container(
          padding: const EdgeInsets.all(3),
          constraints: const BoxConstraints(
            minWidth: 16,
            minHeight: 16,
          ),
          decoration: BoxDecoration(
            color: notificationBadgeColor,
            shape: BoxShape.circle,
          ),
          child: Text(
            '${_notifications.where((n) => !n['read']).length}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
  ],
),
      const SizedBox(width: 8),
      
      // Theme Toggle Icon
      IconButton(
        icon: Icon(
          themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode,
          color: iconColor,
        ),
        onPressed: () {
          themeProvider.toggleTheme();
        },
      ),
      const SizedBox(width: 8),
      
      // Profile Icon
      IconButton(
        icon: const Icon(Icons.person_outline),
        color: iconColor,
        onPressed: () => _showProfilePanel(context),
      ),
      const SizedBox(width: 12),
    ],
  );
}
}
