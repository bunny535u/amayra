import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import 'room_sync_helper.dart';

class ChessGameScreen extends ConsumerStatefulWidget {
  const ChessGameScreen({super.key});

  @override
  ConsumerState<ChessGameScreen> createState() => _ChessGameScreenState();
}

class _ChessGameScreenState extends ConsumerState<ChessGameScreen> {
  late List<String> _board;
  String _turn = 'w'; // 'w' or 'b'
  int? _selectedIdx;
  List<int> _validMoves = [];
  String? _winner;
  String? _roomCode;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _initBoard();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _initBoard() {
    _board = [
      'bR', 'bN', 'bB', 'bQ', 'bK', 'bB', 'bN', 'bR',
      'bP', 'bP', 'bP', 'bP', 'bP', 'bP', 'bP', 'bP',
      '', '', '', '', '', '', '', '',
      '', '', '', '', '', '', '', '',
      '', '', '', '', '', '', '', '',
      '', '', '', '', '', '', '', '',
      'wP', 'wP', 'wP', 'wP', 'wP', 'wP', 'wP', 'wP',
      'wR', 'wN', 'wB', 'wQ', 'wK', 'wB', 'wN', 'wR',
    ];
    _turn = 'w';
    _selectedIdx = null;
    _validMoves = [];
    _winner = null;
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
          _turn = state['turn'] ?? 'w';
          _winner = state['winner'];
          _selectedIdx = null;
          _validMoves = [];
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

  List<int> _getMoves(int idx) {
    final piece = _board[idx];
    if (piece.isEmpty) return [];
    final color = piece[0];
    final type = piece[1];
    final row = idx ~/ 8;
    final col = idx % 8;
    final moves = <int>[];

    bool inBounds(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

    void addRay(int dr, int dc) {
      int r = row + dr;
      int c = col + dc;
      while (inBounds(r, c)) {
        final target = _board[r * 8 + c];
        if (target.isEmpty) {
          moves.add(r * 8 + c);
        } else {
          if (target[0] != color) moves.add(r * 8 + c);
          break;
        }
        r += dr;
        c += dc;
      }
    }

    switch (type) {
      case 'P':
        final dir = color == 'w' ? -1 : 1;
        final startRow = color == 'w' ? 6 : 1;
        if (inBounds(row + dir, col) && _board[(row + dir) * 8 + col].isEmpty) {
          moves.add((row + dir) * 8 + col);
          if (row == startRow && _board[(row + dir * 2) * 8 + col].isEmpty) {
            moves.add((row + dir * 2) * 8 + col);
          }
        }
        for (final dc in [-1, 1]) {
          if (inBounds(row + dir, col + dc)) {
            final t = _board[(row + dir) * 8 + (col + dc)];
            if (t.isNotEmpty && t[0] != color) {
              moves.add((row + dir) * 8 + (col + dc));
            }
          }
        }
        break;
      case 'R':
        addRay(1, 0);
        addRay(-1, 0);
        addRay(0, 1);
        addRay(0, -1);
        break;
      case 'B':
        addRay(1, 1);
        addRay(1, -1);
        addRay(-1, 1);
        addRay(-1, -1);
        break;
      case 'Q':
        for (final d in [
          [1, 0],
          [-1, 0],
          [0, 1],
          [0, -1],
          [1, 1],
          [1, -1],
          [-1, 1],
          [-1, -1]
        ]) {
          addRay(d[0], d[1]);
        }
        break;
      case 'N':
        for (final d in [
          [-2, -1],
          [-2, 1],
          [-1, -2],
          [-1, 2],
          [1, -2],
          [1, 2],
          [2, -1],
          [2, 1]
        ]) {
          final r = row + d[0];
          final c = col + d[1];
          if (inBounds(r, c)) {
            final t = _board[r * 8 + c];
            if (t.isEmpty || t[0] != color) moves.add(r * 8 + c);
          }
        }
        break;
      case 'K':
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final r = row + dr;
            final c = col + dc;
            if (inBounds(r, c)) {
              final t = _board[r * 8 + c];
              if (t.isEmpty || t[0] != color) moves.add(r * 8 + c);
            }
          }
        }
        break;
    }
    return moves;
  }

