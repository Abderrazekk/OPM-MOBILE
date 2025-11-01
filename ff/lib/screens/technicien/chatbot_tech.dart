import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'dart:convert';

class ChatTechScreen extends StatefulWidget {
  final String ticketId;
  final String userId;
  final String authToken;

  const ChatTechScreen({
    super.key,
    required this.ticketId,
    required this.userId,
    required this.authToken,
  });

  @override
  _ChatTechScreenState createState() => _ChatTechScreenState();
}

class _ChatTechScreenState extends State<ChatTechScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _messageController = TextEditingController();
  final List<ChatMessage> _messages = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadInitialMessage();
  }

  void _loadInitialMessage() {
    _messages.add(ChatMessage(
      id: 'init',
      sender: const User(id: 'bot', firstName: 'OPM Mobilebot'),
      message: 'Bonjour ! Comment puis-je vous aider aujourd\'hui ?',
      listOfFiles: [],
      createdAt: DateTime.now(),
    ));
  }

  void _sendMessage() async {
    if (_messageController.text.isEmpty) return;

    final newMessage = ChatMessage(
      id: DateTime.now().toString(),
      sender: User(id: widget.userId, firstName: 'Vous'),
      message: _messageController.text,
      listOfFiles: [],
      createdAt: DateTime.now(),
    );

    setState(() {
      _messages.add(newMessage);
      _messages.add(ChatMessage.loading());
    });

    _messageController.clear();
    _scrollToBottom();

    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/chat/ask'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.authToken}',
        },
        body: jsonEncode({
          'message': newMessage.message,
          'ticketId': widget.ticketId,
          'userId': widget.userId
        }),
      ).timeout(const Duration(seconds: 10));

      final responseBody = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        _updateChat(responseBody['response']);
      } else {
        _showError(responseBody['error'] ?? 'Unknown error');
      }
    } catch (e) {
      _showError('Erreur de connexion ou de traitement: $e');
    }
  }

  void _updateChat(String botResponse) {
    setState(() {
      _messages.removeLast();
      _messages.add(ChatMessage(
        id: DateTime.now().toString(),
        sender: const User(id: 'bot', firstName: 'OPM Mobilebot'),
        message: botResponse,
        listOfFiles: [],
        createdAt: DateTime.now(),
      ));
    });
    _scrollToBottom();
  }

  void _showError(String error) {
    setState(() {
      _messages.removeLast();
      _messages.add(ChatMessage(
        id: DateTime.now().toString(),
        sender: const User(id: 'bot', firstName: 'OPM Mobilebot'),
        message: error,
        listOfFiles: [],
        createdAt: DateTime.now(),
        isError: true,
      ));
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.deepPurple.shade800, Colors.indigo.shade900],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white24,
              child: const Icon(Icons.smart_toy, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('OPM Assistant',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: Colors.white,
                    )),
                Text('En ligne',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.8),
                    )),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {},
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.deepPurple.shade50,
              Colors.indigo.shade50
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  _buildChatBackground(),
                  ListView.builder(
                    controller: _scrollController,
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      return AnimatedChatBubble(
                        message: message,
                        isMe: message.sender.id == widget.userId,
                      );
                    },
                  ),
                ],
              ),
            ),
            _buildInputField(),
          ],
        ),
      ),
    );
  }

  Widget _buildChatBackground() {
    return Opacity(
      opacity: 0.05,
      child: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/bot_avatar.png'),
            repeat: ImageRepeat.repeat,
          ),
        ),
      ),
    );
  }

  Widget _buildInputField() {
  return Form(
    key: _formKey,
    child: Container(
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextFormField(
                controller: _messageController,
                decoration: InputDecoration(
                  hintText: 'Écrivez votre message...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.grey.shade400),
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                ),
                maxLines: 3,
                minLines: 1,
                style: TextStyle(color: Colors.grey.shade800),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return '';
                  }
                  return null;
                },
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade600, Colors.blue.shade400],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white),
              onPressed: () {
                if (_formKey.currentState!.validate()) {
                  _sendMessage();
                }
              },
            ),
          ),
        ],
      ),
    ),
  );
}
}

