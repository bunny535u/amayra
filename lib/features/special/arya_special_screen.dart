import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:confetti/confetti.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/apple_emoji_text.dart';

class AryaSpecialScreen extends ConsumerStatefulWidget {
  const AryaSpecialScreen({super.key});

  @override
  ConsumerState<AryaSpecialScreen> createState() => _AryaSpecialScreenState();
}

class _AryaSpecialScreenState extends ConsumerState<AryaSpecialScreen> {
  int _tab = 0; // 0: Peace, 1: 100 Reasons, 2: NEET, 3: Mood, 4: Time Capsule
  late ConfettiController _confetti;

  // 1. Peace Corner
  String _peaceNote =
      'Bebbe, agar meri kisi baat se tumhe bura laga ho toh dil se sorry. Tum meri biwi ho, meri sabse special insaan ho. Ek baar baat karlo na 💕';
  final _peaceCtrl = TextEditingController();

  // 2. 100 Reasons Jar
  final _rng = Random();
  String _currentReason = 'Jar par tap karo aur ek pyaara reason nikalo!';
  static const List<String> _reasons = [
    'Kyunki tumhari ek smile mera poora din bana deti hai.',
    'Kyunki 3 November ki raat se tum meri "biwi" ho!',
    'Kyunki tum NEET ke liye itni mehnat karti ho — I am so proud of you.',
    'Kyunki tumhara gussa bhi 2 minute me cute lagta hai.',
    'Kyunki Wednesday subah 8 AM Aloo Paratha ke sath tumhari yaad aati hai.',
    'Kyunki Rahul ke GC me milna meri life ka best moment tha.',
    'Kyunki tumhare bina har din adhoora lagta hai.',
    'Kyunki tumhara sapna (MBBS Abroad) mera bhi sapna hai.',
    'Kyunki tum "kuchu puchu" wali masti me sabse best ho.',
    'Kyunki chahe kitni bhi ladai ho, end me hum hamesha ek hain.',
  ];

  // 3. NEET Pomodoro
  Timer? _pomoTimer;
  int _pomoSeconds = 25 * 60;
  bool _pomoRunning = false;
  int _streakDays = 1;

  // 4. Live Mood
  String _myMood = 'Missing You 💕';

