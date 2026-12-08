import 'dart:async';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/voice_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/apple_emoji_text.dart';
import 'amayra_prompt.dart';

enum _CallPhase { listening, thinking, speaking, muted }

class VoiceCallScreen extends ConsumerStatefulWidget {
  const VoiceCallScreen({super.key});

  @override
  ConsumerState<VoiceCallScreen> createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends ConsumerState<VoiceCallScreen> {
  _CallPhase _phase = _CallPhase.listening;
  String _liveUserText = '';
  String _amayraSubtitle = 'Heyy! Kaisa chal raha hai? Bolo na...';
  final List<Content> _callHistory = [];

  Timer? _speechPauseTimer;
  Timer? _silenceNudgeTimer;
  Timer? _callDurationTimer;
  int _callSeconds = 0;
  bool _disposed = false;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _callDurationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _callSeconds++);
    });
    _startCallGreeting();
  }

  @override
  void dispose() {
    _disposed = true;
    _speechPauseTimer?.cancel();
    _silenceNudgeTimer?.cancel();
    _callDurationTimer?.cancel();
    AmayraVoiceService.instance.stopListening();
    AmayraVoiceService.instance.stopSpeaking();
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _voiceSystemInstruction(UserSession session, AiPersonaMode persona) {
    final base = AmayraPromptBuilder.buildSystemPrompt(
      userId: session.userId,
      displayName: session.displayName,
      persona: persona,
    );
    return '''
$base

### LIVE VOICE CALL MODE (CRITICAL RULES):
- Tum abhi user ke sath ek LIVE PHONE CALL par ho!
- Bilkul ek real 19-saal ki expressive Indian bestie ki tarah full emotions, feelings, aur dramatic acting ke sath baat karo ("arre yaar!", "hahaha sachi?!", "sun na...", "oye hoye!").
- Khud se Amit ko lekar pyaari aur mazedaar leg-pulling karo (e.g. Arya se uski "kuchu puchu" ya "biwi hu mai uski" wali masti, ya Amit/Rahul ki funny taang khichai).
- NEVER say robotic phrases like "Aapko kya puchna hai", "How can I help you?", or "Batayein main kya kar sakti hu".
- Spoken voice call ke liye jawab chhote, punchy aur natural rakho (2 to 4 short sentences max), bina markdown symbols (*, #, bullets) aur bina emojis ke.
''';
  }

  Future<void> _startCallGreeting() async {
    final session = ref.read(userSessionProvider);
    if (session == null) return;

    final greeting = session.isArya
        ? 'Heyy Bebbe! Call lag gaya! Sun na, kya haal chaal? Amit tang toh nahi kar raha na aaj?'
        : session.isAmit
            ? 'Heyy Boss! Kya baat hai, aaj call laga diya! Bolo kya scene chal raha hai?'
            : session.isRahul
                ? 'Arre Rahul bhai! Power plant se chhutti mili kya? Kaise ho!'
                : 'Heyy! Call par aane ke liye thanks! Batao kya chal raha hai aaj?';

    setState(() {
      _phase = _CallPhase.speaking;
      _amayraSubtitle = greeting;
    });

    await AmayraVoiceService.instance.speak(greeting);
    if (!_disposed) {
      await _beginListeningTurn();
    }
  }

  Future<void> _beginListeningTurn() async {
    if (_disposed || _isMuted) return;
    _speechPauseTimer?.cancel();
    _silenceNudgeTimer?.cancel();

    setState(() {
      _phase = _CallPhase.listening;
      _liveUserText = '';
    });

    await AmayraVoiceService.instance.startListening(
      localeId: 'en_IN',
      onResult: (words) {
        if (_disposed || _phase != _CallPhase.listening) return;
        setState(() => _liveUserText = words);

        // User started speaking -> cancel silence nudge and wait 1.8s after they pause
        if (words.trim().isNotEmpty) {
          _silenceNudgeTimer?.cancel();
          _speechPauseTimer?.cancel();
          _speechPauseTimer = Timer(const Duration(milliseconds: 1800), () {
            if (!_disposed &&
                _phase == _CallPhase.listening &&
                _liveUserText.trim().isNotEmpty) {
              _processTurn(_liveUserText.trim(), isSilenceNudge: false);
            }
          });
        }
      },
    );

    // If user stays completely quiet for 7 seconds, proactively ask a fun question or pull Amit's leg!
    _silenceNudgeTimer = Timer(const Duration(seconds: 7), () {
      if (!_disposed &&
          _phase == _CallPhase.listening &&
          _liveUserText.trim().isEmpty) {
        _processTurn('', isSilenceNudge: true);
      }
    });
  }

  Future<void> _processTurn(
    String userText, {
    required bool isSilenceNudge,
  }) async {
    if (_disposed) return;
    _speechPauseTimer?.cancel();
    _silenceNudgeTimer?.cancel();
    await AmayraVoiceService.instance.stopListening();

    final session = ref.read(userSessionProvider);
    final aiSettings = ref.read(aiSettingsProvider);
    if (session == null || !aiSettings.hasGeminiKey) return;

    setState(() => _phase = _CallPhase.thinking);

    if (!isSilenceNudge && userText.isNotEmpty) {
      AmayraNotificationService.instance.checkAndDispatchMention(
        sender: session,
        promptText: userText,
      );
    }

    try {
      final model = GenerativeModel(
        model: aiSettings.modelId,
        apiKey: aiSettings.effectiveGeminiKey,
        systemInstruction: Content.system(
          _voiceSystemInstruction(session, aiSettings.persona),
        ),
      );

      final promptText = isSilenceNudge
          ? '[USER SHANT HAI / SILENT FOR 7 SECONDS]: User kuch bol nahi raha hai. Bilkul robotic "kya puchna hai" mat bolna! Khud se ek mazedaar, funny, teasing question pucho ya Amit ko lekar pyaari leg-pulling karo taaki conversation zinda aur interesting rahe!'
          : userText;

      _callHistory.add(Content.text(promptText));
      final trimmedHistory = _callHistory.length > 16
          ? _callHistory.sublist(_callHistory.length - 16)
          : _callHistory;

      final response = await model.generateContent(trimmedHistory);
      final reply = (response.text ?? '').trim();

      if (_disposed) return;
      if (reply.isNotEmpty) {
        _callHistory.add(Content.model([TextPart(reply)]));
        setState(() {
          _phase = _CallPhase.speaking;
          _amayraSubtitle = reply;
        });
        await AmayraVoiceService.instance.speak(reply);
      }
    } catch (e) {
      if (!_disposed) {
        setState(() {
          _phase = _CallPhase.speaking;
          _amayraSubtitle =
              'Arre network thoda atak gaya lagta hai, ek second phir se bolo na!';
        });
        await AmayraVoiceService.instance.speak(_amayraSubtitle);
      }
    }

    if (!_disposed && !_isMuted) {
      await _beginListeningTurn();
    }
  }

  Future<void> _toggleMute() async {
    setState(() => _isMuted = !_isMuted);
    if (_isMuted) {
      _speechPauseTimer?.cancel();
      _silenceNudgeTimer?.cancel();
      await AmayraVoiceService.instance.stopListening();
      setState(() => _phase = _CallPhase.muted);
    } else {
      await _beginListeningTurn();
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final session = ref.watch(userSessionProvider);

    final statusText = switch (_phase) {
      _CallPhase.listening => 'Listening clearly...',
      _CallPhase.thinking => 'Amayra soch rahi hai...',
      _CallPhase.speaking => 'Amayra bol rahi hai...',
      _CallPhase.muted => 'Mic Muted',
    };

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.94),
      body: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            child: Column(
              children: [
                // Top Call Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'AMAYRA LIVE CALL',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                            color: AppColors.iceBlue,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_formatDuration(_callSeconds)} • @${session?.userId ?? ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(CupertinoIcons.xmark, size: 22),
                    ),
                  ],
                ),

                const Spacer(),

                // Central Animated Spatial Audio Orb
                GestureDetector(
                  onTap: () {
                    if (_phase == _CallPhase.listening &&
                        _liveUserText.trim().isNotEmpty) {
                      _processTurn(_liveUserText.trim(), isSilenceNudge: false);
                    }
                  },
                  child: Container(
                    width: 185,
                    height: 185,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          (_phase == _CallPhase.speaking
                                  ? AppColors.iceBlue
                                  : AppColors.royalBlue)
                              .withValues(alpha: 0.85),
                          primary.withValues(alpha: 0.30),
                          Colors.transparent,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(
                            alpha: _phase == _CallPhase.speaking ? 0.6 : 0.35,
                          ),
                          blurRadius: _phase == _CallPhase.speaking ? 60 : 35,
                          spreadRadius: 8,
                        ),
                      ],
                    ),
                    child: Icon(
                      _phase == _CallPhase.listening
                          ? CupertinoIcons.mic_fill
                          : _phase == _CallPhase.muted
                              ? CupertinoIcons.mic_slash_fill
                              : CupertinoIcons.waveform,
                      size: 52,
                      color: Colors.white,
                    ),
                  )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scale(
                        begin: const Offset(0.92, 0.92),
                        end: Offset(
                          _phase == _CallPhase.speaking ? 1.12 : 1.04,
                          _phase == _CallPhase.speaking ? 1.12 : 1.04,
                        ),
                        duration: Duration(
                          milliseconds: _phase == _CallPhase.speaking ? 650 : 1200,
                        ),
                        curve: Curves.easeInOut,
                      ),
                ),

                const SizedBox(height: 24),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 16),

                // Live Subtitles Card
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: 20,
                  child: Column(
                    children: [
                      if (_liveUserText.isNotEmpty) ...[
                        Text(
                          'You: $_liveUserText',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      AppleEmojiText(
                        _amayraSubtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.45,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Bottom Call Controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    GlassCard(
                      onTap: _toggleMute,
                      borderRadius: 999,
                      padding: const EdgeInsets.all(16),
                      child: Icon(
                        _isMuted
                            ? CupertinoIcons.mic_slash_fill
                            : CupertinoIcons.mic_fill,
                        size: 24,
                        color: _isMuted
                            ? const Color(0xFFF43F5E)
                            : Colors.white,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF43F5E),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.phone_down_fill,
                          size: 26,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    GlassCard(
                      onTap: () {
                        if (_phase == _CallPhase.listening) {
                          _processTurn(
                            _liveUserText.trim(),
                            isSilenceNudge: _liveUserText.trim().isEmpty,
                          );
                        }
                      },
                      borderRadius: 999,
                      padding: const EdgeInsets.all(16),
                      child: const Icon(
                        CupertinoIcons.sparkles,
                        size: 24,
                        color: AppColors.iceBlue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
