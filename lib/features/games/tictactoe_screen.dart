import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import 'room_sync_helper.dart';

class TicTacToeScreen extends ConsumerStatefulWidget {
  const TicTacToeScreen({super.key});

  @override
  ConsumerState<TicTacToeScreen> createState() => _TicTacToeScreenState();
}

class _TicTacToeScreenState extends ConsumerState<TicTacToeScreen> {
  List<String> _board = List.filled(9, '');
  String _turn = 'X';
  bool _vsAi = true;
  String? _winner;
  String? _roomCode;
  StreamSubscription? _sub;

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
      if (state['board'] is List) {
        setState(() {
          _board = List<String>.from(state['board']);
          _turn = state['turn'] ?? 'X';
          _winner = state['winner'];
          _vsAi = false;
        });
      }
    });
  }

  Future<void> _syncRoom() async {
    final sb = supabaseOrNull;
    if (sb == null || _roomCode == null) return;
    await sb.from('game_rooms').update({
      'state': {'board': _board, 'turn': _turn, 'winner': _winner},
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('room_code', _roomCode!);
  }

  String? _checkWinner(List<String> b) {
    const wins = [
      [0, 1, 2],
      [3, 4, 5],
      [6, 7, 8],
      [0, 3, 6],
      [1, 4, 7],
      [2, 5, 8],
      [0, 4, 8],
      [2, 4, 6],
    ];
    for (final w in wins) {
      if (b[w[0]].isNotEmpty && b[w[0]] == b[w[1]] && b[w[1]] == b[w[2]]) {
        return b[w[0]];
      }
    }
    if (!b.contains('')) return 'DRAW';
    return null;
  }

  void _tapCell(int idx) {
    if (_board[idx].isNotEmpty || _winner != null) return;
    setState(() {
      _board[idx] = _turn;
      _winner = _checkWinner(_board);
      if (_winner == null) {
        _turn = _turn == 'X' ? 'O' : 'X';
      }
    });
    _syncRoom();

    if (_vsAi && _winner == null && _turn == 'O') {
      Future.delayed(const Duration(milliseconds: 350), _aiMove);
    }
  }

  void _aiMove() {
    if (!mounted || _winner != null) return;
    final empty = <int>[];
    for (int i = 0; i < 9; i++) {
      if (_board[i].isEmpty) empty.add(i);
    }
    if (empty.isEmpty) return;

    // Smart block or win
    int move = empty.first;
    for (final sym in ['O', 'X']) {
      for (final i in empty) {
        final copy = List<String>.from(_board);
        copy[i] = sym;
        if (_checkWinner(copy) == sym) {
          move = i;
          break;
        }
      }
    }
    if (_board[4].isEmpty && move == empty.first) move = 4;

    setState(() {
      _board[move] = 'O';
      _winner = _checkWinner(_board);
      if (_winner == null) _turn = 'X';
    });
  }

  void _reset() {
    setState(() {
      _board = List.filled(9, '');
      _turn = 'X';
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
        title: const Text('Tic-Tac-Toe Neon',
            style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Online Room',
            icon: Icon(LucideIcons.wifi, color: primary, size: 20),
            onPressed: () async {
              final code = await GameRoomHelper.showRoomDialog(
                context: context,
                gameType: 'tictactoe',
                userId: session?.userId ?? 'player',
                initialState: {'board': _board, 'turn': 'X', 'winner': null},
              );
              if (code != null) {
                setState(() {
                  _roomCode = code;
                  _vsAi = false;
                });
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('vs Amayra AI'),
                  selected: _vsAi && _roomCode == null,
                  onSelected: (_) {
                    setState(() {
                      _vsAi = true;
                      _roomCode = null;
                      _reset();
                    });
                  },
                ),
                const SizedBox(width: 10),
                ChoiceChip(
                  label: const Text('2 Player Local'),
                  selected: !_vsAi && _roomCode == null,
                  onSelected: (_) {
                    setState(() {
                      _vsAi = false;
                      _roomCode = null;
                      _reset();
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _winner == null
                ? 'Turn: $_turn'
                : _winner == 'DRAW'
                    ? 'Match Draw!'
                    : 'Winner: $_winner',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _winner != null ? primary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: 9,
                itemBuilder: (context, i) {
                  final val = _board[i];
                  return GlassCard(
                    onTap: () => _tapCell(i),
                    borderColor: val == 'X'
                        ? primary.withValues(alpha: 0.6)
                        : val == 'O'
                            ? const Color(0xFF06B6D4).withValues(alpha: 0.6)
                            : AppColors.glassBorder,
                    child: Center(
                      child: val.isEmpty
                          ? const SizedBox.shrink()
                          : Icon(
                              val == 'X' ? LucideIcons.x : LucideIcons.circle,
                              size: 40,
                              color: val == 'X'
                                  ? primary
                                  : const Color(0xFF22D3EE),
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
