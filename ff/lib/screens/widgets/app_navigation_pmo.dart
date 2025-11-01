import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ff/providers/user_provider.dart';
import '../pmo/pmo_Dashboard.dart';
import '../pmo/client_folders.dart';
import '../pmo/type_support.dart';
import '../pmo/calendar_pmo.dart';
import '../pmo/profile_screen_pmo.dart';

class AppNavigationPmo extends StatelessWidget {
  final String currentRoute;

  const AppNavigationPmo({super.key, required this.currentRoute});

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
            child: Consumer<UserProvider>(
              builder: (context, userProvider, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.white,
                      child: Icon(
                        Icons.person,
                        size: 36,
                        color: Theme.of(context).primaryColor,
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${userProvider.userData.firstName} ${userProvider.userData.lastName}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 4),
                          Text(
                            userProvider.userData.email,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          _buildDrawerItem(
            context: context,
            title: 'Dashboard',
            icon: Icons.dashboard,
            route: const pmoDashboardScreen(),
            isActive: currentRoute == pmoDashboardScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Client Folders',
            icon: Icons.folder,
            route: const ClientFoldersPmoScreen(),
            isActive: currentRoute == ClientFoldersPmoScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Type Support',
            icon: Icons.support_agent,
            route: const TypeSupportPmoScreen(),
            isActive: currentRoute == TypeSupportPmoScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Calendar',
            icon: Icons.calendar_today,
            route: const CalendarPmoScreen(),
            isActive: currentRoute == CalendarPmoScreen.routeName,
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
