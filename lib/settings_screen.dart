import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'cache_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';
import 'admin_screen.dart';
import 'about_us_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _updateAvailable = false;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    final hasUpdate = await CacheService.checkForBundleUpdate();
    if (mounted) {
      setState(() => _updateAvailable = hasUpdate);
    }
  }

  Future<void> _handleDownload() async {
    setState(() => _isDownloading = true);
    try {
      await CacheService.downloadDatabaseBundle();
      if (mounted) {
        setState(() {
          _updateAvailable = false;
          _isDownloading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All data downloaded successfully! ✅'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDownloading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // Profile Card
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: theme.primaryColor.withOpacity(0.2),
                    child: Icon(Icons.person_rounded, size: 40, color: theme.primaryColor),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    user?.email ?? 'Guest User',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'UID: ${user?.uid ?? "N/A"}',
                    style: TextStyle(fontSize: 12, color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Offline Database
          const Text('OFFLINE DATABASE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.grey)),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              leading: Badge(
                isLabelVisible: _updateAvailable,
                backgroundColor: Colors.redAccent,
                child: Icon(Icons.cloud_download_rounded, color: theme.primaryColor, size: 28),
              ),
              title: const Text('Download Database', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(_updateAvailable ? 'Update available!' : 'Up to date', style: TextStyle(color: _updateAvailable ? Colors.redAccent : Colors.grey)),
              trailing: _isDownloading 
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chevron_right_rounded),
              onTap: _isDownloading ? null : _handleDownload,
            ),
          ),
          const SizedBox(height: 24),

          // Preferences
          const Text('PREFERENCES', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.grey)),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  leading: Icon(theme.brightness == Brightness.dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded, color: theme.primaryColor, size: 28),
                  title: const Text('Theme Mode', style: TextStyle(fontWeight: FontWeight.bold)),
                  trailing: ValueListenableBuilder<ThemeMode>(
                    valueListenable: themeNotifier,
                    builder: (context, currentMode, _) {
                      return SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded)),
                          ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded)),
                          ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.settings_suggest_rounded)),
                        ],
                        selected: {currentMode},
                        onSelectionChanged: (Set<ThemeMode> newSelection) async {
                          final mode = newSelection.first;
                          themeNotifier.value = mode;
                          final prefs = await SharedPreferences.getInstance();
                          if (mode == ThemeMode.light) await prefs.setString('theme_mode', 'light');
                          else if (mode == ThemeMode.dark) await prefs.setString('theme_mode', 'dark');
                          else await prefs.remove('theme_mode');
                        },
                      );
                    }
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  leading: const Icon(Icons.restart_alt_rounded, color: Colors.redAccent, size: 28),
                  title: const Text('Reset All Progress', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
                  subtitle: const Text('Wipes local quiz progress', style: TextStyle(color: Colors.grey)),
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        backgroundColor: theme.cardColor,
                        title: const Text('Reset Progress?'),
                        content: const Text('Are you sure you want to wipe all your local quiz progress? This action cannot be undone.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(context);
                              final prefs = await SharedPreferences.getInstance();
                              final keys = prefs.getKeys().toList();
                              for (String key in keys) {
                                if (key.startsWith('progress_') || key.startsWith('quiz_progress_') || key.startsWith('incorrect_') || key.startsWith('spaced_rep_')) {
                                  await prefs.remove(key);
                                }
                              }
                              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('All progress reset.'), backgroundColor: Colors.redAccent));
                            },
                            child: const Text('Reset', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          
          FutureBuilder<bool>(
            future: () async {
              final user = FirebaseAuth.instance.currentUser;
              if (user == null) return false;
              try {
                final doc = await FirebaseFirestore.instance.collection('admin_users').doc(user.uid).get();
                return doc.exists;
              } catch (_) {
                return false;
              }
            }(),
            builder: (context, snapshot) {
              if (snapshot.data != true) return const SizedBox();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ADMINISTRATION', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.grey)),
                  const SizedBox(height: 12),
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                      leading: Icon(Icons.admin_panel_settings_rounded, color: theme.primaryColor, size: 28),
                      title: Text('Admin Console', style: TextStyle(fontWeight: FontWeight.bold, color: theme.primaryColor)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                         Navigator.push(context, MaterialPageRoute(builder: (context) => const AdminScreen()));
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              );
            },
          ),

          // App Info
          const Text('APP INFO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.grey)),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              leading: Icon(Icons.info_outline_rounded, color: theme.primaryColor, size: 28),
              title: const Text('About Us', style: TextStyle(fontWeight: FontWeight.bold)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (context) => const AboutUsScreen()));
              },
            ),
          ),
          const SizedBox(height: 24),

          // Account
          const Text('ACCOUNT', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.grey)),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              leading: const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 28),
              title: const Text('Log Out', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    backgroundColor: theme.cardColor,
                    title: const Text('Log Out'),
                    content: const Text('Are you sure you want to log out?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
                      TextButton(
                        onPressed: () async {
                          Navigator.pop(context);
                          await FirebaseAuth.instance.signOut();
                        },
                        child: const Text('Log Out', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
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
