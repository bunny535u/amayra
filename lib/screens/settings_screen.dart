import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/chat_models.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  final StorageService storage;
  final ValueChanged<ThemeMode> onThemeChanged;
  final VoidCallback onSettingsUpdated;

  const SettingsScreen({
    super.key,
    required this.storage,
    required this.onThemeChanged,
    required this.onSettingsUpdated,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _apiKeyController;
  bool _obscureKey = true;
  late String _selectedModel;
  late String _selectedPersona;
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _apiKeyController = TextEditingController(text: widget.storage.apiKey);
    _selectedModel = widget.storage.selectedModel;
    _selectedPersona = widget.storage.selectedPersona;
    _themeMode = widget.storage.themeMode;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _saveApiKey() async {
    HapticFeedback.lightImpact();
    await widget.storage.setApiKey(_apiKeyController.text);
    widget.onSettingsUpdated();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _apiKeyController.text.trim().isEmpty
              ? 'API key removed'
              : 'Gemini API key saved securely on device',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _SectionHeader(title: 'Gemini API Key'),
          Card(
            elevation: 0,
            color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.4)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _apiKeyController,
                    obscureText: _obscureKey,
                    decoration: InputDecoration(
                      labelText: 'API Key',
                      hintText: 'AIzaSy...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureKey
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Stored locally on your phone only. Get a free key from Google AI Studio (aistudio.google.com).',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: _saveApiKey,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('Save Key'),
                      ),
                      const SizedBox(width: 8),
                      if (_apiKeyController.text.isNotEmpty)
                        TextButton(
                          onPressed: () {
                            _apiKeyController.clear();
                            _saveApiKey();
                          },
                          child: const Text('Clear'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: 'Default Model'),
          ...GeminiModelOption.all.map((m) {
            final selected = m.id == _selectedModel;
            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              color: selected
                  ? cs.primaryContainer.withValues(alpha: 0.45)
                  : cs.surfaceContainerHighest.withValues(alpha: 0.3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: selected
                      ? cs.primary
                      : cs.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                title: Text(
                  '${m.label}  (${m.id})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(m.subtitle),
                trailing: selected
                    ? Icon(Icons.check_circle, color: cs.primary)
                    : const Icon(Icons.circle_outlined),
                onTap: () async {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedModel = m.id);
                  await widget.storage.setSelectedModel(m.id);
                  widget.onSettingsUpdated();
                },
              ),
            );
          }),
          const SizedBox(height: 20),
          _SectionHeader(title: 'Amayra Persona'),
          ...AmayraPersona.all.map((p) {
            final selected = p.id == _selectedPersona;
            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              color: selected
                  ? cs.primaryContainer.withValues(alpha: 0.45)
                  : cs.surfaceContainerHighest.withValues(alpha: 0.3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: selected
                      ? cs.primary
                      : cs.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                title: Text(
                  p.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(p.description),
                trailing: selected
                    ? Icon(Icons.check_circle, color: cs.primary)
                    : const Icon(Icons.circle_outlined),
                onTap: () async {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedPersona = p.id);
                  await widget.storage.setSelectedPersona(p.id);
                  widget.onSettingsUpdated();
                },
              ),
            );
          }),
          const SizedBox(height: 20),
          _SectionHeader(title: 'Appearance'),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text('OLED Dark'),
                icon: Icon(Icons.dark_mode_outlined),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text('Light'),
                icon: Icon(Icons.light_mode_outlined),
              ),
              ButtonSegment(
                value: ThemeMode.system,
                label: Text('System'),
                icon: Icon(Icons.phone_android_outlined),
              ),
            ],
            selected: {_themeMode},
            onSelectionChanged: (val) async {
              HapticFeedback.selectionClick();
              final mode = val.first;
              setState(() => _themeMode = mode);
              await widget.storage.setThemeMode(mode);
              widget.onThemeChanged(mode);
            },
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
      ),
    );
  }
}
