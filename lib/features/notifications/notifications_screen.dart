import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/apple_emoji_text.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<MentionNotification> _items = [];
  bool _loading = true;
  int _filter = 0; // 0 = For Me, 1 = All

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await AmayraNotificationService.instance.loadNotifications();
    if (mounted) {
      setState(() {
        _items = list;
        _loading = false;
      });
    }
  }

  String _myRole(UserSession? session) {
    if (session == null) return '';
    if (session.isArya) return 'arya';
    if (session.isAmit) return 'amit';
    if (session.isRahul) return 'rahul';
    return session.userId;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(userSessionProvider);
    final myRole = _myRole(session);
    final primary = Theme.of(context).colorScheme.primary;

    final visible = _filter == 0
        ? _items.where((n) => n.targetUser == myRole).toList()
        : _items;

    return ObsidianScaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(CupertinoIcons.chevron_back, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Notification Vault',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(CupertinoIcons.refresh, size: 19),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('For Me', style: TextStyle(fontSize: 12)),
                  selected: _filter == 0,
                  selectedColor: primary.withValues(alpha: 0.25),
                  onSelected: (_) => setState(() => _filter = 0),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('All Alerts', style: TextStyle(fontSize: 12)),
                  selected: _filter == 1,
                  selectedColor: primary.withValues(alpha: 0.25),
                  onSelected: (_) => setState(() => _filter = 1),
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: visible.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Abhi koi mention notification nahi hai.\nJab bhi koi Amit, Arya ya Rahul ka naam lega, alert yahan save hoga!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final n = visible[i];
                      return GlassCard(
                        onTap: () async {
                          await AmayraNotificationService.instance
                              .markAsRead(n.id);
                          await _load();
                        },
                        borderColor: !n.isRead
                            ? primary.withValues(alpha: 0.55)
                            : AppColors.glassBorder,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: primary.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                CupertinoIcons.bell_fill,
                                size: 18,
                                color: primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'For @${n.targetUser} • From @${n.senderId}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: primary,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        DateFormat('d MMM, hh:mm a')
                                            .format(n.createdAt.toLocal()),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  AppleEmojiText(
                                    n.message,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                CupertinoIcons.trash,
                                size: 17,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: () async {
                                await AmayraNotificationService.instance
                                    .deleteNotification(n.id);
                                await _load();
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
