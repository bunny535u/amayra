import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/chat_models.dart';
import '../services/gemini_service.dart';
import '../services/storage_service.dart';
import 'settings_screen.dart';

class ChatScreen extends StatefulWidget {
  final StorageService storage;
  final ValueChanged<ThemeMode> onThemeChanged;

  const ChatScreen({
    super.key,
    required this.storage,
    required this.onThemeChanged,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _gemini = GeminiService();
  final _uuid = const Uuid();
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _picker = ImagePicker();

  List<ChatSession> _sessions = [];
  String? _activeSessionId;
  String? _pendingImagePath;
  bool _isGenerating = false;
  StreamSubscription<String>? _streamSub;

  @override
  void initState() {
    super.initState();
    _sessions = widget.storage.getSessions();
    if (_sessions.isNotEmpty) {
      _activeSessionId = _sessions.first.id;
    }
  }

  @override
  void dispose() {
    _streamSub?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ChatSession? get _activeSession {
    if (_activeSessionId == null) return null;
    try {
      return _sessions.firstWhere((s) => s.id == _activeSessionId);
    } catch (_) {
      return null;
    }
  }

  void _startNewChat() {
    HapticFeedback.lightImpact();
    setState(() {
      _activeSessionId = null;
      _pendingImagePath = null;
    });
  }

  Future<void> _deleteSession(String id) async {
    HapticFeedback.mediumImpact();
    setState(() {
      _sessions.removeWhere((s) => s.id == id);
      if (_activeSessionId == id) {
        _activeSessionId = _sessions.isNotEmpty ? _sessions.first.id : null;
      }
    });
    await widget.storage.saveSessions(_sessions);
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked != null) {
      HapticFeedback.selectionClick();
      setState(() => _pendingImagePath = picked.path);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage([String? overrideText]) async {
    final prompt = (overrideText ?? _textController.text).trim();
    final imagePath = _pendingImagePath;
    if ((prompt.isEmpty && imagePath == null) || _isGenerating) return;

    final apiKey = widget.storage.apiKey;
    if (apiKey.isEmpty) {
      _openSettings();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add your Gemini API key in Settings first.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HapticFeedback.lightImpact();
    _textController.clear();
    setState(() => _pendingImagePath = null);

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      text: prompt.isEmpty ? 'Analyze this image' : prompt,
      timestamp: DateTime.now(),
      imagePath: imagePath,
    );

    final modelMsgId = _uuid.v4();
    final modelMsg = ChatMessage(
      id: modelMsgId,
      role: MessageRole.model,
      text: '',
      timestamp: DateTime.now(),
    );

    ChatSession session;
    if (_activeSession == null) {
      final title = prompt.isNotEmpty
          ? (prompt.length > 36 ? '${prompt.substring(0, 36)}...' : prompt)
          : 'Image Chat';
      session = ChatSession(
        id: _uuid.v4(),
        title: title,
        updatedAt: DateTime.now(),
        messages: [userMsg, modelMsg],
      );
      setState(() {
        _sessions.insert(0, session);
        _activeSessionId = session.id;
        _isGenerating = true;
      });
    } else {
      session = _activeSession!;
      final updatedMessages = [...session.messages, userMsg, modelMsg];
      final updated = session.copyWith(
        updatedAt: DateTime.now(),
        messages: updatedMessages,
      );
      setState(() {
        final idx = _sessions.indexWhere((s) => s.id == session.id);
        _sessions[idx] = updated;
        _isGenerating = true;
      });
    }

    _scrollToBottom();

    final history = _activeSession!.messages
        .where((m) => m.id != userMsg.id && m.id != modelMsgId)
        .toList();

    final persona = AmayraPersona.byId(widget.storage.selectedPersona);
    final modelId = widget.storage.selectedModel;

    final buffer = StringBuffer();
    _streamSub = _gemini
        .streamResponse(
          apiKey: apiKey,
          modelId: modelId,
          systemPrompt: persona.systemPrompt,
          history: history,
          prompt: userMsg.text,
          imagePath: imagePath,
        )
        .listen(
      (chunk) {
        buffer.write(chunk);
        _updateModelMessage(modelMsgId, buffer.toString());
        _scrollToBottom();
      },
      onError: (err) {
        _updateModelMessage(
          modelMsgId,
          'Error: ${err.toString()}',
          isError: true,
        );
        setState(() => _isGenerating = false);
        widget.storage.saveSessions(_sessions);
      },
      onDone: () {
        if (buffer.isEmpty) {
          _updateModelMessage(
            modelMsgId,
            'No response received. Please check your API key or try again.',
            isError: true,
          );
        }
        setState(() => _isGenerating = false);
        widget.storage.saveSessions(_sessions);
      },
    );
  }

  void _stopGeneration() {
    HapticFeedback.mediumImpact();
    _streamSub?.cancel();
    setState(() => _isGenerating = false);
    widget.storage.saveSessions(_sessions);
  }

  void _updateModelMessage(String msgId, String text, {bool isError = false}) {
    final session = _activeSession;
    if (session == null) return;
    final idx = _sessions.indexWhere((s) => s.id == session.id);
    if (idx == -1) return;

    final msgs = [...session.messages];
    final mIdx = msgs.indexWhere((m) => m.id == msgId);
    if (mIdx == -1) return;

    msgs[mIdx] = msgs[mIdx].copyWith(text: text, isError: isError);
    setState(() {
      _sessions[idx] = session.copyWith(
        updatedAt: DateTime.now(),
        messages: msgs,
      );
    });
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          storage: widget.storage,
          onThemeChanged: widget.onThemeChanged,
          onSettingsUpdated: () => setState(() {}),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final activeModel = GeminiModelOption.byId(widget.storage.selectedModel);
    final messages = _activeSession?.messages ?? [];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const Text(
              'Amayra',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
            ),
            const SizedBox(width: 10),
            PopupMenuButton<String>(
              tooltip: 'Switch Gemini Model',
              onSelected: (id) async {
                HapticFeedback.selectionClick();
                await widget.storage.setSelectedModel(id);
                setState(() {});
              },
              itemBuilder: (_) => GeminiModelOption.all
                  .map(
                    (m) => PopupMenuItem(
                      value: m.id,
                      child: Row(
                        children: [
                          Icon(
                            m.id == activeModel.id
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            size: 18,
                            color: m.id == activeModel.id
                                ? cs.primary
                                : cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.label,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              Text(
                                m.id,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      activeModel.label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: cs.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: cs.onPrimaryContainer,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'New Chat',
            icon: const Icon(Icons.edit_square),
            onPressed: _startNewChat,
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _startNewChat();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('New Chat'),
                  ),
                ),
              ),
              const Divider(),
              Expanded(
                child: _sessions.isEmpty
                    ? Center(
                        child: Text(
                          'No chat history yet',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _sessions.length,
                        itemBuilder: (context, index) {
                          final s = _sessions[index];
                          final selected = s.id == _activeSessionId;
                          return ListTile(
                            selected: selected,
                            selectedTileColor:
                                cs.primaryContainer.withValues(alpha: 0.35),
                            title: Text(
                              s.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              DateFormat('MMM d, h:mm a').format(s.updatedAt),
                              style: theme.textTheme.bodySmall,
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, size: 19),
                              onPressed: () => _deleteSession(s.id),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              setState(() => _activeSessionId = s.id);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? _EmptyState(
                    hasApiKey: widget.storage.apiKey.isNotEmpty,
                    onOpenSettings: _openSettings,
                    onStarterTap: (prompt) => _sendMessage(prompt),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      return _MessageBubble(
                        message: messages[index],
                        isStreaming: _isGenerating &&
                            index == messages.length - 1 &&
                            messages[index].role == MessageRole.model,
                      );
                    },
                  ),
          ),
          if (_pendingImagePath != null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              alignment: Alignment.centerLeft,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(_pendingImagePath!),
                      height: 76,
                      width: 76,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: GestureDetector(
                      onTap: () => setState(() => _pendingImagePath = null),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.black87,
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(3),
                        child: const Icon(
                          Icons.close,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Attach Image',
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      onPressed: () => _pickImage(ImageSource.gallery),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Ask Amayra anything...',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 10,
                          ),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton.filled(
                      onPressed:
                          _isGenerating ? _stopGeneration : () => _sendMessage(),
                      icon: Icon(
                        _isGenerating
                            ? Icons.stop_rounded
                            : Icons.arrow_upward_rounded,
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
}

class _EmptyState extends StatelessWidget {
  final bool hasApiKey;
  final VoidCallback onOpenSettings;
  final ValueChanged<String> onStarterTap;

  const _EmptyState({
    required this.hasApiKey,
    required this.onOpenSettings,
    required this.onStarterTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    const starters = [
      'Explain quantum computing simply',
      'Write a Flutter clean architecture tip',
      'Help me plan my day productively',
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 40,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Hey, I\'m Amayra',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your fast, private Gemini-powered AI assistant.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 22),
            if (!hasApiKey)
              Card(
                elevation: 0,
                color: cs.errorContainer.withValues(alpha: 0.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Text(
                        'Gemini API Key Required',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Add your free Gemini API key in Settings to start chatting.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: onOpenSettings,
                        icon: const Icon(Icons.key_outlined, size: 18),
                        label: const Text('Add API Key'),
                      ),
                    ],
                  ),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: starters
                    .map(
                      (s) => ActionChip(
                        label: Text(s),
                        onPressed: () => onStarterTap(s),
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isStreaming;

  const _MessageBubble({
    required this.message,
    this.isStreaming = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isUser = message.role == MessageRole.user;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 14,
              backgroundColor: cs.primaryContainer,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: cs.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser
                    ? cs.primaryContainer
                    : message.isError
                        ? cs.errorContainer.withValues(alpha: 0.45)
                        : cs.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.imagePath != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        File(message.imagePath!),
                        height: 160,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (isUser)
                    SelectableText(
                      message.text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: cs.onPrimaryContainer,
                      ),
                    )
                  else if (message.text.isEmpty && isStreaming)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Thinking...',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  else
                    MarkdownBody(
                      data: message.text,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                        codeblockDecoration: BoxDecoration(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: cs.outlineVariant.withValues(alpha: 0.4),
                          ),
                        ),
                      ),
                    ),
                  if (!isUser && message.text.isNotEmpty && !isStreaming) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Clipboard.setData(ClipboardData(text: message.text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied to clipboard'),
                              duration: Duration(seconds: 1),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 15,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
