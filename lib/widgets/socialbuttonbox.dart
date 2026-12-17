import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../global_controller/languages_controller.dart';

Future<void> _launchUrl(String url) async {
  final Uri uri = Uri.parse(url);

  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } else {
    throw 'Could not launch $url';
  }
}

LanguagesController languagesController = Get.put(LanguagesController());

void showSocialPopup(BuildContext context) {
  showDialog(
    context: context,
    builder: (BuildContext ctx) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Title
              Text(
                languagesController.tr("FIND_US_ON"),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.black87,
                ),
              ),

              const SizedBox(height: 20),

              // Social Media Buttons
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  // Telegram
                  _socialButton(
                    icon: FontAwesomeIcons.telegram,
                    label: "Telegram",
                    color: const Color(0xFF0088CC),
                    url: "https://t.me/username",
                  ),

                  // Facebook
                  _socialButton(
                    icon: FontAwesomeIcons.facebookF,
                    label: "Facebook",
                    color: const Color(0xFF1877F2),
                    url: "https://facebook.com/username",
                  ),

                  // Instagram
                  _socialButton(
                    icon: FontAwesomeIcons.instagram,
                    label: "Instagram",
                    color: const Color(0xFFE4405F),
                    url: "https://instagram.com/username",
                  ),

                  // WhatsApp
                  _socialButton(
                    icon: FontAwesomeIcons.whatsapp,
                    label: "WhatsApp",
                    color: const Color(0xFF25D366),
                    url: "https://wa.me/989032926310",
                  ),
                ],
              ),

              const SizedBox(height: 15),

              // Close Button
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  languagesController.tr("CLOSE"),
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

// Reusable Social Media Button
Widget _socialButton({
  required FaIconData icon,
  required String label,
  required Color color,
  required String url,
}) {
  return SizedBox(
    width: 140,
    child: ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      ),
      icon: FaIcon(icon, color: Colors.white, size: 20),
      label: Text(label, style: const TextStyle(color: Colors.white)),
      onPressed: () => _launchUrl(url),
    ),
  );
}
