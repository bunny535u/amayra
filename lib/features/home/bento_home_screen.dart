import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../notifications/notifications_screen.dart';
import '../special/arya_special_screen.dart';

class BentoHomeScreen extends ConsumerWidget {
  final ValueChanged<int> onNavigateTab;

  const BentoHomeScreen({super.key, required this.onNavigateTab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(userSessionProvider);
    final primary = Theme.of(context).colorScheme.primary;
    final daysTogether =
        DateTime.now().difference(DateTime(2026, 11, 4)).inDays.clamp(0, 99999);

    final quickChips = [
      (label: 'Ask AMAYRA', icon: LucideIcons.sparkles, tab: 1),
      (label: 'Couple Quiz', icon: LucideIcons.heartHandshake, tab: 4),
      (label: 'Secret Vault', icon: LucideIcons.lock, tab: 2),
      (label: 'Friends GC', icon: LucideIcons.users, tab: 3),
      (label: 'Ludo & Chess', icon: LucideIcons.dices, tab: 4),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      children: [
        // Top Frosted Header
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          borderRadius: 20,
          child: Row(
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AMAYRA',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                    ),
                  ),
                  Text(
                    'Spatial Companion',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              ValueListenableBuilder<int>(
                valueListenable: AmayraNotificationService.instance.unreadCount,
                builder: (context, count, _) {
                  return InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.glassBorder),
                      ),
                      child: Badge(
                        isLabelVisible: count > 0,
                        label: Text(
                          '$count',
                          style: const TextStyle(fontSize: 10),
                        ),
                        backgroundColor: primary,
                        textColor: Colors.black,
                        child: Icon(
                          CupertinoIcons.bell_fill,
                          size: 16,
                          color: count > 0 ? primary : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: primary.withValues(alpha: 0.45)),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.22),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '@${session?.userId ?? 'guest'}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.06, end: 0),

        const SizedBox(height: 14),

        // Full-Width Hero Glass Card with Animated Waveform
        GlassCard(
          onTap: () => onNavigateTab(1),
          padding: const EdgeInsets.all(20),
          borderRadius: 24,
          borderColor: primary.withValues(alpha: 0.35),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(LucideIcons.sparkles, color: primary, size: 22),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(LucideIcons.arrowUpRight,
                        color: primary, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                session?.isArya == true
                    ? 'Hey Bebbe, Amayra is Online'
                    : session?.isAmit == true
                        ? 'Welcome Boss, Amayra Ready'
                        : 'Talk to AMAYRA AI',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Smart Hinglish companion, voice orb & personalized memory.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              // Subtle Animated Waveform Visual
              SizedBox(
                height: 28,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(18, (i) {
                    final h = 8.0 + ((i * 7) % 18);
                    return Container(
                      width: 4,
                      height: h,
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .scaleY(
                          begin: 0.45,
                          end: 1.15,
                          duration: Duration(milliseconds: 550 + (i % 5) * 140),
                        );
                  }),
                ),
              ),
            ],
          ),
        ).animate().fadeIn(delay: 80.ms, duration: 400.ms).slideY(begin: 0.08, end: 0),

        const SizedBox(height: 12),

        // 2-Column Split Bento Cards (Row 1)
        Row(
          children: [
            Expanded(
              child: GlassCard(
                onTap: () => onNavigateTab(2),
                padding: const EdgeInsets.all(16),
                borderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(LucideIcons.heart, color: primary, size: 22),
                    const SizedBox(height: 14),
                    Text(
                      '$daysTogether Days',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Memories Vault',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GlassCard(
                onTap: () => onNavigateTab(3),
                padding: const EdgeInsets.all(16),
                borderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(LucideIcons.messageCircle, color: primary, size: 22),
                    const SizedBox(height: 14),
                    const Text(
                      'Friends & GC',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'DMs & Requests',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ).animate().fadeIn(delay: 150.ms, duration: 400.ms).slideY(begin: 0.08, end: 0),

        const SizedBox(height: 12),

        // 2-Column Split Bento Cards (Row 2)
        Row(
          children: [
            Expanded(
              child: GlassCard(
                onTap: () => onNavigateTab(4),
                padding: const EdgeInsets.all(16),
                borderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(LucideIcons.gamepad2, color: primary, size: 22),
                    const SizedBox(height: 14),
                    const Text(
                      'Arcade',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Ludo, Chess & Quiz',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GlassCard(
                onTap: () => onNavigateTab(5),
                padding: const EdgeInsets.all(16),
                borderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(LucideIcons.slidersHorizontal,
                        color: primary, size: 22),
                    const SizedBox(height: 14),
                    const Text(
                      'Studio',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Themes & AI Model',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ).animate().fadeIn(delay: 200.ms, duration: 400.ms).slideY(begin: 0.08, end: 0),

        const SizedBox(height: 12),

        // Arya's Special Featured Card
        GlassCard(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AryaSpecialScreen()),
          ),
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          borderColor: primary.withValues(alpha: 0.35),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(CupertinoIcons.heart_fill, color: primary, size: 22),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Arya's Special",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Dil Ki Baat • 100 Reasons • NEET • Mood • Time Capsule',
                      style: TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight, size: 18, color: primary),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Horizontally Scrollable Quick-Action Pill Chips
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: quickChips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final chip = quickChips[i];
              return GlassCard(
                onTap: () => onNavigateTab(chip.tab),
                borderRadius: 999,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(chip.icon, size: 15, color: primary),
                    const SizedBox(width: 7),
                    Text(
                      chip.label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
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
