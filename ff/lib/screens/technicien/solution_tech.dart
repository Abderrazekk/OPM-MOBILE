import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:flutter/animation.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../../providers/auth_provider.dart';

// ====================== MODELS ======================
class ChatMessage {
  final String id;
  final String senderId;
  final String? text;
  final List<ChatFile>? files;
  final DateTime timestamp;
  final bool isUser;

  ChatMessage({
    required this.id,
    required this.senderId,
    this.text,
    this.files,
    required this.timestamp,
    required this.isUser,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['_id'],
      senderId: json['sender']['_id'],
      text: json['message'],
      files:
          (json['listOfFiles'] as List?)
              ?.map(
                (file) => ChatFile(
                  id: file['_id'],
                  name: file['title'],
                  url: file['path'],
                ),
              )
              .toList(),
      timestamp: DateTime.parse(json['createdAt']),
      isUser: false,
    );
  }
}

class ChatFile {
  final String id;
  final String name;
  final String url;

  ChatFile({required this.id, required this.name, required this.url});
}

// ====================== SERVICES ======================
class ChatService {
  late IO.Socket socket;
  final String ticketId;
  final String userId;
  final String token;
  final Function(ChatMessage) onNewMessage;
  final Function(dynamic) onError;

  ChatService({
    required this.ticketId,
    required this.userId,
    required this.token,
    required this.onNewMessage,
    required this.onError,
  });

  void connect() {
    try {
      socket = IO.io(
        'http://10.0.2.2:3000',
        IO.OptionBuilder()
            .setTransports(['websocket'])
            .enableAutoConnect()
            .setExtraHeaders({'Authorization': 'Bearer $token'})
            .build(),
      );

      socket.onConnect((_) {
        socket.emit('register-user', userId);
        // Join the ticket-specific room
        socket.emit('join-ticket', ticketId);
      });

      // Listen to ticket-specific room
      socket.on('chat-$ticketId', (data) {
        final message = ChatMessage.fromJson(data);
        onNewMessage(message);
      });

      socket.onError((error) => onError(error));
      socket.onDisconnect((_) => onError('Disconnected from chat server'));
    } catch (e) {
      onError('Connection failed: $e');
    }
  }

  Future<void> sendMessage({
    required String message,
    List<PlatformFile>? files,
  }) async {
    try {
      final uri = Uri.parse(
        'http://10.0.2.2:3000/api/chat/sendMessageToChat/$ticketId',
      );

      final request =
          http.MultipartRequest('POST', uri)
            ..headers['Authorization'] = 'Bearer $token'
            ..fields['senderId'] = userId
            ..fields['message'] = message;

      if (files != null) {
        for (final file in files) {
          if (file.path != null) {
            request.files.add(
              await http.MultipartFile.fromPath(
                'files',
                file.path!,
                filename: file.name,
              ),
            );
          }
        }
      }

      final response = await request.send();

      // Check for 2xx status codes
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Success - no need to do anything as socket will handle
        return;
      }

      // Handle non-2xx responses
      final responseBody = await response.stream.bytesToString();
      throw Exception(
        'Failed to send message: ${response.statusCode} - $responseBody',
      );
    } catch (e) {
      onError('Failed to send message: $e');
    }
  }

  void dispose() {
    socket.disconnect();
    socket.clearListeners();
  }
}

// ====================== TECHNICIAN SCREEN ======================
class SolutionChatTechScreen extends StatefulWidget {
  final String ticketId;

  const SolutionChatTechScreen({super.key, required this.ticketId});

  @override
  State<SolutionChatTechScreen> createState() => _SolutionChatTechScreenState();
}

