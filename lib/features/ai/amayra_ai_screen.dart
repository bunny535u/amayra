import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import 'amayra_prompt.dart';

class AiChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final String? imagePath;
  final bool isError;
  final DateTime timestamp;

  AiChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.imagePath,
    this.isError = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'imagePath': imagePath,
        'isError': isError,
        'timestamp': timestamp.toIso8601String(),
      };

  factory AiChatMessage.fromJson(Map<String, dynamic> json) => AiChatMessage(
        id: json['id'] ?? '',
        isUser: json['isUser'] ?? false,
        text: json['text'] ?? '',
        imagePath: json['imagePath'],
        isError: json['isError'] ?? false,
        timestamp: DateTime.tryParse(json['timestamp'] ?? '') ?? DateTime.now(),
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
  final List<AiChatMessage> _messages = [];
  bool _isStreaming = false;
  String? _selectedImagePath;
  String _loadedUserId = '';

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory(String userId) async {
    if (_loadedUserId == userId) return;
    _loadedUserId = userId;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('ai_history_$userId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List;
        setState(() {
          _messages
            ..clear()
            ..addAll(list.map((e) => AiChatMessage.fromJson(e)));
        });
        return;
      } catch (_) {}
    }
    setState(() => _messages.clear());
  }

  Future<void> _saveHistory(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_messages.map((e) => e.toJson()).toList());
    await prefs.setString('ai_history_$userId', encoded);
  }

  Future<void> _clearHistory(String userId) async {
    setState(() => _messages.clear());
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ai_history_$userId');
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 75);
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

  Future<void> _sendMessage([String? quickPrompt]) async {
    final session = ref.read(userSessionProvider);
    final aiSettings = ref.read(aiSettingsProvider);
    final prompt = (quickPrompt ?? _inputController.text).trim();
    if (prompt.isEmpty && _selectedImagePath == null) return;
    if (_isStreaming || session == null) return;

    if (!aiSettings.hasGeminiKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Studio tab me jaakar Gemini API key set karo ya GitHub Secret add karo!'),
        ),
      );
      return;
    }

    final attachedImage = _selectedImagePath;
    _inputController.clear();
    setState(() {
      _selectedImagePath = null;
      _isStreaming = true;
      _messages.add(AiChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        isUser: true,
        text: prompt.isEmpty ? 'Ye photo dekho' : prompt,
        imagePath: attachedImage,
      ));
    });
    _scrollToBottom();

    final aiMsgId = '${DateTime.now().microsecondsSinceEpoch}_ai';
    setState(() {
      _messages.add(AiChatMessage(
        id: aiMsgId,
        isUser: false,
        text: '',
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
      final historySlice = _messages.length > 22
          ? _messages.sublist(_messages.length - 22, _messages.length - 2)
          : _messages.sublist(0, _messages.length - 2);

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
            final idx = _messages.indexWhere((m) => m.id == aiMsgId);
            if (idx != -1) {
              _messages[idx] = AiChatMessage(
                id: aiMsgId,
                isUser: false,
                text: buffer.toString(),
              );
            }
          });
          _scrollToBottom();
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == aiMsgId);
        if (idx != -1) {
          _messages[idx] = AiChatMessage(
            id: aiMsgId,
            isUser: false,
            text: 'Oops, network ya Gemini API me issue aaya: $e',
            isError: true,
          );
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isStreaming = false);
        _saveHistory(session.userId);
      }
    }
  }

  void _showThemePickerModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final currentTheme = ref.watch(themePresetProvider);
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AMAYRA Visual Themes',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              ...AmayraThemePreset.values.map((preset) {
                final active = preset == currentTheme;
                return ListTile(
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: preset.primary,
                  ),
                  title: Text(preset.label),
                  trailing: active
                      ? Icon(LucideIcons.check, color: preset.primary, size: 18)
                      : null,
                  onTap: () {
                    ref.read(themePresetProvider.notifier).setTheme(preset);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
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
    _loadHistory(session.userId);

    return Column(
      children: [
        // Top Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: primary.withValues(alpha: 0.35)),
                ),
                child: Icon(LucideIcons.sparkles, color: primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AMAYRA AI',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(
                      '@${session.userId} • ${session.roleTag}',
                      style: TextStyle(
                        fontSize: 11,
                        color: primary.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _showThemePickerModal,
                tooltip: 'Change Theme',
                icon: const Icon(LucideIcons.palette, size: 20),
              ),
              IconButton(
                onPressed: () => _clearHistory(session.userId),
                tooltip: 'Clear Chat',
                icon: const Icon(LucideIcons.trash2, size: 20),
              ),
            ],
          ),
        ),

        // AI Persona Theme Pills
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: AiPersonaMode.values.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final mode = AiPersonaMode.values[index];
              final selected = mode == aiSettings.persona;
              return ChoiceChip(
                label: Text(
                  mode.title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
                selected: selected,
                selectedColor: primary.withValues(alpha: 0.35),
                backgroundColor: AppColors.slate.withValues(alpha: 0.7),
                side: BorderSide(
                  color: selected ? primary : AppColors.glassBorder,
                ),
                onSelected: (_) =>
                    ref.read(aiSettingsProvider.notifier).setPersona(mode),
              );
            },
          ),
        ),
        const SizedBox(height: 8),

        // Chat Body
        Expanded(
          child: _messages.isEmpty
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      GlassCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(LucideIcons.bot, size: 36, color: primary),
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
                            if (!aiSettings.hasGeminiKey) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(LucideIcons.keyRound,
                                        size: 16, color: Color(0xFFFBBF24)),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Gemini API key missing hai. Studio tab me ya GitHub Secret me add karein.',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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
                            avatar: Icon(LucideIcons.sparkles,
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
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    return Align(
                      alignment: msg.isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.80,
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 5),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: msg.isUser
                              ? primary.withValues(alpha: 0.22)
                              : AppColors.slate.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(msg.isUser ? 18 : 4),
                            bottomRight: Radius.circular(msg.isUser ? 4 : 18),
                          ),
                          border: Border.all(
                            color: msg.isUser
                                ? primary.withValues(alpha: 0.45)
                                : AppColors.glassBorder,
                          ),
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
                            if (msg.text.isEmpty && _isStreaming)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: primary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Amayra likh rahi hai...',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              )
                            else
                              MarkdownBody(
                                data: msg.text,
                                styleSheet: MarkdownStyleSheet(
                                  p: const TextStyle(
                                    fontSize: 14,
                                    height: 1.45,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                          ],
                        ),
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
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Image attached',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 18),
                  onPressed: () => setState(() => _selectedImagePath = null),
                ),
              ],
            ),
          ),

        // Chat Input Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            borderRadius: 22,
            child: Row(
              children: [
                IconButton(
                  onPressed: _pickImage,
                  icon: const Icon(LucideIcons.image, size: 20),
                  color: AppColors.textSecondary,
                ),
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(
                      hintText: 'Amayra se kuch bhi pucho...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.symmetric(horizontal: 6),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _isStreaming ? null : () => _sendMessage(),
                  icon: Icon(
                    LucideIcons.send,
                    size: 20,
                    color: _isStreaming ? AppColors.textSecondary : primary,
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
