import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ff/providers/user_provider.dart';
import '../technicien/Dashboard.dart';
import '../technicien/calendar_tech.dart';
import '../technicien/profile_screen_tech.dart';
import '../technicien/knowledge_base_screen_tech.dart';
import 'package:ff/screens/technicien/ticket_list_tech.dart';

class AppNavigationDrawer extends StatelessWidget {
  final String currentRoute;

  const AppNavigationDrawer({super.key, required this.currentRoute});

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
                    const SizedBox(height: 40),
                    Row(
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
                          '${userProvider.userData.firstName ?? ''} ${userProvider.userData.lastName ?? ''}',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 4),
                          Text(
                          userProvider.userData.email ?? '',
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
            route: const DashboardScreen(),
            isActive: currentRoute == DashboardScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Ticket List',
            icon: Icons.folder,
            route: const TicketListScreen(),
            isActive: currentRoute == TicketListScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'calendar',
            icon: Icons.calendar_today,
            route: const CalendarTechScreen(),
            isActive: currentRoute == CalendarTechScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Knowledge Base',
            icon: Icons.library_books,
            route: const KnowledgeBaseTechScreen(),
            isActive: currentRoute == KnowledgeBaseTechScreen.routeName,
          ),
          _buildDrawerItem(
            context: context,
            title: 'Profile',
            icon: Icons.person,
            route: const ProfileTechScreen(),
            isActive: currentRoute == ProfileTechScreen.routeName,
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
