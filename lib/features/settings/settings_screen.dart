import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/config/env.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _keyController = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _keyController.text = ref.read(aiSettingsProvider).customGeminiKey;
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(userSessionProvider);
    final currentTheme = ref.watch(themePresetProvider);
    final aiSettings = ref.watch(aiSettingsProvider);
    final primary = Theme.of(context).colorScheme.primary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Icon(LucideIcons.slidersHorizontal, color: primary, size: 22),
            const SizedBox(width: 10),
            const Text(
              'AMAYRA STUDIO',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // User Profile Card
        GlassCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: primary.withValues(alpha: 0.2),
                child: Icon(LucideIcons.user, color: primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session?.displayName ?? 'Guest',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '@${session?.userId ?? ''} • ${session?.roleTag ?? ''}',
                      style: TextStyle(
                        fontSize: 12,
                        color: primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(userSessionProvider.notifier).logout();
                  if (context.mounted) context.go('/login');
                },
                icon: const Icon(LucideIcons.logOut, size: 15),
                label: const Text('Switch'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Visual Themes
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(LucideIcons.palette, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Obsidian Glass Themes',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AmayraThemePreset.values.map((preset) {
                  final active = preset == currentTheme;
                  return ChoiceChip(
                    avatar: CircleAvatar(
                      radius: 8,
                      backgroundColor: preset.primary,
                    ),
                    label: Text(preset.label, style: const TextStyle(fontSize: 12)),
                    selected: active,
                    selectedColor: preset.primary.withValues(alpha: 0.28),
                    onSelected: (_) =>
                        ref.read(themePresetProvider.notifier).setTheme(preset),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // System-Wide Amit Bhondu Overlay
        GlassCard(
          child: Row(
            children: [
              Icon(LucideIcons.sparkles, color: primary, size: 20),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Amit Bhondu Everywhere',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Home screen aur dusre apps ke upar float karega',
                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  final granted =
                      await FlutterOverlayWindow.isPermissionGranted();
                  if (!granted) {
                    await FlutterOverlayWindow.requestPermission();
                    return;
                  }
                  final active = await FlutterOverlayWindow.isActive();
                  if (active) {
                    await FlutterOverlayWindow.closeOverlay();
                  } else {
                    await FlutterOverlayWindow.showOverlay(
                      height: 180,
                      width: 180,
                      enableDrag: true,
                      overlayTitle: 'Amit Bhondu',
                      overlayContent: 'AMAYRA Helper Active',
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.black,
                ),
                child: const Text('Toggle'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // AI Model & Key Override
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(LucideIcons.bot, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Gemini AI Configuration',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _StatusRow(
                label: 'Build Secret (GEMINI_API_KEY)',
                active: Env.hasGemini,
              ),
              const SizedBox(height: 6),
              _StatusRow(
                label: 'Supabase Backend (SUPABASE_URL)',
                active: Env.hasSupabase,
              ),
              const SizedBox(height: 14),
              const Text(
                'Model Selection',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: aiSettings.modelId,
                dropdownColor: AppColors.slate,
                items: const [
                  DropdownMenuItem(
                    value: 'gemini-3.5-flash-lite',
                    child: Text('Gemini 3.5 Flash Lite (Recommended)'),
                  ),
                  DropdownMenuItem(
                    value: 'gemini-3.5-flash',
                    child: Text('Gemini 3.5 Flash'),
                  ),
                  DropdownMenuItem(
                    value: 'gemini-2.5-flash',
                    child: Text('Gemini 2.5 Flash (Legacy)'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) {
                    ref.read(aiSettingsProvider.notifier).setModelId(val);
                  }
                },
              ),
              const SizedBox(height: 14),
              const Text(
                'Optional Local Gemini Key Override',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _keyController,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        hintText: 'AIza... (optional if set in GitHub)',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                            size: 18,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      ref
                          .read(aiSettingsProvider.notifier)
                          .setCustomGeminiKey(_keyController.text);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Gemini Key saved locally!')),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final bool active;

  const _StatusRow({required this.label, required this.active});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          active ? LucideIcons.circleCheck : LucideIcons.circleAlert,
          size: 15,
          color: active ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12),
          ),
        ),
        Text(
          active ? 'Connected' : 'Not Set',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
          ),
        ),
      ],
    );
  }
}
