import 'package:flutter/material.dart';
import '../admin/admin_Dashboard.dart';
import '../admin/client_folders.dart';
import '../admin/user_management.dart';
import '../admin/type_support.dart';
import '../admin/calendar.dart';
import '../admin/profile_screen.dart';
import '../admin/knowledge_base_screen.dart';

class AppNavigationAdmin extends StatelessWidget {
  final String currentRoute;

  // Static admin data
  static const String adminImage = 'assets/images/admin_avatar.png';
  static const String adminFirstName = 'admin';
  static const String adminLastName = 'system';
  static const String adminEmail = 'admin@gmail.com';

  const AppNavigationAdmin({super.key, required this.currentRoute});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).primaryColor,
                  Theme.of(context).primaryColorDark,
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundImage: AssetImage(adminImage),
                ),
                const SizedBox(height: 12),
                Text(
                  '$adminFirstName $adminLastName',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
                Text(
                  adminEmail,
                  style: const TextStyle(
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          _buildDrawerItem(
            context: context,
            title: 'Dashboard',
            icon: Icons.dashboard,
            route: const AdmidashboardScreen(),
            isActive: currentRoute == AdmidashboardScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'User Management',
            icon: Icons.people,
            route: const UserManagementScreen(),
            isActive: currentRoute == UserManagementScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Client Folders',
            icon: Icons.folder,
            route: const ClientFoldersScreen(),
            isActive: currentRoute == ClientFoldersScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Type Support',
            icon: Icons.support_agent,
            route: const TypeSupportScreen(),
            isActive: currentRoute == TypeSupportScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Calendar',
            icon: Icons.calendar_today,
            route: const CalendarScreen(),
            isActive: currentRoute == CalendarScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Knowledge Base',
            icon: Icons.library_books,
            route: const KnowledgeBaseScreen(),
            isActive: currentRoute == KnowledgeBaseScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Profile',
            icon: Icons.person,
            route: const ProfileScreen(),
            isActive: currentRoute == ProfileScreen.routeName,
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem({
    required BuildContext context,
    required String title,
    required IconData icon,
    Widget? route,
    bool isActive = false,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: isActive ? Theme.of(context).primaryColor : Colors.grey[700],
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isActive ? Theme.of(context).primaryColor : Colors.black87,
          fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      selected: isActive,
      selectedTileColor: Theme.of(context).primaryColor.withOpacity(0.1),
      onTap: () {
        if (route != null && !isActive) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => route),
          );
        }
      },
    );
  }
}
