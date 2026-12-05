import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import 'room_sync_helper.dart';

class LudoGameScreen extends ConsumerStatefulWidget {
  const LudoGameScreen({super.key});

  @override
  ConsumerState<LudoGameScreen> createState() => _LudoGameScreenState();
}

class _LudoGameScreenState extends ConsumerState<LudoGameScreen> {
  // 4 Players: 0=Red (Arya), 1=Cyan (Amit), 2=Amber (Rahul), 3=Emerald (Guest)
  // Each player has 2 tokens for fast, fun mobile rounds! Position: -1=Home Yard, 0..27=Track, 28=Finished!
  List<List<int>> _tokens = [
    [-1, -1],
    [-1, -1],
    [-1, -1],
    [-1, -1],
  ];
  int _turn = 0;
  int _dice = 1;
  bool _hasRolled = false;
  int? _winner;
  String? _roomCode;
  StreamSubscription? _sub;
  final _rng = Random();

  static const List<String> _names = ['Arya (Red)', 'Amit (Cyan)', 'Rahul (Gold)', 'Friend (Mint)'];
  static const List<Color> _colors = [
    Color(0xFFF43F5E),
    Color(0xFF06B6D4),
    Color(0xFFF59E0B),
    Color(0xFF10B981),
  ];

  // 28-cell outer ring coordinates on an 8x8 grid
  static const List<List<int>> _ringCoords = [
    [0, 0], [0, 1], [0, 2], [0, 3], [0, 4], [0, 5], [0, 6], [0, 7],
    [1, 7], [2, 7], [3, 7], [4, 7], [5, 7], [6, 7], [7, 7],
    [7, 6], [7, 5], [7, 4], [7, 3], [7, 2], [7, 1], [7, 0],
    [6, 0], [5, 0], [4, 0], [3, 0], [2, 0], [1, 0],
  ];
  static const List<int> _startOffsets = [0, 7, 14, 21];

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _listenRoom(String code) {
    final sb = supabaseOrNull;
    if (sb == null) return;
    _sub?.cancel();
    _sub = sb
        .from('game_rooms')
        .stream(primaryKey: ['room_code'])
        .eq('room_code', code)
        .listen((rows) {
      if (rows.isEmpty || !mounted) return;
      final state = Map<String, dynamic>.from(rows.first['state'] ?? {});
      if (state['tokens'] is List) {
        setState(() {
          _tokens = (state['tokens'] as List)
              .map((e) => List<int>.from(e))
              .toList();
          _turn = state['turn'] ?? 0;
          _dice = state['dice'] ?? 1;
          _hasRolled = state['hasRolled'] ?? false;
          _winner = state['winner'];
        });
      }
    });
  }

