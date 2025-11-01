import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/support_item.dart';
import '../../services/api_service.dart';
import '../widgets/app_navigation_drawer.dart';
import '../widgets/Headeradmin.dart';

class TypeSupportScreen extends StatefulWidget {
  static const routeName = '/type-support';
  const TypeSupportScreen({super.key});

  @override
  State<TypeSupportScreen> createState() => _TypeSupportScreenState();
}

class _TypeSupportScreenState extends State<TypeSupportScreen> {
  final TextEditingController _searchController = TextEditingController();
  final List<TypeSupport> _allSupports = [];
  List<TypeSupport> _filteredSupports = [];
  int _currentPage = 1;
  final int _itemsPerPage = 5;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _refreshData();
    _searchController.addListener(_filterSupports);
  }

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    try {
      final supports = await ApiService.getAllTypeSupports();
      setState(() {
        _allSupports
          ..clear()
          ..addAll(supports);
        _filteredSupports = List.from(_allSupports);
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load supports: ${e.toString()}')),
      );
    }
  }

  void _filterSupports() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredSupports =
          _allSupports
              .where(
                (s) =>
                    s.supportName.toLowerCase().contains(query) ||
                    (s.supportEmail ?? '').toLowerCase().contains(query),
              )
              .toList();
      _currentPage = 1;
    });
  }

  List<TypeSupport> _getPaginatedSupports() {
    final start = (_currentPage - 1) * _itemsPerPage;
    final end = (start + _itemsPerPage).clamp(0, _filteredSupports.length);
    return _filteredSupports.sublist(start, end);
  }

  void _deleteSupport(TypeSupport support) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Delete Support'),
            content: const Text('Are you sure you want to delete this item?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () async {
                  try {
                    await ApiService.deleteTypeSupport(support.id);
                    setState(() {
                      _allSupports.removeWhere((s) => s.id == support.id);
                      _filterSupports();
                    });
                    Navigator.pop(ctx);
                  } catch (e) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Delete failed: ${e.toString()}')),
                    );
                  }
                },
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );
  }

  void _editSupport(TypeSupport support) {
    showDialog(
      context: context,
      builder:
          (ctx) => EditSupportDialog(
            originalSupport: support,
            onSave: (editedSupport) async {
              try {
                await ApiService.updateTypeSupport(
                  id: editedSupport.id,
                  supportName: editedSupport.supportName,
                  supportEmail: editedSupport.supportEmail!,
                  logoFile: editedSupport.logoFile,
                );
                setState(() {
                  final idx = _allSupports.indexWhere(
                    (s) => s.id == editedSupport.id,
                  );
                  if (idx != -1) {
                    _allSupports[idx] = editedSupport;
                    _filterSupports();
                  }
                });
                Navigator.pop(ctx);
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Update failed: ${e.toString()}')),
                );
              }
            },
          ),
    );
  }

  void _showAddSupportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (ctx) => AddSupportDialog(
            onSave: (newSupport) async {
              setState(() => _isLoading = true);
              try {
                final created = await ApiService.createTypeSupport(
                  supportName: newSupport.supportName,
                  supportEmail: newSupport.supportEmail!,
                  logoFile: newSupport.logoFile!,
                );
                setState(() {
                  _allSupports.insert(0, created);
                  _filterSupports();
                  _isLoading = false;
                });
                Navigator.pop(ctx);
              } catch (e) {
                setState(() => _isLoading = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Create failed: ${e.toString()}')),
                );
              }
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final totalPages = (_filteredSupports.length / _itemsPerPage).ceil().clamp(
      1,
      999,
    );

    return Scaffold(
      appBar: const Headeradmin(
        title: 'Type Support',
        subtitle: 'OPM Management System',
      ),
      drawer: AppNavigationAdmin(currentRoute: TypeSupportScreen.routeName),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddSupportDialog(context),
        child: const Icon(Icons.add_rounded),
        backgroundColor: Colors.blue,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 2,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        color: colors.secondary,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            children: [
              _buildSearchBar(theme),
              const SizedBox(height: 20),
              _buildSupportCount(theme), // Added this line
              const SizedBox(height: 12),
              Expanded(
                child:
                    _isLoading
                        ? _buildShimmerLoading()
                        : _filteredSupports.isEmpty
                        ? _buildEmptyState(theme)
                        : ListView.separated(
                          itemCount: _getPaginatedSupports().length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 12),
                          itemBuilder:
                              (ctx, i) => _buildSupportCard(
                                _getPaginatedSupports()[i],
                                theme,
                              ),
                        ),
              ),
              _buildPaginationControls(theme, totalPages),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSupportCount(ThemeData theme) {
    final count = _allSupports.length;
    String label;
    if (count == 1) {
      label = 'only';
    } else if (count > 1) {
      label = 'founded';
    } else {
      label = '';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Text(
            '$count',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          if (label.isNotEmpty) ...[
            const SizedBox(width: 4),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchBar(ThemeData theme) {
    return TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: 'Search support types...',
        prefixIcon: Icon(Icons.search_rounded, color: theme.hintColor),
        filled: true,
        fillColor: theme.cardColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
        ),
      ),
    );
  }

  Widget _buildSupportCard(TypeSupport support, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.07),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: theme.dividerColor.withOpacity(0.08),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => _launchEmail(support.supportEmail!),
          splashColor: theme.colorScheme.primary.withOpacity(0.08),
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Row(
              children: [
                _buildLogo(support, theme),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        support.supportName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface,
                          letterSpacing: 0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.email_rounded, size: 16, color: Colors.black),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              support.supportEmail ?? '',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface.withOpacity(0.7),
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _buildActionButtons(support, theme),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo(TypeSupport support, ThemeData theme) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child:
            support.logoUrl != null
                ? Image.network(
                  support.logoUrl!,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (_, __, ___) => Icon(
                        Icons.support_agent_rounded,
                        color: theme.colorScheme.primary,
                        size: 32,
                      ),
                )
                : Icon(
                  Icons.support_agent_rounded,
                  color: theme.colorScheme.primary,
                  size: 32,
                ),
      ),
    );
  }

  Widget _buildActionButtons(TypeSupport support, ThemeData theme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          icon: const Icon(Icons.edit_rounded),
          color: Colors.blue,
          onPressed: () => _editSupport(support),
          style: IconButton.styleFrom(
            backgroundColor: Colors.grey.withOpacity(0.1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          icon: const Icon(Icons.delete_rounded),
          color: theme.colorScheme.error,
          onPressed: () => _deleteSupport(support),
          style: IconButton.styleFrom(
            backgroundColor: theme.colorScheme.error.withOpacity(0.1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaginationControls(ThemeData theme, int totalPages) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed:
                _currentPage > 1 ? () => setState(() => _currentPage--) : null,
            style: IconButton.styleFrom(
              backgroundColor: theme.colorScheme.surfaceVariant,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              '$_currentPage / $totalPages',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.8),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed:
                _currentPage < totalPages
                    ? () => setState(() => _currentPage++)
                    : null,
            style: IconButton.styleFrom(
              backgroundColor: theme.colorScheme.surfaceVariant,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      itemCount: 5,
      itemBuilder:
          (_, __) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              height: 88,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(20),
              ),
              margin: const EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.support_agent_rounded,
            size: 64,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'No supports found',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _showAddSupportDialog(context),
            child: const Text('Add New Support'),
          ),
        ],
      ),
    );
  }

  Future<void> _launchEmail(String email) async {
    final uri = Uri.parse('mailto:$email');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }
}

class EditSupportDialog extends StatefulWidget {
  final TypeSupport originalSupport;
  final Function(TypeSupport) onSave;
  const EditSupportDialog({
    super.key,
    required this.originalSupport,
    required this.onSave,
  });

  @override
  State<EditSupportDialog> createState() => _EditSupportDialogState();
}

class _EditSupportDialogState extends State<EditSupportDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  XFile? _newLogoFile;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.originalSupport.supportName,
    );
    _emailController = TextEditingController(
      text: widget.originalSupport.supportEmail,
    );
  }

  Future<void> _pickNewImage() async {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery);
    setState(() => _newLogoFile = image);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Edit Support',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Support Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _emailController,
              decoration: InputDecoration(
                labelText: 'Email Address',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _pickNewImage,
              icon: const Icon(Icons.image_rounded),
              label: const Text('Change Logo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.surfaceVariant,
                foregroundColor: theme.colorScheme.onSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            if (_newLogoFile != null || widget.originalSupport.logoUrl != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: CircleAvatar(
                  radius: 40,
                  backgroundColor: theme.colorScheme.surfaceVariant,
                  backgroundImage:
                      _newLogoFile != null
                          ? FileImage(File(_newLogoFile!.path))
                          : widget.originalSupport.logoUrl != null
                          ? NetworkImage(widget.originalSupport.logoUrl!)
                          : null,
                  child:
                      _newLogoFile == null &&
                              widget.originalSupport.logoUrl == null
                          ? Icon(
                            Icons.business_rounded,
                            size: 32,
                            color: theme.colorScheme.onSurface,
                          )
                          : null,
                ),
              ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () {
                    final updated = TypeSupport(
                      id: widget.originalSupport.id,
                      supportName: _nameController.text,
                      supportEmail: _emailController.text,
                      logoUrl: widget.originalSupport.logoUrl,
                      logoFile: _newLogoFile,
                    );
                    widget.onSave(updated);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: theme.colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Save Changes'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AddSupportDialog extends StatefulWidget {
  final Function(TypeSupport) onSave;
  const AddSupportDialog({super.key, required this.onSave});

  @override
  State<AddSupportDialog> createState() => _AddSupportDialogState();
}

class _AddSupportDialogState extends State<AddSupportDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  XFile? _logoFile;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    setState(() => _logoFile = image);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Add New Support',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Support Name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email Address',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.image_rounded),
                label: const Text('Upload Logo'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.surfaceVariant,
                  foregroundColor: theme.colorScheme.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              if (_logoFile != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: CircleAvatar(
                    radius: 40,
                    backgroundColor: theme.colorScheme.surfaceVariant,
                    backgroundImage: FileImage(File(_logoFile!.path)),
                  ),
                ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        if (_logoFile == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Logo is required')),
                          );
                          return;
                        }
                        final newSupport = TypeSupport(
                          id: '',
                          supportName: _nameController.text,
                          supportEmail: _emailController.text,
                          logoFile: _logoFile,
                        );
                        widget.onSave(newSupport);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: theme.colorScheme.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text('Add Support'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
