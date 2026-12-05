import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_theme.dart';
import 'chess_game_screen.dart';
import 'couple_quiz_screen.dart';
import 'ludo_game_screen.dart';
import 'tictactoe_screen.dart';
import 'truth_dare_screen.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    final games = [
      (
        title: 'Amit & Arya Couple Quiz',
        subtitle: 'Kaun kitna jaanta hai? Custom love story trivia + confetti',
        tag: 'COUPLE SPECIAL',
        icon: LucideIcons.heartHandshake,
        color: primary,
        page: const CoupleQuizScreen(),
      ),
      (
        title: 'Truth or Dare • Spin',
        subtitle: 'Cute, Funny & Spicy modes + Player Wheel for GC',
        tag: 'PARTY & COUPLES',
        icon: LucideIcons.flame,
        color: const Color(0xFFF59E0B),
        page: const TruthDareScreen(),
      ),
      (
        title: 'Ludo Mini Party',
        subtitle: '4-Player Ludo • Online Room Code ya Pass & Play',
        tag: 'MULTIPLAYER',
        icon: LucideIcons.dices,
        color: const Color(0xFF10B981),
        page: const LudoGameScreen(),
      ),
      (
        title: 'Obsidian Chess',
        subtitle: 'Classic 8x8 Chess • Live Room Sync & Local 2P',
        tag: 'STRATEGY',
        icon: LucideIcons.crown,
        color: const Color(0xFF8B5CF6),
        page: const ChessGameScreen(),
      ),
      (
        title: 'Tic-Tac-Toe Neon',
        subtitle: 'Quick rounds vs Amayra AI ya Online Room',
        tag: 'QUICK PLAY',
        icon: LucideIcons.grid3x3,
        color: const Color(0xFF06B6D4),
        page: const TicTacToeScreen(),
      ),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Row(
            children: [
              Icon(LucideIcons.gamepad2, color: primary, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GAMES & QUIZZES',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      'Arya, Amit & Friends ke liye Multiplayer Arcade',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            itemCount: games.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final g = games[i];
              return GlassCard(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => g.page),
                ),
                borderColor: g.color.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: g.color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(g.icon, color: g.color, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.tag,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: g.color,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            g.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            g.subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(LucideIcons.chevronRight,
                        size: 18, color: AppColors.textSecondary),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