  // 5. Time Capsule
  List<Map<String, dynamic>> _capsules = [
    {
      'title': 'For Our 1st Anniversary (4 Nov 2027)',
      'body':
          'Happy Anniversary Bebbe! Dekha, humne har mushkil aur doori paar kar li. Always yours, Amit.',
      'unlockDate': '2027-11-04',
    },
    {
      'title': 'NEET Result Day Special',
      'body':
          'Future Doctor Arya! Chahe result kuch bhi ho, tumne apna 100% diya aur Amit hamesha tumhare sath khada hai.',
      'unlockDate': '2026-06-04',
    },
  ];

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2));
    _loadLocal();
  }

  @override
  void dispose() {
    _pomoTimer?.cancel();
    _peaceCtrl.dispose();
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _peaceNote = prefs.getString('peace_note') ?? _peaceNote;
      _streakDays = prefs.getInt('neet_streak') ?? 1;
      _myMood = prefs.getString('my_mood') ?? _myMood;
      final capRaw = prefs.getString('time_capsules');
      if (capRaw != null) {
        try {
          _capsules = List<Map<String, dynamic>>.from(jsonDecode(capRaw));
        } catch (_) {}
      }
    });
  }

  void _togglePomodoro() {
    if (_pomoRunning) {
      _pomoTimer?.cancel();
      setState(() => _pomoRunning = false);
    } else {
      setState(() => _pomoRunning = true);
      _pomoTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_pomoSeconds > 0) {
          setState(() => _pomoSeconds--);
        } else {
          _pomoTimer?.cancel();
          setState(() {
            _pomoRunning = false;
            _pomoSeconds = 25 * 60;
            _streakDays++;
          });
          SharedPreferences.getInstance()
              .then((p) => p.setInt('neet_streak', _streakDays));
          _confetti.play();
        }
      });
    }
  }

  Future<void> _sendMood(String mood) async {
    final session = ref.read(userSessionProvider);
    setState(() => _myMood = mood);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('my_mood', mood);

    if (session != null) {
      final targetPrompt = session.isArya
          ? 'Amit ke liye mood update: $mood'
          : 'Arya (Bebbe) ke liye mood update: $mood';
      await AmayraNotificationService.instance.checkAndDispatchMention(
        sender: session,
        promptText: targetPrompt,
      );
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mood updated & alert sent: $mood')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final session = ref.watch(userSessionProvider);

    final tabs = [
      (label: 'Dil Ki Baat', icon: CupertinoIcons.heart_fill),
      (label: '100 Reasons', icon: CupertinoIcons.sparkles),
      (label: 'NEET Dream', icon: CupertinoIcons.book_fill),
      (label: 'Mood Sync', icon: CupertinoIcons.smiley),
      (label: 'Time Capsule', icon: CupertinoIcons.lock_fill),
    ];

    return ObsidianScaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(CupertinoIcons.chevron_back, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Arya's Special",
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          Column(
            children: [
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: tabs.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final active = _tab == i;
                    return ChoiceChip(
                      avatar: Icon(tabs[i].icon,
                          size: 14,
                          color: active ? Colors.white : AppColors.textSecondary),
                      label: Text(tabs[i].label,
                          style: const TextStyle(fontSize: 12)),
                      selected: active,
                      selectedColor: primary.withValues(alpha: 0.3),
                      onSelected: (_) => setState(() => _tab = i),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: switch (_tab) {
                    0 => _buildPeaceCorner(primary, session),
                    1 => _buildReasonsJar(primary),
                    2 => _buildNeetTracker(primary),
                    3 => _buildMoodSync(primary),
                    _ => _buildTimeCapsule(primary),
                  },
                ),
              ),
            ],
          ),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
          ),
        ],
      ),
    );
  }

  Widget _buildPeaceCorner(Color primary, UserSession? session) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(20),
          borderColor: primary.withValues(alpha: 0.45),
          child: Column(
            children: [
              Icon(CupertinoIcons.heart_circle_fill, size: 36, color: primary),
              const SizedBox(height: 10),
              const Text(
                'Dil Ki Baat • Peace Corner',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              AppleEmojiText(
                _peaceNote,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15.5, height: 1.5),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () async {
                  _confetti.play();
                  if (session != null) {
                    await AmayraNotificationService.instance
                        .checkAndDispatchMention(
                      sender: session,
                      promptText:
                          'Amit & Arya Peace Corner: Maaf Kiya & Sending Big Hug 💕',
                    );
                  }
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Hug & Peace sent! 💕')),
                    );
                  }
                },
                icon: const Icon(CupertinoIcons.heart_fill, size: 17),
                label: const Text('Maaf Kiya • Send Hug'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Update Note',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _peaceCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Apne dil ki baat ya sorry note likho...',
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () async {
                  final text = _peaceCtrl.text.trim();
                  if (text.isEmpty) return;
                  setState(() {
                    _peaceNote = text;
                    _peaceCtrl.clear();
                  });
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('peace_note', text);
                },
                child: const Text('Save Note'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReasonsJar(Color primary) {
    return GlassCard(
      onTap: () {
        setState(() {
          _currentReason = _reasons[_rng.nextInt(_reasons.length)];
        });
      },
      padding: const EdgeInsets.all(24),
      borderColor: primary.withValues(alpha: 0.45),
      child: Column(
        children: [
          Icon(CupertinoIcons.sparkles, size: 42, color: primary),
          const SizedBox(height: 12),
          const Text(
            '100 Reasons Why I Love You',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          AppleEmojiText(
            _currentReason,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              height: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Tap anywhere on this jar for next reason',
            style: TextStyle(fontSize: 12, color: primary),
          ),
        ],
      ),
    );
  }

  Widget _buildNeetTracker(Color primary) {
    final m = (_pomoSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_pomoSeconds % 60).toString().padLeft(2, '0');
    return GlassCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Icon(CupertinoIcons.book_fill, size: 32, color: primary),
          const SizedBox(height: 8),
          const Text(
            'NEET & MBBS Abroad Tracker',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'PW Focus Streak: $_streakDays Sessions',
            style: TextStyle(color: primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 20),
          Text(
            '$m:$s',
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: _togglePomodoro,
                icon: Icon(
                  _pomoRunning
                      ? CupertinoIcons.pause_fill
                      : CupertinoIcons.play_fill,
                  size: 18,
                ),
                label: Text(_pomoRunning ? 'Pause' : 'Start 25m Focus'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.black,
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: () {
                  _pomoTimer?.cancel();
                  setState(() {
                    _pomoRunning = false;
                    _pomoSeconds = 25 * 60;
                  });
                },
                child: const Text('Reset'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMoodSync(Color primary) {
    final moods = [
      'Missing You 💕',
      'Need a Hug 🫂',
      'Studying PW 📚',
      'Happy ✨',
      'Tired 😴',
      'Aloo Paratha Craving 🫓',
    ];
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Live Mood Sync',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          AppleEmojiText(
            'Current Mood: $_myMood',
            style: TextStyle(color: primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: moods.map((m) {
              return ActionChip(
                label: AppleEmojiText(m, style: const TextStyle(fontSize: 13)),
                backgroundColor: AppColors.slate,
                onPressed: () => _sendMood(m),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeCapsule(Color primary) {
    final now = DateTime.now();
    return Column(
      children: _capsules.map((c) {
        final unlockDt =
            DateTime.tryParse(c['unlockDate'] ?? '') ?? DateTime(2027, 11, 4);
        final unlocked = !now.isBefore(unlockDt);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GlassCard(
            borderColor: unlocked
                ? primary.withValues(alpha: 0.5)
                : AppColors.glassBorder,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      unlocked
                          ? CupertinoIcons.lock_open_fill
                          : CupertinoIcons.lock_fill,
                      size: 18,
                      color: unlocked ? primary : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c['title'] ?? '',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  unlocked
                      ? (c['body'] ?? '')
                      : 'Unlocks on ${DateFormat('d MMM yyyy').format(unlockDt)}',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: unlocked ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
