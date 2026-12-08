import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/voice_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/apple_emoji_text.dart';
import 'amayra_prompt.dart';
import 'voice_call_screen.dart';

class AiChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final String? imagePath;
  final bool isError;
  final bool isVoiceNote;
  final DateTime timestamp;

  AiChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.imagePath,
    this.isError = false,
    this.isVoiceNote = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'imagePath': imagePath,
        'isError': isError,
        'isVoiceNote': isVoiceNote,
        'timestamp': timestamp.toIso8601String(),
      };

  factory AiChatMessage.fromJson(Map<String, dynamic> json) => AiChatMessage(
        id: json['id'] ?? '',
        isUser: json['isUser'] ?? false,
        text: json['text'] ?? '',
        imagePath: json['imagePath'],
        isError: json['isError'] ?? false,
        isVoiceNote: json['isVoiceNote'] ?? false,
        timestamp: DateTime.tryParse(json['timestamp'] ?? '') ?? DateTime.now(),
      );
}

class AiChatSession {
  final String id;
  String title;
  String personaTitle;
  DateTime updatedAt;
  final List<AiChatMessage> messages;

  AiChatSession({
    required this.id,
    required this.title,
    required this.personaTitle,
    required this.updatedAt,
    required this.messages,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'personaTitle': personaTitle,
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory AiChatSession.fromJson(Map<String, dynamic> json) => AiChatSession(
        id: json['id'] ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: json['title'] ?? 'New Chat',
        personaTitle: json['personaTitle'] ?? 'Bestie Warm',
        updatedAt: DateTime.tryParse(json['updatedAt'] ?? '') ?? DateTime.now(),
        messages: (json['messages'] as List? ?? [])
            .map((e) => AiChatMessage.fromJson(e))
            .toList(),
      );
}

class AmayraAiScreen extends ConsumerStatefulWidget {
  const AmayraAiScreen({super.key});

  @override
  ConsumerState<AmayraAiScreen> createState() => _AmayraAiScreenState();
}

class _AmayraAiScreenState extends ConsumerState<AmayraAiScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  final List<AiChatSession> _sessions = [];
  String? _activeSessionId;
  bool _isStreaming = false;
  String? _selectedImagePath;
  String _loadedUserId = '';

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  AiChatSession? get _activeSession {
    if (_activeSessionId == null) return null;
    for (final s in _sessions) {
      if (s.id == _activeSessionId) return s;
    }
    return null;
  }

  List<AiChatMessage> get _messages => _activeSession?.messages ?? [];

  Future<void> _loadSessions(String userId) async {
    if (_loadedUserId == userId) return;
    _loadedUserId = userId;

    final prefs = await SharedPreferences.getInstance();
    final rawSessions = prefs.getString('ai_sessions_$userId');
    final loaded = <AiChatSession>[];

    if (rawSessions != null && rawSessions.isNotEmpty) {
      try {
        final list = jsonDecode(rawSessions) as List;
        loaded.addAll(list.map((e) => AiChatSession.fromJson(e)));
      } catch (_) {}
    }

    // Migrate legacy single-session history if present
    final legacyRaw = prefs.getString('ai_history_$userId');
    if (legacyRaw != null && legacyRaw.isNotEmpty && loaded.isEmpty) {
      try {
        final list = jsonDecode(legacyRaw) as List;
        final msgs = list.map((e) => AiChatMessage.fromJson(e)).toList();
        if (msgs.isNotEmpty) {
          final firstUser = msgs.firstWhere(
            (m) => m.isUser,
            orElse: () => msgs.first,
          );
          loaded.add(AiChatSession(
            id: 'legacy_$userId',
            title: _makeTitle(firstUser.text),
            personaTitle: 'Bestie Warm',
            updatedAt: msgs.last.timestamp,
            messages: msgs,
          ));
          await prefs.remove('ai_history_$userId');
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _sessions
        ..clear()
        ..addAll(loaded);
      _activeSessionId = _sessions.isNotEmpty ? _sessions.first.id : null;
    });
    if (loaded.isNotEmpty) {
      await _saveSessions(userId);
    }
  }

  String _makeTitle(String prompt) {
    final cleaned = prompt.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return 'Photo Chat';
    return cleaned.length > 38 ? '${cleaned.substring(0, 38)}...' : cleaned;
  }

  Future<void> _saveSessions(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_sessions.map((s) => s.toJson()).toList());
    await prefs.setString('ai_sessions_$userId', encoded);
  }

  void _startNewChat() {
    if (_isStreaming) return;
    setState(() {
      _activeSessionId = null;
      _selectedImagePath = null;
    });
  }

  Future<void> _deleteSession(String sessionId, String userId) async {
    setState(() {
      _sessions.removeWhere((s) => s.id == sessionId);
      if (_activeSessionId == sessionId) {
        _activeSessionId = _sessions.isNotEmpty ? _sessions.first.id : null;
      }
    });
    await _saveSessions(userId);
  }

  Future<void> _clearAllSessions(String userId) async {
    setState(() {
      _sessions.clear();
      _activeSessionId = null;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ai_sessions_$userId');
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 75);
    if (file != null) {
      setState(() => _selectedImagePath = file.path);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage([
    String? quickPrompt,
    bool replyAsVoiceNote = false,
  ]) async {
    final session = ref.read(userSessionProvider);
    final aiSettings = ref.read(aiSettingsProvider);
    final prompt = (quickPrompt ?? _inputController.text).trim();
    if (prompt.isEmpty && _selectedImagePath == null) return;
    if (_isStreaming || session == null) return;

    if (!aiSettings.hasGeminiKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Studio tab me jaakar Gemini API key set karo ya GitHub Secret add karo!'),
        ),
      );
      return;
    }

    final attachedImage = _selectedImagePath;
    _inputController.clear();

    if (prompt.isNotEmpty) {
      AmayraNotificationService.instance.checkAndDispatchMention(
        sender: session,
        promptText: prompt,
      );
    }

    // Create a new session if none active
    AiChatSession currentSession;
    if (_activeSession == null) {
      currentSession = AiChatSession(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: _makeTitle(prompt.isEmpty ? 'Photo Chat' : prompt),
        personaTitle: aiSettings.persona.title,
        updatedAt: DateTime.now(),
        messages: [],
      );
      _sessions.insert(0, currentSession);
      _activeSessionId = currentSession.id;
    } else {
      currentSession = _activeSession!;
      currentSession.updatedAt = DateTime.now();
      currentSession.personaTitle = aiSettings.persona.title;
    }

    setState(() {
      _selectedImagePath = null;
      _isStreaming = true;
      currentSession.messages.add(AiChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        isUser: true,
        text: prompt.isEmpty ? 'Ye photo dekho' : prompt,
        imagePath: attachedImage,
      ));
    });
    _scrollToBottom();

    final aiMsgId = '${DateTime.now().microsecondsSinceEpoch}_ai';
    setState(() {
      currentSession.messages.add(AiChatMessage(
        id: aiMsgId,
        isUser: false,
        text: '',
        isVoiceNote: replyAsVoiceNote,
      ));
    });

    try {
      final sysPrompt = AmayraPromptBuilder.buildSystemPrompt(
        userId: session.userId,
        displayName: session.displayName,
        persona: aiSettings.persona,
      );

      final model = GenerativeModel(
        model: aiSettings.modelId,
        apiKey: aiSettings.effectiveGeminiKey,
        systemInstruction: Content.system(sysPrompt),
      );

      final contents = <Content>[];
      final msgs = currentSession.messages;
      final historySlice = msgs.length > 22
          ? msgs.sublist(msgs.length - 22, msgs.length - 2)
          : msgs.sublist(0, msgs.length - 2);

      for (final msg in historySlice) {
        if (msg.isError || msg.text.trim().isEmpty) continue;
        if (msg.isUser) {
          contents.add(Content.text(msg.text));
        } else {
          contents.add(Content.model([TextPart(msg.text)]));
        }
      }

      final parts = <Part>[];
      if (prompt.isNotEmpty) {
        parts.add(TextPart(prompt));
      }
      if (attachedImage != null) {
        final file = File(attachedImage);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final lower = attachedImage.toLowerCase();
          final mime = lower.endsWith('.png')
              ? 'image/png'
              : lower.endsWith('.webp')
                  ? 'image/webp'
                  : 'image/jpeg';
          parts.add(DataPart(mime, bytes));
        }
      }
      contents.add(Content.multi(parts));

      final buffer = StringBuffer();
      await for (final chunk in model.generateContentStream(contents)) {
        final chunkText = chunk.text;
        if (chunkText != null && chunkText.isNotEmpty) {
          buffer.write(chunkText);
          if (!mounted) return;
          setState(() {
            final idx =
                currentSession.messages.indexWhere((m) => m.id == aiMsgId);
            if (idx != -1) {
              currentSession.messages[idx] = AiChatMessage(
                id: aiMsgId,
                isUser: false,
                text: buffer.toString(),
                isVoiceNote: replyAsVoiceNote,
              );
            }
          });
          _scrollToBottom();
        }
      }
      if (replyAsVoiceNote && buffer.isNotEmpty) {
        await AmayraVoiceService.instance.speak(buffer.toString());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final idx = currentSession.messages.indexWhere((m) => m.id == aiMsgId);
        if (idx != -1) {
          currentSession.messages[idx] = AiChatMessage(
            id: aiMsgId,
            isUser: false,
            text: 'Oops, network ya Gemini API me issue aaya: $e',
            isError: true,
          );
        }
      });
    } finally {
      if (mounted) {
        currentSession.updatedAt = DateTime.now();
        setState(() => _isStreaming = false);
        _saveSessions(session.userId);
      }
    }
  }

  void _openHistorySheet(String userId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PremiumHistorySheet(
        sessions: _sessions,
        activeSessionId: _activeSessionId,
        onSelect: (session) {
          setState(() => _activeSessionId = session.id);
          Navigator.pop(ctx);
          _scrollToBottom();
        },
        onDelete: (sessionId) => _deleteSession(sessionId, userId),
        onClearAll: () => _clearAllSessions(userId),
        onNewChat: () {
          _startNewChat();
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _openPersonaMenu() {
    final aiSettings = ref.read(aiSettingsProvider);
    final primary = Theme.of(context).colorScheme.primary;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'AMAYRA Vibe & Persona',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...AiPersonaMode.values.map((mode) {
              final selected = mode == aiSettings.persona;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  CupertinoIcons.sparkles,
                  color: selected ? primary : AppColors.textSecondary,
                  size: 20,
                ),
                title: Text(
                  mode.title,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? primary : AppColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  mode.subtitle,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
                trailing: selected
                    ? Icon(CupertinoIcons.checkmark_alt, color: primary)
                    : null,
                onTap: () {
                  ref.read(aiSettingsProvider.notifier).setPersona(mode);
                  Navigator.pop(ctx);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openVoiceOrbOverlay() {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (_, __, ___) => const VoiceCallScreen(),
      ),
    );
  }

  Future<void> _openMicModal() async {
    final result = await showModalBottomSheet<({String text, bool asVoiceNote})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _VoiceListenModal(),
    );
    if (result != null && result.text.trim().isNotEmpty) {
      await _sendMessage(result.text.trim(), result.asVoiceNote);
    }
  }

  List<String> _quickStarters(UserSession session) {
    if (session.isArya) {
      return [
        'Hii Amayra, kaise ho?',
        'NEET PW study motivation chahiye',
        'Aaj Aloo Paratha day hai kya?',
        'Amit aur meri love story sunao',
      ];
    }
    if (session.isAmit) {
      return [
        'Hey Amayra, Boss bol raha hu',
        'Arya ke liye koi cute line bolo',
        'Rahul ka kuch roast maaro',
        'Hamari 3 Nov wali yaad dilao',
      ];
    }
    if (session.isRahul) {
      return [
        'Amayra kaisi hai? Rahul here!',
        'Gujarat power plant me thak gaya',
        'Amit aur Arya ki masti batao',
      ];
    }
    return [
      'Hi Amayra! Kaun ho tum?',
      'Amit aur Arya ki story batao',
      'Koi funny roast sunao',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(userSessionProvider);
    final aiSettings = ref.watch(aiSettingsProvider);
    final primary = Theme.of(context).colorScheme.primary;

    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }
    _loadSessions(session.userId);

    return Column(
      children: [
        // Minimalist ChatGPT-style Floating Top Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left circular History / Menu pill
              GlassCard(
                onTap: () => _openHistorySheet(session.userId),
                borderRadius: 999,
                padding: const EdgeInsets.all(10),
                child: const Icon(
                  CupertinoIcons.line_horizontal_3_decrease,
                  size: 20,
                  color: AppColors.textPrimary,
                ),
              ),
              // Center subtle title + active persona
              Column(
                children: [
                  const Text(
                    'AMAYRA',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Text(
                    '${aiSettings.persona.title} • @${session.userId}',
                    style: TextStyle(
                      fontSize: 10,
                      color: primary.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              // Right combined Call + New Chat + More capsule pill
              GlassCard(
                borderRadius: 999,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: _openVoiceOrbOverlay,
                      borderRadius: BorderRadius.circular(999),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          CupertinoIcons.phone_fill,
                          size: 19,
                          color: primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    InkWell(
                      onTap: _startNewChat,
                      borderRadius: BorderRadius.circular(999),
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          CupertinoIcons.square_pencil,
                          size: 20,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    InkWell(
                      onTap: _openPersonaMenu,
                      borderRadius: BorderRadius.circular(999),
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          CupertinoIcons.ellipsis_vertical,
                          size: 19,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Conversational Feed
        Expanded(
          child: _messages.isEmpty
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const SizedBox(height: 16),
                      GlassCard(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            Icon(CupertinoIcons.sparkles,
                                size: 36, color: primary),
                            const SizedBox(height: 12),
                            Text(
                              session.isArya
                                  ? 'Hey Bebbe! Amayra Ready Hai'
                                  : session.isAmit
                                      ? 'Welcome Boss! Amayra Online'
                                      : 'Hey ${session.displayName}!',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              aiSettings.persona.subtitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: _quickStarters(session).map((q) {
                          return ActionChip(
                            avatar: Icon(CupertinoIcons.sparkles,
                                size: 14, color: primary),
                            label: Text(q, style: const TextStyle(fontSize: 12)),
                            backgroundColor: AppColors.slate,
                            side: const BorderSide(color: AppColors.glassBorder),
                            onPressed: () => _sendMessage(q),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    if (msg.isUser) {
                      return Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.78,
                          ),
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 11),
                          decoration: BoxDecoration(
                            color: AppColors.userBubble,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (msg.imagePath != null &&
                                  File(msg.imagePath!).existsSync())
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.file(
                                      File(msg.imagePath!),
                                      height: 160,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              AppleEmojiText(
                                msg.text,
                                style: const TextStyle(
                                  fontSize: 16.5,
                                  height: 1.45,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (msg.text.isEmpty && _isStreaming)
                            Row(
                              children: [
                                Icon(CupertinoIcons.sparkles,
                                        size: 17, color: primary)
                                    .animate(
                                        onPlay: (c) => c.repeat(reverse: true))
                                    .fade(begin: 0.3, end: 1.0),
                                const SizedBox(width: 8),
                                const Text(
                                  'Amayra is thinking...',
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            if (msg.isVoiceNote) ...[
                              GlassCard(
                                onTap: () =>
                                    AmayraVoiceService.instance.speak(msg.text),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                borderRadius: 18,
                                borderColor: primary.withValues(alpha: 0.45),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        CupertinoIcons.play_fill,
                                        size: 14,
                                        color: Colors.black,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Icon(
                                      CupertinoIcons.waveform,
                                      size: 20,
                                      color: AppColors.iceBlue,
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'AMAYRA Voice Note',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            AppleEmojiText(
                              msg.text,
                              style: const TextStyle(
                                fontSize: 16.5,
                                height: 1.55,
                                color: Color(0xFFF4F4F5),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                InkWell(
                                  onTap: () {
                                    Clipboard.setData(
                                        ClipboardData(text: msg.text));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text('Copied reply!')),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(5),
                                    child: Icon(
                                      CupertinoIcons.doc_on_doc,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                InkWell(
                                  onTap: () => ScaffoldMessenger.of(context)
                                      .showSnackBar(const SnackBar(
                                          content: Text('Liked reply!'))),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(5),
                                    child: Icon(
                                      CupertinoIcons.hand_thumbsup,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                InkWell(
                                  onTap: () => ScaffoldMessenger.of(context)
                                      .showSnackBar(const SnackBar(
                                          content: Text('Feedback noted!'))),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(5),
                                    child: Icon(
                                      CupertinoIcons.hand_thumbsdown,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                InkWell(
                                  onTap: () =>
                                      AmayraVoiceService.instance.speak(msg.text),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(5),
                                    child: Icon(
                                      CupertinoIcons.speaker_2,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                InkWell(
                                  onTap: _openPersonaMenu,
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(5),
                                    child: Icon(
                                      CupertinoIcons.ellipsis,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),

        // Image preview if selected
        if (_selectedImagePath != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    File(_selectedImagePath!),
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Image attached',
                    style:
                        TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
                IconButton(
                  icon: const Icon(CupertinoIcons.xmark, size: 18),
                  onPressed: () => setState(() => _selectedImagePath = null),
                ),
              ],
            ),
          ),

        // Floating ChatGPT-style Capsule Input Dock
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            borderRadius: 999,
            child: Row(
              children: [
                InkWell(
                  onTap: _pickImage,
                  borderRadius: BorderRadius.circular(999),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      CupertinoIcons.plus,
                      size: 22,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    minLines: 1,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 16),
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(
                      hintText: 'Reply to AMAYRA...',
                      hintStyle: TextStyle(
                        fontSize: 16,
                        color: AppColors.textSecondary,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _isStreaming
                      ? null
                      : () {
                          if (_inputController.text.trim().isNotEmpty ||
                              _selectedImagePath != null) {
                            _sendMessage();
                          } else {
                            _openMicModal();
                          }
                        },
                  icon: Icon(
                    _inputController.text.trim().isNotEmpty ||
                            _selectedImagePath != null
                        ? CupertinoIcons.arrow_up_circle_fill
                        : CupertinoIcons.mic,
                    size: 22,
                    color: _inputController.text.trim().isNotEmpty ||
                            _selectedImagePath != null
                        ? AppColors.royalBlue
                        : AppColors.textPrimary,
                  ),
                ),
                InkWell(
                  onTap: _openVoiceOrbOverlay,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.royalBlue,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.royalBlue.withValues(alpha: 0.45),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: const Icon(
                      CupertinoIcons.waveform,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

enum _HistorySort { recent, aToZ, zToA }

class _PremiumHistorySheet extends StatefulWidget {
  final List<AiChatSession> sessions;
  final String? activeSessionId;
  final ValueChanged<AiChatSession> onSelect;
  final Future<void> Function(String sessionId) onDelete;
  final Future<void> Function() onClearAll;
  final VoidCallback onNewChat;

  const _PremiumHistorySheet({
    required this.sessions,
    required this.activeSessionId,
    required this.onSelect,
    required this.onDelete,
    required this.onClearAll,
    required this.onNewChat,
  });

  @override
  State<_PremiumHistorySheet> createState() => _PremiumHistorySheetState();
}

class _PremiumHistorySheetState extends State<_PremiumHistorySheet> {
  final _searchCtrl = TextEditingController();
  _HistorySort _sort = _HistorySort.recent;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final query = _searchCtrl.text.trim().toLowerCase();

    final filtered = widget.sessions.where((s) {
      if (query.isEmpty) return true;
      if (s.title.toLowerCase().contains(query)) return true;
      return s.messages.any((m) => m.text.toLowerCase().contains(query));
    }).toList();

    switch (_sort) {
      case _HistorySort.recent:
        filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        break;
      case _HistorySort.aToZ:
        filtered.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case _HistorySort.zToA:
        filtered.sort(
            (a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()));
        break;
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.obsidian.withValues(alpha: 0.94),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 8),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.clock_fill,
                            color: primary, size: 20),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Chat History (A–Z)',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: widget.onNewChat,
                          icon: const Icon(CupertinoIcons.add, size: 16),
                          label: const Text('New'),
                        ),
                        if (widget.sessions.isNotEmpty)
                          IconButton(
                            tooltip: 'Delete All History',
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (dCtx) => AlertDialog(
                                  backgroundColor: AppColors.slate,
                                  title: const Text('Delete All History?'),
                                  content: const Text(
                                      'Saari purani chats permanently delete ho jayengi.'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dCtx, false),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFFF43F5E),
                                      ),
                                      onPressed: () =>
                                          Navigator.pop(dCtx, true),
                                      child: const Text('Delete All'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await widget.onClearAll();
                                if (mounted) setState(() {});
                              }
                            },
                            icon: const Icon(
                              CupertinoIcons.trash,
                              size: 19,
                              color: Color(0xFFF43F5E),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Search + Sort Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search chats, words or topics...',
                        prefixIcon: Icon(CupertinoIcons.search, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Recent',
                              style: TextStyle(fontSize: 11)),
                          selected: _sort == _HistorySort.recent,
                          onSelected: (_) =>
                              setState(() => _sort = _HistorySort.recent),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label:
                              const Text('A → Z', style: TextStyle(fontSize: 11)),
                          selected: _sort == _HistorySort.aToZ,
                          onSelected: (_) =>
                              setState(() => _sort = _HistorySort.aToZ),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label:
                              const Text('Z → A', style: TextStyle(fontSize: 11)),
                          selected: _sort == _HistorySort.zToA,
                          onSelected: (_) =>
                              setState(() => _sort = _HistorySort.zToA),
                        ),
                        const Spacer(),
                        Text(
                          '${filtered.length} chats',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // History List
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'Koi history nahi mili',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final s = filtered[i];
                              final isActive = s.id == widget.activeSessionId;
                              final lastMsg = s.messages.isNotEmpty
                                  ? s.messages.last.text
                                  : '';
                              return Dismissible(
                                key: ValueKey(s.id),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF43F5E)
                                        .withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Icon(
                                    CupertinoIcons.trash,
                                    color: Color(0xFFF43F5E),
                                  ),
                                ),
                                onDismissed: (_) async {
                                  await widget.onDelete(s.id);
                                  if (mounted) setState(() {});
                                },
                                child: GlassCard(
                                  onTap: () => widget.onSelect(s),
                                  borderColor: isActive
                                      ? primary.withValues(alpha: 0.6)
                                      : AppColors.glassBorder,
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: primary.withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          CupertinoIcons.chat_bubble_text,
                                          size: 18,
                                          color: primary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            AppleEmojiText(
                                              s.title,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (lastMsg.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                lastMsg,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 4),
                                            Text(
                                              '${s.personaTitle} • ${s.messages.length} msgs • ${DateFormat('d MMM, hh:mm a').format(s.updatedAt)}',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: primary.withValues(
                                                    alpha: 0.85),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          CupertinoIcons.trash,
                                          size: 17,
                                          color: AppColors.textSecondary,
                                        ),
                                        onPressed: () async {
                                          await widget.onDelete(s.id);
                                          if (mounted) setState(() {});
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _VoiceListenModal extends StatefulWidget {
  const _VoiceListenModal();

  @override
  State<_VoiceListenModal> createState() => _VoiceListenModalState();
}

class _VoiceListenModalState extends State<_VoiceListenModal> {
  final _textCtrl = TextEditingController();
  bool _listening = true;
  bool _micAvailable = true;
  String _locale = 'en_IN';

  @override
  void initState() {
    super.initState();
    _beginListen();
  }

  Future<void> _beginListen() async {
    final ok = await AmayraVoiceService.instance.initStt();
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _micAvailable = false;
        _listening = false;
      });
      return;
    }
    setState(() => _listening = true);
    await AmayraVoiceService.instance.startListening(
      localeId: _locale,
      onResult: (words) {
        if (mounted) {
          setState(() => _textCtrl.text = words);
        }
      },
    );
  }

  Future<void> _stopListen() async {
    await AmayraVoiceService.instance.stopListening();
    if (mounted) setState(() => _listening = false);
  }

  @override
  void dispose() {
    AmayraVoiceService.instance.stopListening();
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
            decoration: BoxDecoration(
              color: AppColors.obsidian.withValues(alpha: 0.95),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: AppColors.glassBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _listening ? 'Sun rahi hu... Bolo!' : 'Bola hua Text',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    ChoiceChip(
                      label: Text(_locale == 'en_IN' ? 'Hinglish' : 'Hindi',
                          style: const TextStyle(fontSize: 11)),
                      selected: true,
                      onSelected: (_) async {
                        await _stopListen();
                        setState(() {
                          _locale = _locale == 'en_IN' ? 'hi_IN' : 'en_IN';
                        });
                        await _beginListen();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (!_micAvailable)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Mic permission allow karo ya neeche type karo.',
                      style: TextStyle(color: Color(0xFFF43F5E), fontSize: 12),
                    ),
                  ),
                if (_listening)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: GestureDetector(
                      onTap: _stopListen,
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: primary.withValues(alpha: 0.2),
                          border: Border.all(color: primary, width: 2),
                        ),
                        child: Icon(
                          CupertinoIcons.mic_fill,
                          color: primary,
                          size: 32,
                        ),
                      )
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .scale(
                            begin: const Offset(0.95, 0.95),
                            end: const Offset(1.08, 1.08),
                            duration: 700.ms,
                          ),
                    ),
                  ),
                TextField(
                  controller: _textCtrl,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 15.5),
                  decoration: const InputDecoration(
                    hintText: 'Tum jo bologe wo yahan clearly dikhega...',
                  ),
                ),
                const SizedBox(height: 14),
                if (_listening)
                  ElevatedButton.icon(
                    onPressed: _stopListen,
                    icon: const Icon(CupertinoIcons.stop_fill, size: 16),
                    label: const Text('Stop Listening'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.slateLight,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                    ),
                  )
                else ...[
                  const Text(
                    'AMAYRA reply kaise de?',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.pop(
                            context,
                            (text: _textCtrl.text, asVoiceNote: false),
                          ),
                          icon: const Icon(CupertinoIcons.chat_bubble_text,
                              size: 17),
                          label: const Text('Text Reply'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: BorderSide(color: primary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.pop(
                            context,
                            (text: _textCtrl.text, asVoiceNote: true),
                          ),
                          icon: const Icon(CupertinoIcons.waveform, size: 17),
                          label: const Text('Voice Note'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.royalBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
