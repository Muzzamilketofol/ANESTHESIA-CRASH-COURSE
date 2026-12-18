import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  Future<void> _launchEmail() async {
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: 'anesthesiacrashcourse@gmail.com',
      queryParameters: {
        'subject': 'Feedback for Anesthesia Crash Course',
      },
    );
    try {
      if (!await launchUrl(emailLaunchUri)) {
        debugPrint('Could not launch email');
      }
    } catch (e) {
      debugPrint('Error launching email: $e');
    }
  }

  Widget _buildDeveloperCard({
    required BuildContext context,
    required String name,
    required String role,
    required String bio,
    required bool isDark,
    String? instagramHandle,
  }) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.dividerColor.withOpacity(0.1), width: 1),
      ),
      color: isDark ? const Color(0xFF112240) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: theme.primaryColor.withOpacity(0.15),
                  child: Icon(
                    Icons.person_rounded,
                    color: theme.primaryColor,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        role,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: theme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              bio,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: isDark ? const Color(0xFF8892B0) : Colors.black54,
              ),
            ),
            if (instagramHandle != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  _SocialIcon(
                    icon: Icons.camera_alt_rounded,
                    onTap: () async {
                      final handle = instagramHandle.replaceAll('@', '');
                      final Uri url = Uri.parse('https://instagram.com/$handle');
                      try {
                        if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
                          debugPrint('Could not launch $url');
                        }
                      } catch (e) {
                        debugPrint('Error launching url: $e');
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  Text(
                    instagramHandle,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFF8892B0) : Colors.black54,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('About Us', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              // App Logo or Icon
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF007AFF), Color(0xFF64FFDA)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF007AFF).withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(Icons.medical_services_rounded, size: 60, color: Colors.white),
              ),
              const SizedBox(height: 24),
              // App Name
              Text(
                'Anesthesia Crash Course',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: isDark ? const Color(0xFFE6F1FF) : Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              // Version
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Version 1.0.0',
                  style: TextStyle(
                    color: theme.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(height: 40),
              // Description Card
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: theme.dividerColor.withOpacity(0.1), width: 1),
                ),
                color: isDark ? const Color(0xFF112240) : Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: theme.primaryColor),
                          const SizedBox(width: 12),
                          const Text(
                            'Our Mission',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Your ultimate companion for anesthesia exam preparation. Featuring thousands of high-yield MCQs, mock exams, and spaced repetition to help you ace your boards and excel in your clinical practice.',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: isDark ? const Color(0xFF8892B0) : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Contact Card
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: theme.dividerColor.withOpacity(0.1), width: 1),
                ),
                color: isDark ? const Color(0xFF112240) : Colors.white,
                child: InkWell(
                  onTap: _launchEmail,
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.email_rounded, color: Colors.redAccent),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Contact Us',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'anesthesiacrashcourse@gmail.com',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? const Color(0xFF8892B0) : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 40),
              // Developers Section
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Meet the Developers',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                    color: isDark ? const Color(0xFFE6F1FF) : Colors.black87,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _buildDeveloperCard(
                context: context,
                isDark: isDark,
                name: 'Dr Muzzamil Abrar Malik',
                role: 'Founder / Developer',
                bio: 'Dr Muzzamil Abrar is a Fellow of the college, and is currently working with Shaheed Zulfiqar Ali Bhutto Medical University. He has always had a keen interest in technology and has developed this in an effort to streamline the preparation for his colleagues. His other projects include a low-cost video laryngoscope and other airway instruments.',
                instagramHandle: '@thepropofolprofessional',
              ),
              _buildDeveloperCard(
                context: context,
                isDark: isDark,
                name: 'Dr Tahir Muneeb',
                role: 'Founder / Director PR',
                bio: 'Dr Tahir is an Anesthesiologist currently working with Hearts International Hospital. He has a keen interest in academics and teaching alongside a very sharp eye for detail. He has been on board this project since its inception and is working tirelessly to improve it to international standards.',
              ),
              const SizedBox(height: 20),
              // Footer
              Text(
                '© ${DateTime.now().year} Anesthesia Crash Course.\nAll rights reserved.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? const Color(0xFF8892B0).withOpacity(0.5) : Colors.black38,
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

class _SocialIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _SocialIcon({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.dividerColor.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: theme.iconTheme.color?.withOpacity(0.7)),
      ),
    );
  }
}

