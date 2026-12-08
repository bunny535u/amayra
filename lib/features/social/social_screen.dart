import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import 'chat_room_screen.dart';

class SocialScreen extends ConsumerStatefulWidget {
  const SocialScreen({super.key});

  @override
  ConsumerState<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends ConsumerState<SocialScreen> {
  int _tab = 0; // 0 = Chats/Groups, 1 = Friends, 2 = Add & Requests
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _searchResults = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _searchUsers('');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final sb = supabaseOrNull;
    final session = ref.read(userSessionProvider);
    if (sb == null || session == null) return;

    setState(() => _loading = true);
    try {
      final memberRows = await sb
          .from('conversation_members')
          .select('conversation_id, conversations(*)')
          .eq('user_id', session.userId);

      final convs = <Map<String, dynamic>>[];
      for (final row in (memberRows as List)) {
        if (row['conversations'] != null) {
          convs.add(Map<String, dynamic>.from(row['conversations']));
        }
      }

      final reqRows = await sb
          .from('friend_requests')
          .select()
          .or('sender_id.eq.${session.userId},receiver_id.eq.${session.userId}')
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _conversations = convs;
          _requests = List<Map<String, dynamic>>.from(reqRows);
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _searchUsers(String query) async {
    final sb = supabaseOrNull;
    final session = ref.read(userSessionProvider);
    if (sb == null || session == null) return;
    final q = query.trim().toLowerCase().replaceAll('@', '');
    try {
      final rows = q.isEmpty
          ? await sb
              .from('profiles')
              .select()
              .neq('user_id', session.userId)
              .order('last_seen', ascending: false)
              .limit(25)
          : await sb
              .from('profiles')
              .select()
              .or('user_id.ilike.%$q%,display_name.ilike.%$q%')
              .neq('user_id', session.userId)
              .limit(25);
      if (mounted) {
        setState(() {
          _searchResults = List<Map<String, dynamic>>.from(rows);
        });
      }
    } catch (_) {}
  }

  Future<void> _sendFriendRequest(String receiverId) async {
    final sb = supabaseOrNull;
    final session = ref.read(userSessionProvider);
    if (sb == null || session == null) return;
    try {
      await sb.from('friend_requests').upsert({
        'sender_id': session.userId,
        'receiver_id': receiverId,
        'status': 'pending',
      });
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('@$receiverId ko Friend Request bhej di!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _respondRequest(String id, String status) async {
    final sb = supabaseOrNull;
    if (sb == null) return;
    try {
      await sb.from('friend_requests').update({'status': status}).eq('id', id);
      await _refresh();
    } catch (_) {}
  }

  Future<void> _openOrCreateDm(String friendId) async {
    final sb = supabaseOrNull;
    final session = ref.read(userSessionProvider);
    if (sb == null || session == null) return;

    try {
      final conv = await sb
          .from('conversations')
          .insert({
            'name': '${session.userId} & $friendId',
            'is_group': false,
            'created_by': session.userId,
          })
          .select()
          .single();

      await sb.from('conversation_members').insert([
        {'conversation_id': conv['id'], 'user_id': session.userId},
        {'conversation_id': conv['id'], 'user_id': friendId},
      ]);

      await _refresh();
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: conv['id'],
            title: '@$friendId',
            isGroup: false,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _createGroupDialog(List<String> friends) async {
    final nameCtrl = TextEditingController();
    final selected = <String>{};

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: AppColors.slate,
          title: const Text('Create Group Chat'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Group Name (e.g. Only Good Bacche GC)',
                  ),
                ),
                const SizedBox(height: 12),
                if (friends.isEmpty)
                  const Text(
                    'Pehle friends add karo ya group bina members ke banao',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  )
                else
                  ...friends.map((f) => CheckboxListTile(
                        title: Text('@$f'),
                        value: selected.contains(f),
                        onChanged: (v) {
                          setModalState(() {
                            if (v == true) {
                              selected.add(f);
                            } else {
                              selected.remove(f);
                            }
                          });
                        },
                      )),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final sb = supabaseOrNull;
                final session = ref.read(userSessionProvider);
                if (sb == null ||
                    session == null ||
                    nameCtrl.text.trim().isEmpty) {
                  return;
                }
                final conv = await sb
                    .from('conversations')
                    .insert({
                      'name': nameCtrl.text.trim(),
                      'is_group': true,
                      'created_by': session.userId,
                    })
                    .select()
                    .single();
                final members = [
                  {'conversation_id': conv['id'], 'user_id': session.userId},
                  ...selected.map(
                      (f) => {'conversation_id': conv['id'], 'user_id': f}),
                ];
                await sb.from('conversation_members').insert(members);
                await _refresh();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(userSessionProvider);
    final sb = supabaseOrNull;
    final primary = Theme.of(context).colorScheme.primary;

    final friends = <String>[];
    final incoming = <Map<String, dynamic>>[];

    if (session != null) {
      for (final r in _requests) {
        if (r['status'] == 'accepted') {
          final other = r['sender_id'] == session.userId
              ? r['receiver_id']
              : r['sender_id'];
          if (!friends.contains(other)) friends.add(other);
        } else if (r['status'] == 'pending' &&
            r['receiver_id'] == session.userId) {
          incoming.add(r);
        }
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Icon(LucideIcons.users, color: primary, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FRIENDS & GROUPS',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      'User ID se connect karo, DMs & Groups banao',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (sb != null) ...[
                IconButton(
                  onPressed: _refresh,
                  icon: const Icon(LucideIcons.refreshCw, size: 19),
                ),
                IconButton(
                  onPressed: () => _createGroupDialog(friends),
                  icon: Icon(LucideIcons.plus, color: primary),
                  tooltip: 'New Group',
                ),
              ],
            ],
          ),
        ),
        if (sb == null)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: GlassCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.database, size: 34, color: primary),
                      const SizedBox(height: 12),
                      const Text(
                        'Supabase Connect Nahi Hai',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Real-time Friend Requests, DMs aur Group Chats ke liye GitHub Secrets me SUPABASE_URL aur SUPABASE_ANON_KEY add karke build karo.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _SocialTab(
                  label: 'Chats (${_conversations.length})',
                  active: _tab == 0,
                  accent: primary,
                  onTap: () => setState(() => _tab = 0),
                ),
                const SizedBox(width: 8),
                _SocialTab(
                  label: 'Friends (${friends.length})',
                  active: _tab == 1,
                  accent: primary,
                  onTap: () => setState(() => _tab = 1),
                ),
                const SizedBox(width: 8),
                _SocialTab(
                  label: 'Find (${incoming.length})',
                  active: _tab == 2,
                  accent: primary,
                  onTap: () => setState(() => _tab = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _tab == 0
                ? (_conversations.isEmpty
                    ? const Center(
                        child: Text(
                          'Koi chat nahi hai. Friends add karke chat ya group start karo!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _conversations.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final c = _conversations[i];
                          final isGrp = c['is_group'] == true;
                          return GlassCard(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatRoomScreen(
                                  conversationId: c['id'],
                                  title: c['name'] ?? 'Chat',
                                  isGroup: isGrp,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor:
                                      primary.withValues(alpha: 0.18),
                                  child: Icon(
                                    isGrp
                                        ? LucideIcons.users
                                        : LucideIcons.messageCircle,
                                    color: primary,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c['name'] ?? 'Conversation',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        isGrp ? 'Group Chat' : 'Direct Chat',
                                        style: const TextStyle(
                                          fontSize: 11,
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
                      ))
                : _tab == 1
                    ? (friends.isEmpty
                        ? const Center(
                            child: Text(
                              'Abhi koi friend nahi hai. Find tab se search karo!',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: friends.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final f = friends[i];
                              return GlassCard(
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor:
                                          primary.withValues(alpha: 0.18),
                                      child: Icon(LucideIcons.user,
                                          color: primary, size: 18),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        '@$f',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      onPressed: () => _openOrCreateDm(f),
                                      icon: const Icon(
                                          LucideIcons.messageCircle,
                                          size: 15),
                                      label: const Text('Chat'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: primary,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ))
                    : ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          TextField(
                            controller: _searchController,
                            onChanged: _searchUsers,
                            decoration: const InputDecoration(
                              hintText: 'User ID search karo (e.g. arya, rahul)',
                              prefixIcon: Icon(LucideIcons.search, size: 18),
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (incoming.isNotEmpty) ...[
                            const Text(
                              'Incoming Requests',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...incoming.map((r) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: GlassCard(
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '@${r['sender_id']}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(LucideIcons.check,
                                              color: Color(0xFF10B981)),
                                          onPressed: () => _respondRequest(
                                              r['id'], 'accepted'),
                                        ),
                                        IconButton(
                                          icon: const Icon(LucideIcons.x,
                                              color: Color(0xFFF43F5E)),
                                          onPressed: () => _respondRequest(
                                              r['id'], 'declined'),
                                        ),
                                      ],
                                    ),
                                  ),
                                )),
                            const SizedBox(height: 12),
                          ],
                          ..._searchResults.map((u) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: GlassCard(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              u['display_name'] ?? u['user_id'],
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700),
                                            ),
                                            Text(
                                              '@${u['user_id']} • ${u['role_tag'] ?? 'Friend'}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      ElevatedButton.icon(
                                        onPressed: () =>
                                            _sendFriendRequest(u['user_id']),
                                        icon: const Icon(LucideIcons.userPlus,
                                            size: 15),
                                        label: const Text('Add'),
                                      ),
                                    ],
                                  ),
                                ),
                              )),
                        ],
                      ),
          ),
        ],
      ],
    );
  }
}

class _SocialTab extends StatelessWidget {
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _SocialTab({
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? accent.withValues(alpha: 0.2)
                : AppColors.slate.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? accent : AppColors.glassBorder,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
