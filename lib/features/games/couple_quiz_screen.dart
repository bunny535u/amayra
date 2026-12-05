import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_theme.dart';

class _QuizQ {
  final String question;
  final List<String> options;
  final int correctIdx;
  final String funFact;

  const _QuizQ({
    required this.question,
    required this.options,
    required this.correctIdx,
    required this.funFact,
  });
}

class CoupleQuizScreen extends StatefulWidget {
  const CoupleQuizScreen({super.key});

  @override
  State<CoupleQuizScreen> createState() => _CoupleQuizScreenState();
}

class _CoupleQuizScreenState extends State<CoupleQuizScreen> {
  late ConfettiController _confetti;
  int _qIndex = 0;
  int _score = 0;
  int? _selected;
  bool _finished = false;

  static const List<_QuizQ> _questions = [
    _QuizQ(
      question: 'Amit aur Arya ki pehli mulaqat kis date ko hui thi?',
      options: ['13 October 2026', '1 November 2026', '26 September 2026', '4 November 2026'],
      correctIdx: 0,
      funFact: '13 Oct 2026 ko Rahul ke "only good bacche wali gc" me dono pehli baar mile the!',
    ),
    _QuizQ(
      question: 'Arya ke PG me har Wednesday subah 8 AM kya special banta hai?',
      options: ['Poha & Chai', 'Aloo ka Paratha', 'Masala Dosa', 'Maggi'],
      correctIdx: 1,
      funFact: 'Wednesday subah 8 baje matlab PG me garma-garam Aloo Paratha!',
    ),
    _QuizQ(
      question: 'Amit ne Arya ko pehli baar "I love you" kab bola tha?',
      options: ['13 Oct ki shaam', '4 Nov ki subah', '3 Nov 2026 ki raat', '26 Sep ko'],
      correctIdx: 2,
      funFact: '3 November 2026 ki raat — aur 4 Nov ko dono officially relationship me aaye!',
    ),
    _QuizQ(
      question: '3 Nov ki raat Amit ne Arya ko kya iconic dialogue bola tha?',
      options: [
        'Main tumhara boss hu',
        'Proudly bolna biwi hu mai uski',
        'Aloo paratha khila do',
        'NEET top karna hai',
      ],
      correctIdx: 1,
      funFact: '"Jab bhi koi puche tu Amit ki kaun hai, toh proudly bolna biwi hu mai uski!"',
    ),
    _QuizQ(
      question: 'Arya ki sabse close best friend ka naam kya hai?',
      options: ['Priya', 'Aarushi', 'Neha', 'Simran'],
      correctIdx: 1,
      funFact: 'Aarushi Arya ki bestie hai!',
    ),
    _QuizQ(
      question: 'Rahul abhi kahan rehta hai aur kahan job karta hai?',
      options: [
        'Bihar • Hospital',
        'Delhi • IT Company',
        'Gujarat • Power Plant',
        'Rajasthan • Bank',
      ],
      correctIdx: 2,
      funFact: 'Rahul originally Rajasthan se hai, abhi Gujarat me Power Plant me job karta hai!',
    ),
    _QuizQ(
      question: 'Arya ka birthday kis date ko aata hai?',
      options: ['13 October', '26 September', '4 November', '15 August'],
      correctIdx: 1,
      funFact: '26 September — VIP Queen ka Birthday!',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2));
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  void _pick(int idx) {
    if (_selected != null) return;
    setState(() {
      _selected = idx;
      if (idx == _questions[_qIndex].correctIdx) {
        _score++;
      }
    });
  }

  void _next() {
    if (_qIndex + 1 >= _questions.length) {
      setState(() => _finished = true);
      if (_score >= 5) _confetti.play();
    } else {
      setState(() {
        _qIndex++;
        _selected = null;
      });
    }
  }

  void _restart() {
    setState(() {
      _qIndex = 0;
      _score = 0;
      _selected = null;
      _finished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final q = _questions[_qIndex];

    return ObsidianScaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Amit & Arya Couple Quiz',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: _finished
                ? Center(
                    child: GlassCard(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.trophy, size: 46, color: primary),
                          const SizedBox(height: 14),
                          Text(
                            'Score: $_score / ${_questions.length}',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _score == _questions.length
                                ? '100% True Soulmate! Amit & Arya ki har memory yaad hai!'
                                : _score >= 5
                                    ? 'Bahut badhiya! Ekdum close circle wala score!'
                                    : 'Thoda aur dhyan do, Amayra se revision karlo!',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: _restart,
                            icon: const Icon(LucideIcons.rotateCcw, size: 16),
                            label: const Text('Play Again'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primary,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Question ${_qIndex + 1} / ${_questions.length}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Score: $_score',
                            style: TextStyle(
                              color: primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: (_qIndex + 1) / _questions.length,
                        backgroundColor: AppColors.slate,
                        color: primary,
                      ),
                      const SizedBox(height: 22),
                      GlassCard(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          q.question,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      ...List.generate(q.options.length, (i) {
                        final isSelected = _selected == i;
                        final isCorrect = i == q.correctIdx;
                        Color border = AppColors.glassBorder;
                        if (_selected != null) {
                          if (isCorrect) {
                            border = const Color(0xFF10B981);
                          } else if (isSelected) {
                            border = const Color(0xFFF43F5E);
                          }
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GlassCard(
                            onTap: () => _pick(i),
                            borderColor: border,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    q.options[i],
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (_selected != null && isCorrect)
                                  const Icon(LucideIcons.check,
                                      color: Color(0xFF10B981), size: 18),
                                if (_selected != null && isSelected && !isCorrect)
                                  const Icon(LucideIcons.x,
                                      color: Color(0xFFF43F5E), size: 18),
                              ],
                            ),
                          ),
                        );
                      }),
                      if (_selected != null) ...[
                        const SizedBox(height: 8),
                        GlassCard(
                          fillColor: primary.withValues(alpha: 0.12),
                          borderColor: primary.withValues(alpha: 0.35),
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            q.funFact,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: _next,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(
                            _qIndex + 1 == _questions.length
                                ? 'See Final Score'
                                : 'Next Question',
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
          ),
        ],
      ),
    );
  }
}
