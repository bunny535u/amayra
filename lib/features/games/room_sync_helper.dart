import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';

class GameRoomHelper {
  static String generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  static Future<String?> showRoomDialog({
    required BuildContext context,
    required String gameType,
    required String userId,
    required Map<String, dynamic> initialState,
  }) async {
    final sb = supabaseOrNull;
    if (sb == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Online Room ke liye Supabase secrets configure karo. Local mode ready hai!'),
        ),
      );
      return null;
    }

    final joinController = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.slate,
        title: const Text('Multiplayer Room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton.icon(
              onPressed: () async {
                final code = generateCode();
                await sb.from('game_rooms').insert({
                  'room_code': code,
                  'game_type': gameType,
                  'host_id': userId,
                  'players': [userId],
                  'state': initialState,
                  'status': 'active',
                });
                if (ctx.mounted) Navigator.pop(ctx, code);
              },
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Create New Room'),
            ),
            const SizedBox(height: 16),
            const Text(
              'OR JOIN WITH CODE',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: joinController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(hintText: 'Enter 6-char code'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Local Only'),
          ),
          ElevatedButton(
            onPressed: () async {
              final code = joinController.text.trim().toUpperCase();
              if (code.length < 4) return;
              final room = await sb
                  .from('game_rooms')
                  .select()
                  .eq('room_code', code)
                  .maybeSingle();
              if (room != null) {
                final players = List<String>.from(room['players'] ?? []);
                if (!players.contains(userId)) {
                  players.add(userId);
                  await sb
                      .from('game_rooms')
                      .update({'players': players}).eq('room_code', code);
                }
                if (ctx.mounted) Navigator.pop(ctx, code);
              } else if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Room code nahi mila!')),
                );
              }
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  static Widget roomBanner(BuildContext context, String? roomCode) {
    if (roomCode == null) return const SizedBox.shrink();
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        borderColor: primary.withValues(alpha: 0.4),
        child: Row(
          children: [
            Icon(LucideIcons.radio, size: 16, color: primary),
            const SizedBox(width: 8),
            Text(
              'LIVE ROOM: $roomCode',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
            const Spacer(),
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: roomCode));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Room code copied!')),
                );
              },
              child: const Icon(LucideIcons.copy, size: 16),
            ),
          ],
        ),
      ),
    );
  }
}
