import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';

class MemoryItem {
  final String id;
  final String title;
  final String caption;
  final DateTime date;
  final String mood;
  final String createdBy;
  final bool isSecret;

  MemoryItem({
    required this.id,
    required this.title,
    required this.caption,
    required this.date,
    required this.mood,
    required this.createdBy,
    this.isSecret = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'caption': caption,
        'memory_date': DateFormat('yyyy-MM-dd').format(date),
        'mood_tag': mood,
        'created_by': createdBy,
        'is_secret': isSecret,
      };

  factory MemoryItem.fromJson(Map<String, dynamic> map) => MemoryItem(
        id: map['id'].toString(),
        title: map['title'] ?? '',
        caption: map['caption'] ?? '',
        date: DateTime.tryParse(map['memory_date'] ?? '') ?? DateTime.now(),
        mood: map['mood_tag'] ?? 'Love',
        createdBy: map['created_by'] ?? 'amit',
        isSecret: map['is_secret'] ?? false,
      );
}

class BucketItem {
  final String id;
  final String title;
  final String category;
  final bool isDone;
  final String addedBy;

  BucketItem({
    required this.id,
    required this.title,
    required this.category,
    required this.isDone,
    required this.addedBy,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'is_done': isDone,
        'added_by': addedBy,
      };

  factory BucketItem.fromJson(Map<String, dynamic> map) => BucketItem(
        id: map['id'].toString(),
        title: map['title'] ?? '',
        category: map['category'] ?? 'Dream',
        isDone: map['is_done'] ?? false,
        addedBy: map['added_by'] ?? 'amit',
      );
}

class MemoriesScreen extends ConsumerStatefulWidget {
  const MemoriesScreen({super.key});