class AnimatedChatBubble extends StatefulWidget {
  final ChatMessage message;
  final bool isMe;

  const AnimatedChatBubble(
      {super.key, required this.message, required this.isMe});

  @override
  _AnimatedChatBubbleState createState() => _AnimatedChatBubbleState();
}

class _AnimatedChatBubbleState extends State<AnimatedChatBubble>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        child: Row(
          mainAxisAlignment:
              widget.isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!widget.isMe) _buildBotAvatar(),
            Flexible(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: widget.isMe
                      ? Colors.indigo.shade600
                      : Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: widget.isMe
                        ? const Radius.circular(20)
                        : const Radius.circular(4),
                    bottomRight: widget.isMe
                        ? const Radius.circular(4)
                        : const Radius.circular(20),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 8,
                      offset: Offset(0, 4),),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!widget.isMe) _buildSenderInfo(),
                    const SizedBox(height: 8),
                    Text(
                      widget.message.message,
                      style: TextStyle(
                        color: widget.isMe
                            ? Colors.white
                            : Colors.grey.shade800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildMessageFooter(),
                  ],
                ),
              ),
            ),
            if (widget.isMe) _buildUserAvatar(),
          ],
        ),
      ),
    );
  }

  Widget _buildBotAvatar() {
    return Container(
      width: 40,
      height: 40,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Colors.indigo.shade600, Colors.purple.shade600],
        ),
      ),
      child: const Icon(Icons.smart_toy, color: Colors.white),
    );
  }

  Widget _buildUserAvatar() {
    return Container(
      width: 40,
      height: 40,
      margin: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Colors.indigo.shade600, Colors.purple.shade600],
        ),
      ),
      child: const Icon(Icons.person, color: Colors.white),
    );
  }

  Widget _buildSenderInfo() {
    return Row(
      children: [
        Text(
          widget.message.sender.firstName,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.indigo.shade800,
            fontSize: 12,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.indigo.shade100,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            'AI Assistant',
            style: TextStyle(
              color: Colors.indigo.shade800,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMessageFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Icon(
          Icons.access_time,
          size: 12,
          color: widget.isMe ? Colors.white54 : Colors.grey.shade500,
        ),
        const SizedBox(width: 4),
        Text(
          DateFormat('HH:mm').format(widget.message.createdAt),
          style: TextStyle(
            fontSize: 12,
            color: widget.isMe ? Colors.white54 : Colors.grey.shade500,
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class AnimatedSendIcon extends StatefulWidget {
  const AnimatedSendIcon({super.key});

  @override
  _AnimatedSendIconState createState() => _AnimatedSendIconState();
}

class _AnimatedSendIconState extends State<AnimatedSendIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      child: ScaleTransition(
        scale: Tween(begin: 1.0, end: 0.8).animate(_controller),
        child: const Icon(Icons.send_rounded, color: Colors.white),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class ChatMessage {
  final String id;
  final User sender;
  final String message;
  final List<FileModel> listOfFiles;
  final DateTime createdAt;
  final bool isLoading;
  final bool isError;

  ChatMessage({
    required this.id,
    required this.sender,
    required this.message,
    required this.listOfFiles,
    required this.createdAt,
    this.isLoading = false,
    this.isError = false,
  });

  factory ChatMessage.loading() => ChatMessage(
        id: 'loading',
        sender: const User(id: 'bot', firstName: 'System'),
        message: 'Loading...',
        listOfFiles: [],
        createdAt: DateTime.now(),
        isLoading: true,
      );

  ChatMessage copyWith({
    bool? isLoading,
    bool? isError,
  }) =>
      ChatMessage(
        id: id,
        sender: sender,
        message: message,
        listOfFiles: listOfFiles,
        createdAt: createdAt,
        isLoading: isLoading ?? this.isLoading,
        isError: isError ?? this.isError,
      );
}

class User {
  final String id;
  final String firstName;
  final FileModel? image;

  const User({required this.id, required this.firstName, this.image});
}

class FileModel {
  final String id;
  final String title;
  final String path;

  const FileModel({
    required this.id,
    required this.title,
    required this.path,
  });
}