  void _onSquareTap(int idx) {
    if (_winner != null) return;
    final tapped = _board[idx];

    if (_selectedIdx != null && _validMoves.contains(idx)) {
      setState(() {
        final movingPiece = _board[_selectedIdx!];
        final captured = _board[idx];
        _board[idx] = movingPiece;
        _board[_selectedIdx!] = '';

        // Auto Queen promotion
        final row = idx ~/ 8;
        if (movingPiece == 'wP' && row == 0) _board[idx] = 'wQ';
        if (movingPiece == 'bP' && row == 7) _board[idx] = 'bQ';

        if (captured == 'wK') {
          _winner = 'Black Wins!';
        } else if (captured == 'bK') {
          _winner = 'White Wins!';
        } else {
          _turn = _turn == 'w' ? 'b' : 'w';
        }
        _selectedIdx = null;
        _validMoves = [];
      });
      _syncRoom();
      return;
    }

    if (tapped.isNotEmpty && tapped[0] == _turn) {
      setState(() {
        _selectedIdx = idx;
        _validMoves = _getMoves(idx);
      });
    } else {
      setState(() {
        _selectedIdx = null;
        _validMoves = [];
      });
    }
  }

  String _glyph(String piece) {
    return switch (piece) {
      'wK' => '♔',
      'wQ' => '♕',
      'wR' => '♖',
      'wB' => '♗',
      'wN' => '♘',
      'wP' => '♙',
      'bK' => '♚',
      'bQ' => '♛',
      'bR' => '♜',
      'bB' => '♝',
      'bN' => '♞',
      'bP' => '♟',
      _ => '',
    };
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
        title: const Text('Obsidian Chess',
            style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Online Room',
            icon: Icon(LucideIcons.wifi, color: primary, size: 20),
            onPressed: () async {
              final code = await GameRoomHelper.showRoomDialog(
                context: context,
                gameType: 'chess',
                userId: session?.userId ?? 'player',
                initialState: {'board': _board, 'turn': 'w', 'winner': null},
              );
              if (code != null) {
                setState(() => _roomCode = code);
                _listenRoom(code);
              }
            },
          ),
          IconButton(
            icon: const Icon(LucideIcons.rotateCcw, size: 20),
            onPressed: () {
              setState(_initBoard);
              _syncRoom();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          GameRoomHelper.roomBanner(context, _roomCode),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Text(
                _winner ?? (_turn == 'w' ? "White's Turn" : "Black's Turn"),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _winner != null ? primary : AppColors.textPrimary,
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: primary.withValues(alpha: 0.45), width: 2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 8,
                      ),
                      itemCount: 64,
                      itemBuilder: (context, idx) {
                        final r = idx ~/ 8;
                        final c = idx % 8;
                        final isDark = (r + c) % 2 == 1;
                        final isSel = _selectedIdx == idx;
                        final isValid = _validMoves.contains(idx);
                        final piece = _board[idx];
                        final isWhitePiece = piece.startsWith('w');

                        return GestureDetector(
                          onTap: () => _onSquareTap(idx),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSel
                                  ? primary.withValues(alpha: 0.55)
                                  : isDark
                                      ? AppColors.slate
                                      : const Color(0xFF2E2E34),
                              border: isValid
                                  ? Border.all(color: primary, width: 2)
                                  : null,
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (isValid && piece.isEmpty)
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: primary.withValues(alpha: 0.7),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                if (piece.isNotEmpty)
                                  Text(
                                    _glyph(piece),
                                    style: TextStyle(
                                      fontSize: 26,
                                      color: isWhitePiece
                                          ? Colors.white
                                          : const Color(0xFFF43F5E),
                                      shadows: const [
                                        Shadow(
                                          color: Colors.black54,
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