  Future<void> _syncRoom() async {
    final sb = supabaseOrNull;
    if (sb == null || _roomCode == null) return;
    await sb.from('game_rooms').update({
      'state': {
        'tokens': _tokens,
        'turn': _turn,
        'dice': _dice,
        'hasRolled': _hasRolled,
        'winner': _winner,
      },
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('room_code', _roomCode!);
  }

  void _rollDice() {
    if (_hasRolled || _winner != null) return;
    final rolled = _rng.nextInt(6) + 1;
    setState(() {
      _dice = rolled;
      _hasRolled = true;
    });

    // Check if any token can move
    final canMove = _canMoveAny(_turn, rolled);
    if (!canMove) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (!mounted) return;
        setState(() {
          _hasRolled = false;
          _turn = (_turn + 1) % 4;
        });
        _syncRoom();
      });
    } else {
      _syncRoom();
    }
  }

  bool _canMoveToken(int player, int tokenIdx, int dice) {
    final pos = _tokens[player][tokenIdx];
    if (pos == 28) return false;
    if (pos == -1) return dice == 6;
    return pos + dice <= 28;
  }

  bool _canMoveAny(int player, int dice) {
    return _canMoveToken(player, 0, dice) || _canMoveToken(player, 1, dice);
  }

  void _moveToken(int player, int tokenIdx) {
    if (!_hasRolled || player != _turn || _winner != null) return;
    if (!_canMoveToken(player, tokenIdx, _dice)) return;

    setState(() {
      final pos = _tokens[player][tokenIdx];
      int nextPos = pos == -1 ? 0 : pos + _dice;
      _tokens[player][tokenIdx] = nextPos;

      // Check capture on ring (0..27)
      if (nextPos >= 0 && nextPos < 28) {
        final myGlobal = (nextPos + _startOffsets[player]) % 28;
        final isSafe = _startOffsets.contains(myGlobal);
        if (!isSafe) {
          for (int p = 0; p < 4; p++) {
            if (p == player) continue;
            for (int t = 0; t < 2; t++) {
              final otherPos = _tokens[p][t];
              if (otherPos >= 0 && otherPos < 28) {
                final otherGlobal = (otherPos + _startOffsets[p]) % 28;
                if (otherGlobal == myGlobal) {
                  _tokens[p][t] = -1; // Sent back home!
                }
              }
            }
          }
        }
      }

      if (_tokens[player][0] == 28 && _tokens[player][1] == 28) {
        _winner = player;
      } else {
        _hasRolled = false;
        if (_dice != 6) {
          _turn = (_turn + 1) % 4;
        }
      }
    });
    _syncRoom();
  }

  void _reset() {
    setState(() {
      _tokens = [
        [-1, -1],
        [-1, -1],
        [-1, -1],
        [-1, -1],
      ];
      _turn = 0;
      _dice = 1;
      _hasRolled = false;
      _winner = null;
    });
    _syncRoom();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final session = ref.watch(userSessionProvider);

    return ObsidianScaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Ludo Mini Party',
            style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Online Room',
            icon: Icon(LucideIcons.wifi, color: primary, size: 20),
            onPressed: () async {
              final code = await GameRoomHelper.showRoomDialog(
                context: context,
                gameType: 'ludo',
                userId: session?.userId ?? 'player',
                initialState: {
                  'tokens': _tokens,
                  'turn': 0,
                  'dice': 1,
                  'hasRolled': false,
                  'winner': null,
                },
              );
              if (code != null) {
                setState(() => _roomCode = code);
                _listenRoom(code);
              }
            },
          ),
          IconButton(
            icon: const Icon(LucideIcons.rotateCcw, size: 20),
            onPressed: _reset,
          ),
        ],
      ),
      body: Column(
        children: [
          GameRoomHelper.roomBanner(context, _roomCode),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              borderColor: _colors[_turn].withValues(alpha: 0.6),
              child: Row(
                children: [
                  CircleAvatar(radius: 8, backgroundColor: _colors[_turn]),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _winner != null
                          ? '${_names[_winner!]} Wins!'
                          : '${_names[_turn]} Turn',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    _hasRolled ? 'Rolled: $_dice (Tap token)' : 'Roll Dice',
                    style: TextStyle(fontSize: 12, color: _colors[_turn]),
                  ),
                ],
              ),
            ),
          ),

          // 8x8 Ludo Board
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 8,
                      crossAxisSpacing: 3,
                      mainAxisSpacing: 3,
                    ),
                    itemCount: 64,
                    itemBuilder: (context, idx) {
                      final r = idx ~/ 8;
                      final c = idx % 8;

                      final ringIdx = _ringCoords.indexWhere(
                          (coord) => coord[0] == r && coord[1] == c);

                      if (ringIdx == -1) {
                        // Inner center zone
                        final isCenter = r >= 3 && r <= 4 && c >= 3 && c <= 4;
                        return Container(
                          decoration: BoxDecoration(
                            color: isCenter
                                ? primary.withValues(alpha: 0.2)
                                : AppColors.slate.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: isCenter && r == 3 && c == 3
                              ? Icon(LucideIcons.crown, size: 16, color: primary)
                              : null,
                        );
                      }

                      // Check if any player's start cell
                      final startOwner = _startOffsets.indexOf(ringIdx);

                      // Find tokens on this ring cell
                      final here = <Widget>[];
                      for (int p = 0; p < 4; p++) {
                        for (int t = 0; t < 2; t++) {
                          final pos = _tokens[p][t];
                          if (pos >= 0 && pos < 28) {
                            final g = (pos + _startOffsets[p]) % 28;
                            if (g == ringIdx) {
                              final movable = _hasRolled &&
                                  p == _turn &&
                                  _canMoveToken(p, t, _dice);
                              here.add(GestureDetector(
                                onTap: () => _moveToken(p, t),
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: _colors[p],
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: movable
                                          ? Colors.white
                                          : Colors.black54,
                                      width: movable ? 2 : 1,
                                    ),
                                  ),
                                ),
                              ));
                            }
                          }
                        }
                      }

                      return Container(
                        decoration: BoxDecoration(
                          color: startOwner != -1
                              ? _colors[startOwner].withValues(alpha: 0.25)
                              : AppColors.slate,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.glassBorder),
                        ),
                        child: Center(
                          child: here.isEmpty
                              ? (startOwner != -1
                                  ? Icon(LucideIcons.star,
                                      size: 12, color: _colors[startOwner])
                                  : null)
                              : Wrap(spacing: 2, runSpacing: 2, children: here),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),

          // Player Yards + Dice Button
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(4, (p) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _colors[p].withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: p == _turn
                                ? _colors[p]
                                : AppColors.glassBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _names[p].split(' ').first,
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(width: 6),
                            ...List.generate(2, (t) {
                              final pos = _tokens[p][t];
                              final movable = _hasRolled &&
                                  p == _turn &&
                                  pos == -1 &&
                                  _dice == 6;
                              return GestureDetector(
                                onTap: () => _moveToken(p, t),
                                child: Container(
                                  margin: const EdgeInsets.only(left: 4),
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: pos == -1
                                        ? _colors[p]
                                        : pos == 28
                                            ? Colors.white
                                            : _colors[p].withValues(alpha: 0.25),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: movable
                                          ? Colors.white
                                          : _colors[p],
                                      width: movable ? 2 : 1,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _hasRolled ? null : _rollDice,
                  icon: const Icon(LucideIcons.dices, size: 22),
                  label: Text(
                    '$_dice',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _colors[_turn],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