  @override
  ConsumerState<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends ConsumerState<MemoriesScreen> {
  int _tab = 0; // 0 = Timeline, 1 = Secret Vault, 2 = Bucket List
  bool _vaultUnlocked = false;
  final _pinController = TextEditingController();

  List<MemoryItem> _memories = [];
  List<BucketItem> _bucket = [];

  static final List<MemoryItem> _defaultMemories = [
    MemoryItem(
      id: 'seed_1',
      title: 'Pehli Mulaqat • Only Good Bacche GC',
      caption:
          '13 October 2026 — Rahul ke Snapchat group chat me Amit aur Arya ki pehli baat hui. Wahin se kahani shuru hui.',
      date: DateTime(2026, 10, 13),
      mood: 'First Meet',
      createdBy: 'amit',
    ),
    MemoryItem(
      id: 'seed_2',
      title: 'First "I Love You" & Biwi Dialogue',
      caption:
          '3 November 2026 ki raat — Amit ne pehli baar "I love you" bola aur kaha: "Jab bhi koi puche tu Amit ki kaun hai, proudly bolna biwi hu mai uski."',
      date: DateTime(2026, 11, 3),
      mood: 'Iconic Night',
      createdBy: 'amit',
    ),
    MemoryItem(
      id: 'seed_3',
      title: 'Official Relationship Day',
      caption:
          '4 November 2026 — Officially Amit & Arya forever. Har din ek nayi memory.',
      date: DateTime(2026, 11, 4),
      mood: 'Anniversary',
      createdBy: 'arya',
    ),
    MemoryItem(
      id: 'seed_secret_1',
      title: 'Note for Bebbe (Arya)',
      caption:
          'Chahe NEET ke lectures kitne bhi tough lagein, Amit aur Amayra hamesha tumhare sath hain. Future Doctor & Amit ki Biwi!',
      date: DateTime(2026, 11, 4),
      mood: 'Love Letter',
      createdBy: 'amit',
      isSecret: true,
    ),
  ];

  static final List<BucketItem> _defaultBucket = [
    BucketItem(
      id: 'b_1',
      title: 'NEET crack karke MBBS Abroad celebration',
      category: 'Dream',
      isDone: false,
      addedBy: 'arya',
    ),
    BucketItem(
      id: 'b_2',
      title: 'Wednesday morning Aloo Paratha date together',
      category: 'Food',
      isDone: false,
      addedBy: 'amit',
    ),
    BucketItem(
      id: 'b_3',
      title: 'Long late-night drive with favorite playlist',
      category: 'Travel',
      isDone: false,
      addedBy: 'amit',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final memRaw = prefs.getString('memories_cache');
    final bRaw = prefs.getString('bucket_cache');

    List<MemoryItem> loadedMem = List.of(_defaultMemories);
    List<BucketItem> loadedBucket = List.of(_defaultBucket);

    if (memRaw != null) {
      try {
        loadedMem = (jsonDecode(memRaw) as List)
            .map((e) => MemoryItem.fromJson(e))
            .toList();
      } catch (_) {}
    }
    if (bRaw != null) {
      try {
        loadedBucket = (jsonDecode(bRaw) as List)
            .map((e) => BucketItem.fromJson(e))
            .toList();
      } catch (_) {}
    }

    final sb = supabaseOrNull;
    if (sb != null) {
      try {
        final memRows = await sb
            .from('memories')
            .select()
            .order('memory_date', ascending: false);
        if ((memRows as List).isNotEmpty) {
          loadedMem = memRows.map((e) => MemoryItem.fromJson(e)).toList();
        }
        final bRows = await sb
            .from('bucket_list')
            .select()
            .order('created_at', ascending: false);
        if ((bRows as List).isNotEmpty) {
          loadedBucket = bRows.map((e) => BucketItem.fromJson(e)).toList();
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _memories = loadedMem;
        _bucket = loadedBucket;
      });
    }
  }

  Future<void> _saveCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'memories_cache',
      jsonEncode(_memories.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'bucket_cache',
      jsonEncode(_bucket.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _addMemoryDialog({bool isSecret = false}) async {
    final titleCtrl = TextEditingController();
    final captionCtrl = TextEditingController();
    String mood = isSecret ? 'Love Letter' : 'Special';
    final session = ref.read(userSessionProvider);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.slate,
        title: Text(isSecret ? 'Add Secret Note' : 'Add New Memory'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(hintText: 'Memory Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: captionCtrl,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Story / Caption...'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              final item = MemoryItem(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                title: titleCtrl.text.trim(),
                caption: captionCtrl.text.trim(),
                date: DateTime.now(),
                mood: mood,
                createdBy: session?.userId ?? 'amit',
                isSecret: isSecret,
              );
              setState(() => _memories.insert(0, item));
              await _saveCache();

              final sb = supabaseOrNull;
              if (sb != null) {
                try {
                  await sb.from('memories').insert({
                    'title': item.title,
                    'caption': item.caption,
                    'memory_date': DateFormat('yyyy-MM-dd').format(item.date),
                    'mood_tag': item.mood,
                    'created_by': item.createdBy,
                    'is_secret': item.isSecret,
                  });
                } catch (_) {}
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _addBucketDialog() async {
    final ctrl = TextEditingController();
    final session = ref.read(userSessionProvider);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.slate,
        title: const Text('Add Bucket List Goal'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'e.g. Ladakh Trip Together'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              final item = BucketItem(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                title: ctrl.text.trim(),
                category: 'Together',
                isDone: false,
                addedBy: session?.userId ?? 'amit',
              );
              setState(() => _bucket.insert(0, item));
              await _saveCache();

              final sb = supabaseOrNull;
              if (sb != null) {
                try {
                  await sb.from('bucket_list').insert({
                    'title': item.title,
                    'category': item.category,
                    'is_done': false,
                    'added_by': item.addedBy,
                  });
                } catch (_) {}
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  int _daysSince(DateTime date) {
    final diff = DateTime.now().difference(date).inDays;
    return diff >= 0 ? diff : 0;
  }

  int _daysUntilBirthday() {
    final now = DateTime.now();
    var nextBday = DateTime(now.year, 9, 26);
    if (nextBday.isBefore(DateTime(now.year, now.month, now.day))) {
      nextBday = DateTime(now.year + 1, 9, 26);
    }
    return nextBday.difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final publicMemories = _memories.where((m) => !m.isSecret).toList();
    final secretMemories = _memories.where((m) => m.isSecret).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Icon(LucideIcons.heart, color: primary, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AMIT & ARYA VAULT',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      'Since 13 Oct 2026 • Official 4 Nov 2026',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  if (_tab == 2) {
                    _addBucketDialog();
                  } else if (_tab == 1 && _vaultUnlocked) {
                    _addMemoryDialog(isSecret: true);
                  } else {
                    _addMemoryDialog(isSecret: false);
                  }
                },
                icon: Icon(LucideIcons.plus, color: primary),
              ),
            ],
          ),
        ),

        // Milestone Cards
        SizedBox(
          height: 92,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _MilestoneCard(
                icon: LucideIcons.sparkles,
                title: 'Together Days',
                value: '${_daysSince(DateTime(2026, 11, 4))} Days',
                accent: primary,
              ),
              const SizedBox(width: 10),
              _MilestoneCard(
                icon: LucideIcons.messageSquareHeart,
                title: 'First Meet',
                value: '${_daysSince(DateTime(2026, 10, 13))} Days Ago',
                accent: const Color(0xFF8B5CF6),
              ),
              const SizedBox(width: 10),
              _MilestoneCard(
                icon: LucideIcons.cake,
                title: "Arya's Birthday",
                value: '${_daysUntilBirthday()} Days Left',
                accent: const Color(0xFFF59E0B),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Sub-tab Switcher
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _SubTab(
                label: 'Timeline',
                icon: LucideIcons.calendar,
                active: _tab == 0,
                accent: primary,
                onTap: () => setState(() => _tab = 0),
              ),
              const SizedBox(width: 8),
              _SubTab(
                label: 'Secret Vault',
                icon: _vaultUnlocked ? LucideIcons.lockOpen : LucideIcons.lock,
                active: _tab == 1,
                accent: primary,
                onTap: () => setState(() => _tab = 1),
              ),
              const SizedBox(width: 8),
              _SubTab(
                label: 'Bucket List',
                icon: LucideIcons.checkCheck,
                active: _tab == 2,
                accent: primary,
                onTap: () => setState(() => _tab = 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        Expanded(
          child: _tab == 0
              ? ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: publicMemories.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final m = publicMemories[i];
                    return GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: primary.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  m.mood,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: primary,
                                  ),
                                ),
                              ),
                              Text(
                                DateFormat('d MMM yyyy').format(m.date),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            m.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (m.caption.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              m.caption,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                )
              : _tab == 1
                  ? (_vaultUnlocked
                      ? ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: secretMemories.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final m = secretMemories[i];
                            return GlassCard(
                              borderColor: primary.withValues(alpha: 0.4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(LucideIcons.heartHandshake,
                                          size: 16, color: primary),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          m.title,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    m.caption,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.45,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        )
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: GlassCard(
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.lock,
                                      size: 32, color: primary),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Secret Biwi Vault',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Hint: Anniversary Date (0411)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextField(
                                    controller: _pinController,
                                    obscureText: true,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    decoration: const InputDecoration(
                                      hintText: 'Enter 4-digit PIN',
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  ElevatedButton(
                                    onPressed: () {
                                      if (_pinController.text.trim() == '0411') {
                                        setState(() => _vaultUnlocked = true);
                                      } else {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('Galat PIN! Hint: 0411'),
                                          ),
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primary,
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('Unlock Vault'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: _bucket.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final item = _bucket[i];
                        return GlassCard(
                          onTap: () async {
                            final updated = BucketItem(
                              id: item.id,
                              title: item.title,
                              category: item.category,
                              isDone: !item.isDone,
                              addedBy: item.addedBy,
                            );
                            setState(() => _bucket[i] = updated);
                            await _saveCache();
                          },
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Icon(
                                item.isDone
                                    ? LucideIcons.circleCheck
                                    : LucideIcons.circle,
                                color: item.isDone
                                    ? primary
                                    : AppColors.textSecondary,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 14,
                                    decoration: item.isDone
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: item.isDone
                                        ? AppColors.textSecondary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '@${item.addedBy}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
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

class _MilestoneCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color accent;

  const _MilestoneCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      borderColor: accent.withValues(alpha: 0.35),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _SubTab({
    required this.label,
    required this.icon,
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
          decoration: BoxDecoration(
            color: active
                ? accent.withValues(alpha: 0.20)
                : AppColors.slate.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? accent : AppColors.glassBorder,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: active ? accent : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
