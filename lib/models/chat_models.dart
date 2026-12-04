import 'dart:convert';

enum MessageRole { user, model }

class ChatMessage {
  final String id;
  final MessageRole role;
  final String text;
  final DateTime timestamp;
  final String? imagePath;
  final bool isError;

  ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.imagePath,
    this.isError = false,
  });

  ChatMessage copyWith({
    String? text,
    bool? isError,
  }) {
    return ChatMessage(
      id: id,
      role: role,
      text: text ?? this.text,
      timestamp: timestamp,
      imagePath: imagePath,
      isError: isError ?? this.isError,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'imagePath': imagePath,
        'isError': isError,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        role: MessageRole.values.firstWhere(
          (e) => e.name == json['role'],
          orElse: () => MessageRole.user,
        ),
        text: json['text'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
        imagePath: json['imagePath'] as String?,
        isError: json['isError'] as bool? ?? false,
      );
}

class ChatSession {
  final String id;
  final String title;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  ChatSession({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.messages,
  });

  ChatSession copyWith({
    String? title,
    DateTime? updatedAt,
    List<ChatMessage>? messages,
  }) {
    return ChatSession(
      id: id,
      title: title ?? this.title,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory ChatSession.fromJson(Map<String, dynamic> json) => ChatSession(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'New Chat',
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
        messages: (json['messages'] as List<dynamic>? ?? [])
            .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  static String encodeList(List<ChatSession> sessions) =>
      jsonEncode(sessions.map((s) => s.toJson()).toList());

  static List<ChatSession> decodeList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => ChatSession.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

class GeminiModelOption {
  final String id;
  final String label;
  final String subtitle;

  const GeminiModelOption({
    required this.id,
    required this.label,
    required this.subtitle,
  });

  static const List<GeminiModelOption> all = [
    GeminiModelOption(
      id: 'gemini-2.5-flash-lite',
      label: 'Fast',
      subtitle: 'Highest free limits & instant replies',
    ),
    GeminiModelOption(
      id: 'gemini-2.5-flash',
      label: 'Balanced',
      subtitle: 'Best for coding, writing & vision',
    ),
    GeminiModelOption(
      id: 'gemini-2.5-pro',
      label: 'Pro',
      subtitle: 'Deep reasoning & complex tasks',
    ),
  ];

  static GeminiModelOption byId(String id) {
    return all.firstWhere(
      (m) => m.id == id,
      orElse: () => all.first,
    );
  }
}

class AmayraPersona {
  final String id;
  final String name;
  final String description;
  final String systemPrompt;

  const AmayraPersona({
    required this.id,
    required this.name,
    required this.description,
    required this.systemPrompt,
  });

  static const List<AmayraPersona> all = [
    AmayraPersona(
      id: 'default',
      name: 'Amayra',
      description: 'Warm, intelligent & helpful everyday AI',
      systemPrompt:
          'You are Amayra, an intelligent, warm, and highly capable AI assistant. '
          'Provide clear, well-structured, and accurate answers. Use markdown formatting '
          'with clean code blocks when sharing code.',
    ),
    AmayraPersona(
      id: 'coder',
      name: 'Coding Expert',
      description: 'Focused on clean architecture & debugging',
      systemPrompt:
          'You are Amayra in Coding Expert mode. Give concise, production-ready code, '
          'highlight edge cases, and explain architectural trade-offs clearly.',
    ),
    AmayraPersona(
      id: 'concise',
      name: 'Concise',
      description: 'Short, direct answers with zero fluff',
      systemPrompt:
          'You are Amayra in Concise mode. Answer as briefly and directly as possible '
          'using bullet points where helpful.',
    ),
  ];

  static AmayraPersona byId(String id) {
    return all.firstWhere(
      (p) => p.id == id,
      orElse: () => all.first,
    );
  }
}
