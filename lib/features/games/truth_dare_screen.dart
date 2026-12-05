import 'dart:math';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_theme.dart';

class TruthDareScreen extends StatefulWidget {
  const TruthDareScreen({super.key});

  @override
  State<TruthDareScreen> createState() => _TruthDareScreenState();
}

class _TruthDareScreenState extends State<TruthDareScreen> {
  final List<String> _players = ['Arya', 'Amit', 'Rahul'];
  final _playerCtrl = TextEditingController();
  final _rng = Random();

  String _mode = 'Couple & Cute';
  String _selectedPlayer = 'Arya';
  String _cardType = 'Tap Truth, Dare ya Spin!';
  String _cardText = 'Friends add karo, wheel spin karo, aur masti shuru karo.';

  static const Map<String, List<String>> _truths = {
    'Couple & Cute': [
      'Amit/Arya ki kaunsi aadat tumhe sabse zyada cute lagti hai?',
      'Pehli baar chat karte waqt tumhare mann me kya aaya tha?',
      '3 November ki raat ka sabse favorite moment kaunsa tha?',
      'Agar hum dono 1 mahine ke liye abroad trip par jayein, pehle kahan chaloge?',
      'Apne partner ke liye ek 2-line shayari ya pyaari line bolo!',
    ],
    'Funny & Friends': [
      'Rahul ke GC ka sabse funny screenshot ya moment kaunsa tha?',
      'Group me sabse zyada late reply kaun karta hai?',
      'Apne phone ki last search history honestly batao!',
      'Sabse ajeeb sapna jo tumhe kabhi aaya ho?',
      'Aloo ka Paratha vs Pizza — ek choose karo aur reason do!',
    ],
    'Deep & Spicy': [
      'Wo ek secret jo tumne abhi tak kisi ko nahi bataya?',
      'Relationship me tumhara sabse bada green flag kya hai?',
      'Agar ek din ke liye invisible ho jao, toh kya karoge?',
      'Kis baat par tumhe sabse jaldi gussa ya jealousy hoti hai?',
    ],
  };

  static const Map<String, List<String>> _dares = {
    'Couple & Cute': [
      'Abhi camera/chat par "Biwi hu mai uski" ya "Jaanu" bolkar voice note bhejo!',
      'Apne partner ka nickname 3 alag-alag filmy styles me bolo.',
      'Social tab me jaakar ek pyaara sa compliment message bhejo.',
      'Agle 5 minute har sentence ke end me "kuchu puchu" lagao!',
    ],
    'Funny & Friends': [
      'Rahul ko message karke likho "Gujarat me bijli kab aayegi bhai?"',
      'Apni gallery ki 5th photo group me describe karo.',
      '10 second bina hase ek serious dialogue bolo.',
      'Apne best friend ki mimicry karke dikhao!',
    ],
    'Deep & Spicy': [
      'Apne partner ke baare me 3 cheezein bolo jo tum kabhi change nahi karna chahte.',
      'Ek honest confession karo jo dil me tha.',
      '30 seconds ke liye apna phone unlock karke saamne rakh do!',
    ],
  };

  @override
  void dispose() {
    _playerCtrl.dispose();
    super.dispose();
  }

  void _spinPlayer() {
    if (_players.isEmpty) return;
    setState(() {
      _selectedPlayer = _players[_rng.nextInt(_players.length)];
      _cardType = 'SELECTED PLAYER';
      _cardText = '$_selectedPlayer ki baari! Ab Truth ya Dare choose karo.';
    });
  }

  void _draw(bool isTruth) {
    final pool = isTruth ? _truths[_mode]! : _dares[_mode]!;
    setState(() {
      _cardType = isTruth ? 'TRUTH • $_selectedPlayer' : 'DARE • $_selectedPlayer';
      _cardText = pool[_rng.nextInt(pool.length)];
    });
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ObsidianScaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Truth or Dare • Spin',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Mode Chips
            Wrap(
              spacing: 8,
              children: _truths.keys.map((m) {
                final active = m == _mode;
                return ChoiceChip(
                  label: Text(m, style: const TextStyle(fontSize: 12)),
                  selected: active,
                  selectedColor: primary.withValues(alpha: 0.3),
                  onSelected: (_) => setState(() => _mode = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Players list + add
            GlassCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PLAYERS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _players.map((p) {
                      final isTurn = p == _selectedPlayer;
                      return InputChip(
                        label: Text(p),
                        selected: isTurn,
                        selectedColor: primary.withValues(alpha: 0.25),
                        onPressed: () => setState(() => _selectedPlayer = p),
                        onDeleted: _players.length > 2
                            ? () => setState(() => _players.remove(p))
                            : null,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _playerCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Add player name (e.g. Aarushi)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: Icon(LucideIcons.userPlus, color: primary),
                        onPressed: () {
                          final name = _playerCtrl.text.trim();
                          if (name.isNotEmpty) {
                            setState(() {
                              _players.add(name);
                              _playerCtrl.clear();
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Main Prompt Card
            GlassCard(
              padding: const EdgeInsets.all(24),
              borderColor: primary.withValues(alpha: 0.45),
              child: Column(
                children: [
                  Icon(LucideIcons.flame, size: 32, color: primary),
                  const SizedBox(height: 10),
                  Text(
                    _cardType,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: primary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _cardText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _spinPlayer,
                    icon: const Icon(LucideIcons.dices, size: 18),
                    label: const Text('Spin Player'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: primary),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _draw(true),
                    icon: const Icon(LucideIcons.messageSquare, size: 18),
                    label: const Text('Truth'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF06B6D4),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _draw(false),
                    icon: const Icon(LucideIcons.zap, size: 18),
                    label: const Text('Dare'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
