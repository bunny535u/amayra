import 'dart:math';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../providers/app_providers.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';
import 'apple_emoji_text.dart';

class AmitBhonduOverlay extends ConsumerStatefulWidget {
  const AmitBhonduOverlay({super.key});

  @override
  ConsumerState<AmitBhonduOverlay> createState() => _AmitBhonduOverlayState();
}

class _AmitBhonduOverlayState extends ConsumerState<AmitBhonduOverlay> {
  Offset _pos = const Offset(18, 130);
  final _rng = Random();

  static const List<String> _careLines = [
    'Pani pee lo Bebbe! Hydration zaroori hai 💧',
    'Thoda break lelo, aankhon ko rest do ✨',
    'NEET zaroor crack hoga, bas consistency rakho 📚',
    'Amit tumhe bahut miss kar raha hai 💕',
  ];

  void _openHelperSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AmitBhonduSheet(
        careLine: _careLines[_rng.nextInt(_careLines.length)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final primary = Theme.of(context).colorScheme.primary;

    return Positioned(
      left: _pos.dx.clamp(8.0, size.width - 68),
      top: _pos.dy.clamp(60.0, size.height - 150),
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _pos = Offset(
              (_pos.dx + details.delta.dx).clamp(8.0, size.width - 68),
              (_pos.dy + details.delta.dy).clamp(60.0, size.height - 150),
            );
          });
        },
        onTap: _openHelperSheet,
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                primary,
                AppColors.royalBlue,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.45),
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
            border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _eye(),
                  const SizedBox(width: 8),
                  _eye(),
                ],
              ),
              const SizedBox(height: 4),
              Container(
                width: 14,
                height: 6,
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Colors.white, width: 2),
                  ),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(10),
                    bottomRight: Radius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        )
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveY(begin: -2, end: 2, duration: 1400.ms),
      ),
    );
  }

  Widget _eye() => Container(
        width: 7,
        height: 7,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
      );
}

class _AmitBhonduSheet extends ConsumerStatefulWidget {
  final String careLine;
  const _AmitBhonduSheet({required this.careLine});

  @override
  ConsumerState<_AmitBhonduSheet> createState() => _AmitBhonduSheetState();
}

class _AmitBhonduSheetState extends ConsumerState<_AmitBhonduSheet> {
  final _inputCtrl = TextEditingController();
  String _mode = 'translate'; // 'translate', 'explain', 'reply'
  String _result = '';
  bool _loading = false;
  bool _listening = false;

  @override
  void dispose() {
    AmayraVoiceService.instance.stopListening();
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceAsk() async {
    if (_listening) {
      await AmayraVoiceService.instance.stopListening();
      setState(() => _listening = false);
      if (_inputCtrl.text.trim().isNotEmpty) {
        await _runHelper(speakResult: true);
      }
    } else {
      final ok = await AmayraVoiceService.instance.initStt();
      if (!ok) return;
      setState(() => _listening = true);
      await AmayraVoiceService.instance.startListening(
        localeId: 'en_IN',
        onResult: (words) {
          if (mounted) setState(() => _inputCtrl.text = words);
        },
      );
    }
  }

  Future<void> _runHelper({bool speakResult = false}) async {
    final text = _inputCtrl.text.trim();
    final aiSettings = ref.read(aiSettingsProvider);
    if (text.isEmpty || !aiSettings.hasGeminiKey) return;

    setState(() {
      _loading = true;
      _result = '';
    });

    try {
      final prompt = _mode == 'translate'
          ? 'Is message/chat ko simple, natural Hinglish me translate karo aur uska exact matlab aur vibe samjhao:\n\n"$text"'
          : _mode == 'reply'
              ? 'Mujhe ye message aaya hai: "$text"\n\nMujhe samajh nahi aa raha kya reply du. Bilkul casual, natural Gen-Z Hinglish me 3 alag-alag reply options do (1. Sweet/Cute, 2. Funny/Witty, 3. Cool/Savage) jinko main seedha copy karke bhej saku!'
              : 'Is topic/question ko ekdum simple, easy Hinglish me samjhao (jaise ek smart best friend NEET student ko samjhata hai):\n\n"$text"';

      final model = GenerativeModel(
        model: aiSettings.modelId,
        apiKey: aiSettings.effectiveGeminiKey,
      );
      final res = await model.generateContent([Content.text(prompt)]);
      if (mounted) {
        final out = (res.text ?? '').trim();
        setState(() {
          _result = out;
          _loading = false;
        });
        if (speakResult && out.isNotEmpty) {
          await AmayraVoiceService.instance.speak(out);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _result = 'Error: $e';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(CupertinoIcons.sparkles, color: primary, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'Amit Bhondu Helper',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppleEmojiText(
                    widget.careLine,
                    style: TextStyle(fontSize: 12.5, color: primary),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Chat Translator',
                            style: TextStyle(fontSize: 12)),
                        selected: _mode == 'translate',
                        onSelected: (_) =>
                            setState(() => _mode = 'translate'),
                      ),
                      ChoiceChip(
                        label: const Text('Suggest Reply',
                            style: TextStyle(fontSize: 12)),
                        selected: _mode == 'reply',
                        onSelected: (_) => setState(() => _mode = 'reply'),
                      ),
                      ChoiceChip(
                        label: const Text('Samjhao',
                            style: TextStyle(fontSize: 12)),
                        selected: _mode == 'explain',
                        onSelected: (_) => setState(() => _mode = 'explain'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _inputCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: _mode == 'translate'
                          ? 'Koi bhi chat/message paste karo...'
                          : _mode == 'reply'
                              ? 'Samne wale ka message paste karo...'
                              : 'Koi bhi tough topic ya doubt likho...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _loading ? null : () => _runHelper(),
                          icon: const Icon(CupertinoIcons.wand_stars, size: 17),
                          label: Text(_loading
                              ? 'Soch raha hu...'
                              : _mode == 'translate'
                                  ? 'Translate to Hinglish'
                                  : _mode == 'reply'
                                      ? 'Suggest 3 Replies'
                                      : 'Simple Hinglish me Samjhao'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _loading ? null : _toggleVoiceAsk,
                        style: IconButton.styleFrom(
                          backgroundColor: _listening
                              ? const Color(0xFFF43F5E)
                              : AppColors.royalBlue,
                        ),
                        icon: Icon(
                          _listening
                              ? CupertinoIcons.stop_fill
                              : CupertinoIcons.mic_fill,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  if (_result.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    GlassCard(
                      padding: const EdgeInsets.all(14),
                      child: AppleEmojiText(
                        _result,
                        style: const TextStyle(fontSize: 14.5, height: 1.5),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
