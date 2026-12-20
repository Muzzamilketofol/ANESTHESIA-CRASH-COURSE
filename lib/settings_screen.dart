import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'about_us_screen.dart';
import 'admin_screen.dart';
import 'cache_service.dart';
import 'main.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Future<bool> _isAdmin;
  bool _updateAvailable = false;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _isAdmin = _loadAdminStatus();
    _checkForUpdate();
  }

  Future<bool> _loadAdminStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    try {
      return (await FirebaseFirestore.instance
              .collection('admin_users')
              .doc(user.uid)
              .get())
          .exists;
    } catch (_) {
      return false;
    }
  }

  Future<void> _checkForUpdate() async {
    final available = await CacheService.checkForBundleUpdate();
    if (mounted) setState(() => _updateAvailable = available);
  }

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleDownload() async {
    setState(() => _isDownloading = true);
    try {
      await CacheService.downloadDatabaseBundle();
      if (!mounted) return;
      setState(() => _updateAvailable = false);
      _notify('Question bank downloaded to this device.');
    } catch (_) {
      _notify(
        'The download could not finish. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _chooseAppearance() async {
    final mode = await showDialog<ThemeMode>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Appearance'),
        children: [
          for (final option in ThemeMode.values)
            ListTile(
              title: Text(_appearanceLabel(option)),
              trailing: option == themeNotifier.value
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.pop(context, option),
            ),
        ],
      ),
    );
    if (!mounted || mode == null) return;
    themeNotifier.value = mode;
    final prefs = await SharedPreferences.getInstance();
    if (mode == ThemeMode.system) {
      await prefs.remove('theme_mode');
    } else {
      await prefs.setString('theme_mode', mode.name);
    }
  }

  String _appearanceLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Match device',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  Future<bool> _confirm(String title, String message, String action) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _resetProgress() async {
    if (!await _confirm(
      'Reset study progress?',
      'Saved sessions and review history on this device will be removed.',
      'Reset',
    ))
      return;
    final prefs = await SharedPreferences.getInstance();
    const prefixes = [
      'progress_',
      'quiz_progress_',
      'incorrect_',
      'spaced_rep_',
    ];
    for (final key in prefs.getKeys().where(
      (key) => prefixes.any(key.startsWith),
    )) {
      await prefs.remove(key);
    }
    _notify('Study progress reset.');
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                        child: const Icon(Icons.person_outline),
                      ),
                      title: Text(user?.email ?? 'Guest session'),
                      subtitle: Text(
                        user?.isAnonymous == false
                            ? 'Signed in'
                            : 'Studying as a guest',
                      ),
                    ),
                  ),
                  const _SettingsHeading('Downloads'),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.download_outlined),
                      title: Text(
                        _updateAvailable
                            ? 'Update question bank'
                            : 'Download question bank',
                      ),
                      subtitle: Text(
                        _isDownloading
                            ? 'Downloading…'
                            : 'Save questions on this device.',
                      ),
                      trailing: _isDownloading
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: _isDownloading ? null : _handleDownload,
                    ),
                  ),
                  const _SettingsHeading('Preferences'),
                  Card(
                    child: ValueListenableBuilder<ThemeMode>(
                      valueListenable: themeNotifier,
                      builder: (_, mode, _) => ListTile(
                        leading: const Icon(Icons.contrast_outlined),
                        title: const Text('Appearance'),
                        subtitle: Text(_appearanceLabel(mode)),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _chooseAppearance,
                      ),
                    ),
                  ),
                  const _SettingsHeading('Support'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.info_outline_rounded),
                          title: const Text('About the app'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AboutUsScreen(),
                            ),
                          ),
                        ),
                        FutureBuilder<bool>(
                          future: _isAdmin,
                          builder: (context, snapshot) => snapshot.data == true
                              ? ListTile(
                                  leading: const Icon(
                                    Icons.admin_panel_settings_outlined,
                                  ),
                                  title: const Text('Admin console'),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const AdminScreen(),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                  const _SettingsHeading('Account and progress'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.restart_alt_rounded,
                            color: colors.error,
                          ),
                          title: const Text('Reset study progress'),
                          onTap: _resetProgress,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.logout_rounded),
                          title: const Text('Sign out'),
                          onTap: () async {
                            if (await _confirm(
                              'Sign out?',
                              'You’ll return to the sign-in screen.',
                              'Sign out',
                            )) {
                              await FirebaseAuth.instance.signOut();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );
}
