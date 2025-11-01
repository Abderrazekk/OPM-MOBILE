import 'package:flutter/material.dart';
import 'package:ff/providers/auth_provider.dart';
import 'package:ff/screens/widgets/app_navigation_drawer.dart';
import 'package:ff/screens/widgets/Headeradmin.dart';
import 'package:provider/provider.dart';

class ProfileScreen extends StatefulWidget {
  static const routeName = '/profile';

  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Static admin data controllers
  final TextEditingController _firstNameController = TextEditingController(text: 'Admin');
  final TextEditingController _lastNameController = TextEditingController(text: 'System');
  final TextEditingController _emailController = TextEditingController(text: 'admin@gmail.com');
  final TextEditingController _phoneController = TextEditingController(text: '21120000');

  @override
  void initState() {
    super.initState();
    // Initialize static data
    _firstNameController.text = 'Admin';
    _lastNameController.text = 'System';
    _emailController.text = 'admin@gmail.com';
    _phoneController.text = '21120000';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const Headeradmin(title: 'Profile', subtitle: 'OPM Management System'),
      drawer: AppNavigationAdmin(currentRoute: ProfileScreen.routeName),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildProfileHeader(),
            const SizedBox(height: 32),
            _buildSectionTitle('Profile Details'),
            _buildProfileForm(),
            const SizedBox(height: 24),
            _buildLogoutSection(context),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Column(
      children: [
        Container(
          width: 130,
          height: 130,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.blue.shade400,
              width: 3,
            ),
          ),
          child: const CircleAvatar(
            radius: 60,
            backgroundImage: AssetImage('assets/images/admin_avatar.png'),
          ),
        ),
        const SizedBox(height: 20),
        Column(
          children: [
            const Text(
              'Admin System',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'admin@gmail.com',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            Chip(
              backgroundColor: Colors.blue.shade50,
              label: Text(
                'ADMIN',
                style: TextStyle(
                  color: Colors.blue.shade800,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProfileForm() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildStaticField('First Name', _firstNameController, Icons.person_outline_rounded),
            const SizedBox(height: 16),
            _buildStaticField('Last Name', _lastNameController, Icons.person_outlined),
            const SizedBox(height: 16),
            _buildStaticField('Email', _emailController, Icons.email_outlined),
            const SizedBox(height: 16),
            _buildStaticField('Phone Number', _phoneController, Icons.phone_iphone_rounded),
          ],
        ),
      ),
    );
  }

  Widget _buildStaticField(String label, TextEditingController controller, IconData icon) {
    return TextFormField(
      controller: controller,
      enabled: false,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey.shade600),
        prefixIcon: Icon(icon, color: Colors.grey.shade600),
        border: UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.grey.shade200, width: 1.5),
        ),
        filled: true,
        fillColor: Colors.grey.shade50,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      ),
      style: TextStyle(fontSize: 15, color: Colors.grey.shade800),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutSection(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.logout_rounded, 
                size: 20, 
                color: Colors.red.shade600),
          ),
          title: Text('Logout',
              style: TextStyle(
                color: Colors.red.shade700,
                fontWeight: FontWeight.w600,
                fontSize: 15)),
          onTap: () => _showLogoutConfirmationDialog(context),
        ),
      ),
    );
  }

  void _showLogoutConfirmationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Center(child: Text('Confirm Logout')),
        content: const Text('Are you sure you want to log out?'),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context); // Close dialog
              await _performLogout(context);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  _buildSuccessSnackbar(),
                );
              }
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  SnackBar _buildSuccessSnackbar() {
    return SnackBar(
      content: const Text('Logout successfully'),
      backgroundColor: Colors.green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      margin: const EdgeInsets.all(20),
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> _performLogout(BuildContext context) async {
    await Provider.of<AuthProvider>(context, listen: false).logout();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(
        context, 
        '/login',
        (route) => false
      );
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
}