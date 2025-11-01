import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:flutter/animation.dart';

class ResolutionCenterScreen extends StatefulWidget {
  final String ticketId;

  const ResolutionCenterScreen({super.key, required this.ticketId});

  @override
  State<ResolutionCenterScreen> createState() => _ResolutionCenterScreenState();
}

class _ResolutionCenterScreenState extends State<ResolutionCenterScreen>
    with TickerProviderStateMixin {
  // Controllers and State
  final TextEditingController _solutionController = TextEditingController();
  final TextEditingController _chatController = TextEditingController();
  final List<PlatformFile> _attachedFiles = [];
  final List<ChatMessage> _chatMessages = [];
  final ScrollController _chatScrollController = ScrollController();
  final _solutionFormKey = GlobalKey<FormState>();
  late AnimationController _fabAnimationController;

  // Design Tokens
  final ColorScheme _colorScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF006A6A),
    brightness: Brightness.light,
  );

  // Animations
  final _messageEnterDuration = const Duration(milliseconds: 300);
  final _messageEnterCurve = Curves.easeOutCubic;

  @override
  void initState() {
    super.initState();
    _fabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.any,
      dialogTitle: 'Attach Files',
    );
    if (result != null) {
      setState(() => _attachedFiles.addAll(result.files));
    }
  }

  Future<void> _pickImage() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image != null) {
      _sendMessage(image: XFile(image.path));
    }
  }

  void _sendMessage({XFile? image}) {
    if (_chatController.text.isEmpty && image == null) return;

    setState(() {
      _chatMessages.add(
        ChatMessage(
          text: _chatController.text,
          imagePath: image?.path,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      );
      _chatController.clear();
    });

    _chatScrollController.animateTo(
      _chatScrollController.position.maxScrollExtent,
      duration: _messageEnterDuration,
      curve: _messageEnterCurve,
    );
  }

  void _submitSolution() {
    if (!_solutionFormKey.currentState!.validate()) return;

    // Visual feedback
    _fabAnimationController.forward().then(
      (_) => _fabAnimationController.reverse(),
    );

    // Handle submission
    print('Solution submitted: ${_solutionController.text}');
    print('Files: ${_attachedFiles.map((f) => f.name).toList()}');
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.from(colorScheme: _colorScheme),
      child: Scaffold(
        appBar: _buildAppBar(),
        body: Column(
          children: [
            _buildSolutionSection(),
            _buildChatSection(),
            _buildChatInput(),
          ],
        ),
        floatingActionButton: _buildSubmitFab(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text('Resolution Center • #${widget.ticketId}'),
      centerTitle: true,
      actions: [
        IconButton(
          icon: const Icon(Icons.info_outline),
          onPressed: () => _showHelpOverlay(),
          tooltip: 'Help',
        ),
      ],
    );
  }

  Widget _buildSolutionSection() {
    return Material(
      elevation: 2,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: _colorScheme.outlineVariant),
          ),
        ),
        child: Form(
          key: _solutionFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.rocket_launch_outlined),
                  const SizedBox(width: 12),
                  Text(
                    'Propose Solution',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _solutionController,
                decoration: InputDecoration(
                  hintText: 'Describe your solution...',
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
                maxLines: 4,
                validator: (value) => value!.isEmpty ? 'Required field' : null,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submitSolution,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Confirm Solution'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.attach_file),
                label: const Text('Upload Supporting Files'),
                onPressed: _pickFile,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _buildFileAttachments(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFileAttachments() {
    if (_attachedFiles.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children:
          _attachedFiles.map((file) {
            return InputChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_getFileIcon(file.extension), size: 18),
                  const SizedBox(width: 6),
                  Text(file.name, style: const TextStyle(fontSize: 13)),
                ],
              ),
              onDeleted: () => setState(() => _attachedFiles.remove(file)),
              deleteIconColor: _colorScheme.error,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            );
          }).toList(),
    );
  }

  Widget _buildChatSection() {
    return Expanded(
      child: Container(
        color: _colorScheme.surfaceContainerLowest,
        child: ListView.builder(
          controller: _chatScrollController,
          padding: const EdgeInsets.all(16),
          itemCount: _chatMessages.length,
          itemBuilder:
              (context, index) => _buildChatBubble(_chatMessages[index]),
        ),
      ),
    );
  }

  Widget _buildChatBubble(ChatMessage message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment:
            message.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.8,
            ),
            child: Card(
              elevation: 0,
              color:
                  message.isUser
                      ? _colorScheme.primaryContainer
                      : _colorScheme.surfaceVariant,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message.imagePath != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          File(message.imagePath!),
                          fit: BoxFit.cover,
                          height: 180,
                          width: double.infinity,
                        ),
                      ),
                    if (message.text.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        message.text,
                        style: TextStyle(
                          color:
                              message.isUser
                                  ? _colorScheme.onPrimaryContainer
                                  : _colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      DateFormat('HH:mm').format(message.timestamp),
                      style: TextStyle(
                        color: _colorScheme.outline,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatInput() {
    return Material(
      elevation: 4,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: _colorScheme.outlineVariant)),
        ),
        child: Row(
          children: [
            IconButton.filledTonal(
              icon: const Icon(Icons.add_photo_alternate_outlined),
              onPressed: _pickImage,
              tooltip: 'Attach Image',
            ),
            Expanded(
              child: TextField(
                controller: _chatController,
                decoration: InputDecoration(
                  hintText: 'Type your message...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              icon: const Icon(Icons.send),
              onPressed: () => _sendMessage(),
              style: IconButton.styleFrom(
                backgroundColor: _colorScheme.primary,
                foregroundColor: _colorScheme.onPrimary,
                shape: const CircleBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitFab() {
    return const SizedBox.shrink(); // Remove FAB since we have the confirm button
  }

  void _showHelpOverlay() {
    showModalBottomSheet(
      context: context,
      builder:
          (context) => Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Resolution Help',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                const Text('• Attach relevant screenshots and documents'),
                const Text('• Describe the solution clearly and concisely'),
                const Text('• Use the chat for follow-up discussions'),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Got It'),
                ),
              ],
            ),
          ),
    );
  }

  IconData _getFileIcon(String? extension) {
    const fileIcons = {
      'pdf': Icons.picture_as_pdf,
      'doc': Icons.description,
      'docx': Icons.description,
      'xls': Icons.table_chart,
      'xlsx': Icons.table_chart,
      'zip': Icons.archive,
      'png': Icons.image,
      'jpg': Icons.image,
      'jpeg': Icons.image,
    };
    return fileIcons[extension?.toLowerCase()] ?? Icons.insert_drive_file;
  }

  @override
  void dispose() {
    _fabAnimationController.dispose();
    super.dispose();
  }
}

class ChatMessage {
  final String text;
  final String? imagePath;
  final bool isUser;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    this.imagePath,
    required this.isUser,
    required this.timestamp,
  });
}
