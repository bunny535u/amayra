import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/chat_models.dart';

class GeminiService {
  Stream<String> streamResponse({
    required String apiKey,
    required String modelId,
    required String systemPrompt,
    required List<ChatMessage> history,
    required String prompt,
    String? imagePath,
  }) async* {
    final model = GenerativeModel(
      model: modelId,
      apiKey: apiKey,
      systemInstruction: Content.system(systemPrompt),
    );

    final contents = <Content>[];
    for (final msg in history) {
      if (msg.isError || msg.text.trim().isEmpty) continue;
      if (msg.role == MessageRole.user) {
        contents.add(Content.text(msg.text));
      } else {
        contents.add(Content.model([TextPart(msg.text)]));
      }
    }

    final parts = <Part>[];
    if (prompt.trim().isNotEmpty) {
      parts.add(TextPart(prompt.trim()));
    }
    if (imagePath != null) {
      final file = File(imagePath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        final ext = imagePath.toLowerCase();
        final mime = ext.endsWith('.png')
            ? 'image/png'
            : ext.endsWith('.webp')
                ? 'image/webp'
                : 'image/jpeg';
        parts.add(DataPart(mime, bytes));
      }
    }

    if (parts.isEmpty) {
      parts.add(TextPart('Hello'));
    }

    contents.add(Content.multi(parts));

    final stream = model.generateContentStream(contents);
    await for (final chunk in stream) {
      final text = chunk.text;
      if (text != null && text.isNotEmpty) {
        yield text;
      }
    }
  }
}