class _SolutionChatTechScreenState extends State<SolutionChatTechScreen>
    with TickerProviderStateMixin {
  // Controllers and State
  final TextEditingController _solutionController = TextEditingController();
  final TextEditingController _chatController = TextEditingController();
  final List<PlatformFile> _attachedFiles = [];
  final List<ChatMessage> _chatMessages = [];
  final ScrollController _chatScrollController = ScrollController();
  final _solutionFormKey = GlobalKey<FormState>();
  late AnimationController _fabAnimationController;
  late ChatService _chatService;
  bool _isSaving = false;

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

    final auth = Provider.of<AuthProvider>(context, listen: false);

    // Initialize chat service
    _chatService = ChatService(
      ticketId: widget.ticketId,
      userId: auth.userId!,
      token: auth.token!,
      onNewMessage: _handleNewMessage,
      onError: _handleChatError,
    )..connect();

    // Load initial chat history
    _loadChatHistory();
  }

  void _handleNewMessage(ChatMessage message) {
    if (!mounted) return;

    setState(() {
      // Set isUser based on current user
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final isCurrentUser = message.senderId == auth.userId;

      // Check if this is replacing a temporary message
      final tempIndex = _chatMessages.indexWhere(
        (m) =>
            m.id.startsWith('temp-') &&
            m.text == message.text &&
            m.timestamp.difference(message.timestamp).inSeconds.abs() < 5,
      );

      if (tempIndex != -1) {
        // Replace temporary message with real one
        _chatMessages[tempIndex] = ChatMessage(
          id: message.id,
          senderId: message.senderId,
          text: message.text,
          files: message.files,
          timestamp: message.timestamp,
          isUser: isCurrentUser,
        );
      } else {
        // Add new message if not replacing a temp
        _chatMessages.add(
          ChatMessage(
            id: message.id,
            senderId: message.senderId,
            text: message.text,
            files: message.files,
            timestamp: message.timestamp,
            isUser: isCurrentUser,
          ),
        );
      }
    });

    _chatScrollController.animateTo(
      _chatScrollController.position.maxScrollExtent,
      duration: _messageEnterDuration,
      curve: _messageEnterCurve,
    );
  }

  void _handleChatError(dynamic error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Chat error: $error')));
  }

  Future<void> _loadChatHistory() async {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final response = await http.get(
        Uri.parse(
          'http://10.0.2.2:3000/api/chat/getChatForTicket/${widget.ticketId}',
        ),
        headers: {'Authorization': 'Bearer ${auth.token}'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final messages =
            (data['messages'] as List)
                .map((msg) => ChatMessage.fromJson(msg))
                .toList();

        if (!mounted) return;
        setState(() {
          // Set isUser for each message
          _chatMessages.addAll(
            messages.map((msg) {
              return ChatMessage(
                id: msg.id,
                senderId: msg.senderId,
                text: msg.text,
                files: msg.files,
                timestamp: msg.timestamp,
                isUser: msg.senderId == auth.userId,
              );
            }),
          );
        });

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_chatScrollController.hasClients) {
            _chatScrollController.jumpTo(
              _chatScrollController.position.maxScrollExtent,
            );
          }
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to load chat: $e')));
    }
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

  Future<void> _sendMessage({XFile? image}) async {
    if (_chatController.text.isEmpty && image == null) return;

    // Handle image-only case
    final isImageOnly = _chatController.text.isEmpty && image != null;
    final messageText = isImageOnly ? "[Image]" : _chatController.text;

    // Create temporary message
    final tempMessage = ChatMessage(
      id: 'temp-${DateTime.now().millisecondsSinceEpoch}',
      senderId: Provider.of<AuthProvider>(context, listen: false).userId!,
      text: isImageOnly ? null : _chatController.text,
      files:
          image != null
              ? [ChatFile(id: 'temp', name: image.name, url: image.path)]
              : null,
      timestamp: DateTime.now(),
      isUser: true,
    );

    setState(() {
      _chatMessages.add(tempMessage);
      _chatController.clear();
    });

    _chatScrollController.animateTo(
      _chatScrollController.position.maxScrollExtent,
      duration: _messageEnterDuration,
      curve: _messageEnterCurve,
    );

    // Prepare files for upload
    List<PlatformFile> files = [];
    if (image != null) {
      files.add(
        PlatformFile(
          name: image.name,
          size: await image.length(),
          bytes: await image.readAsBytes(),
          path: image.path,
        ),
      );
    }

    // Send message to backend
    await _chatService.sendMessage(
      message: messageText, // Use modified message text
      files: files,
    );
  }

  Future<void> _submitSolution() async {
    if (!_solutionFormKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final token = auth.token;
      final technicianId = auth.userId;

      // Create multipart request
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('http://10.0.2.2:3000/api/ticket/saveSolution'),
      );

      // Add headers
      request.headers['Authorization'] = 'Bearer $token';

      // Add form fields
      request.fields['ticketId'] = widget.ticketId;
      request.fields['solution'] = _solutionController.text;
      request.fields['technician'] = technicianId!;

      // Add attached files
      for (final file in _attachedFiles) {
        if (file.path != null) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'files',
              file.path!,
              filename: file.name,
            ),
          );
        }
      }

      // Send request
      final response = await request.send();
      final respStr = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Solution saved successfully!')),
        );

        // Update UI state if needed
        setState(() {
          // Clear form after successful save
          _solutionController.clear();
          _attachedFiles.clear();
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save solution: $respStr')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
    } finally {
      setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _fabAnimationController.dispose();
    _chatService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final currentUserId = auth.userId!;

    return Theme(
      data: ThemeData.from(colorScheme: _colorScheme),
      child: Scaffold(
        appBar: _buildAppBar(),
        body: Column(
          children: [
            _buildSolutionSection(),
            _buildChatSection(currentUserId),
            _buildChatInput(),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text('Resolution Center'),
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
                validator:
                    (value) =>
                        value == null || value.isEmpty
                            ? 'Solution description is required'
                            : null,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isSaving ? null : _submitSolution,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon:
                          _isSaving
                              ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : const Icon(Icons.save_alt_outlined),
                      label:
                          _isSaving
                              ? const Text('Saving...')
                              : const Text('Save Solution'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.attach_file),
                      label: const Text('Upload Files'),
                      onPressed: _isSaving ? null : _pickFile,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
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
              onDeleted:
                  _isSaving
                      ? null
                      : () => setState(() => _attachedFiles.remove(file)),
              deleteIconColor: _colorScheme.error,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            );
          }).toList(),
    );
  }

  Widget _buildChatSection(String currentUserId) {
    return Expanded(
      child: Container(
        color: _colorScheme.surfaceContainerLowest,
        child: ListView.builder(
          controller: _chatScrollController,
          padding: const EdgeInsets.all(16),
          itemCount: _chatMessages.length,
          itemBuilder:
              (context, index) =>
                  _buildChatBubble(_chatMessages[index], currentUserId),
        ),
      ),
    );
  }

  Widget _buildChatBubble(ChatMessage message, String currentUserId) {
    final isCurrentUser = message.senderId == currentUserId;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment:
            isCurrentUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.8,
            ),
            child: Card(
              elevation: 0,
              color:
                  isCurrentUser
                      ? _colorScheme.primaryContainer
                      : _colorScheme.surfaceVariant,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message.files != null && message.files!.isNotEmpty)
                      ...message.files!.map((file) {
                        // Always use network image since files come from server
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Image.network(
                            file.url,
                            height: 180,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.broken_image,
                              ); // Fallback for errors
                            },
                          ),
                        );
                      }).toList(),
                    if (message.text != null && message.text!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        message.text!,
                        style: TextStyle(
                          color:
                              isCurrentUser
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
}
