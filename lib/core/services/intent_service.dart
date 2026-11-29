import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

part 'intent_service.g.dart';

class IntentService {
  Future<bool> _launchUrl(
    String urlString, {
    LaunchMode mode = LaunchMode.platformDefault,
  }) async {
    try {
      final url = Uri.parse(urlString);
      if (await canLaunchUrl(url)) {
        return await launchUrl(url, mode: mode);
      }
      debugPrint('Could not launch $url');
      return false;
    } catch (error) {
      debugPrint('Failed to launch $urlString: $error');
      return false;
    }
  }

  Future<void> launchPhone(String phone) async {
    await _launchUrl('tel:$phone');
  }

  Future<void> launchSms(String phone) async {
    await _launchUrl('sms:$phone');
  }

  Future<void> launchWhatsApp(String phone) async {
    // Clean phone number (remove spaces, dashes, etc. if needed, but we'll assume it's clean enough or handled by wa.me)
    final cleanPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
    await _launchUrl(
      'https://wa.me/$cleanPhone',
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> launchMapSearch(String query) async {
    final encodedQuery = Uri.encodeComponent(query);
    await _launchUrl(
      'https://maps.google.com/?q=$encodedQuery',
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> launchExternalUrl(String url) async {
    await _launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Future<bool> launchSupportEmail({
    required String to,
    required String subject,
    String? body,
  }) async {
    final params = <String>[
      'subject=${Uri.encodeComponent(subject)}',
      if (body != null && body.isNotEmpty) 'body=${Uri.encodeComponent(body)}',
    ];
    final uri = Uri(scheme: 'mailto', path: to, query: params.join('&'));
    return _launchUrl(uri.toString());
  }
}

@riverpod
IntentService intentService(Ref ref) {
  return IntentService();
}
