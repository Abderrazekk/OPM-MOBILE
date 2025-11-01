import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:flutter/animation.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:file_picker/file_picker.dart';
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
      final uri = Uri.parse('http://10.0.2.2:3000');
      socket = IO.io(
        uri.toString(),
        IO.OptionBuilder()
            .setTransports(['websocket'])
            .enableAutoConnect()
            .setExtraHeaders({'Authorization': 'Bearer $token'})
            .build(),
      );

      socket.onConnect((_) {
        socket.emit('register-user', userId);
        socket.emit('join-ticket', ticketId);
      });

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
      if (response.statusCode >= 200 && response.statusCode < 300) return;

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

// ====================== CLIENT SCREEN ======================
class SolutionChatScreen extends StatefulWidget {
  final String ticketId;

  const SolutionChatScreen({super.key, required this.ticketId});

  @override
  State<SolutionChatScreen> createState() => _SolutionChatScreenState();
}

class _SolutionChatScreenState extends State<SolutionChatScreen>
    with TickerProviderStateMixin {
  // Controllers and State
  final TextEditingController _chatController = TextEditingController();
  final List<ChatMessage> _chatMessages = [];
  final ScrollController _chatScrollController = ScrollController();
  late AnimationController _fabAnimationController;
  late ChatService _chatService;
  bool _isLoading = true;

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

    // Load initial data
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await _loadChatHistory();
    setState(() => _isLoading = false);
  }

  void _handleNewMessage(ChatMessage message) {
    if (!mounted) return;

    setState(() {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final isCurrentUser = message.senderId == auth.userId;

      final tempIndex = _chatMessages.indexWhere(
        (m) =>
            m.id.startsWith('temp-') &&
            m.text == message.text &&
            m.timestamp.difference(message.timestamp).inSeconds.abs() < 5,
      );

      if (tempIndex != -1) {
        _chatMessages[tempIndex] = ChatMessage(
          id: message.id,
          senderId: message.senderId,
          text: message.text,
          files: message.files,
          timestamp: message.timestamp,
          isUser: isCurrentUser,
        );
      } else {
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

    // Create temporary message for immediate UI update
    final tempMessage = ChatMessage(
      id: 'temp-${DateTime.now().millisecondsSinceEpoch}',
      senderId: Provider.of<AuthProvider>(context, listen: false).userId!,
      text: _chatController.text,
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
      message: tempMessage.text ?? '',
      files: files,
    );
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
        body:
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                  children: [Expanded(child: _buildChatSection(currentUserId))],
                ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text('Consultation'),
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

  Widget _buildChatSection(String currentUserId) {
    return Container(
      color: _colorScheme.surfaceContainerLowest,
      child: ListView.builder(
        controller: _chatScrollController,
        padding: const EdgeInsets.all(16),
        itemCount: _chatMessages.length,
        itemBuilder:
            (context, index) =>
                _buildChatBubble(_chatMessages[index], currentUserId),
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
                        if (file.url.startsWith('http')) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Image.network(
                              file.url,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          );
                        } else {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Image.file(
                              File(file.url),
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          );
                        }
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
                  'Consultation Help',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                const Text('• You are in consultant mode as an admin'),
                const Text('• You cannot chat with the user and technician'),
                const Text('• You cannot validate solutions'),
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
}
