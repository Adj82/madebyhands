import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// MadeByHands' official contact address. Every screen that tells people how
/// to reach the team should use this one value.
const supportEmail = 'contact@madebyhands.shop';

/// How the mail app is opened. Tests replace it so they never depend on the
/// machine they run on.
@visibleForTesting
Future<bool> Function(Uri uri) supportMailLauncher = launchUrl;

/// Opens the mail app addressed to [supportEmail]. When no mail app can be
/// opened (common on the web and on some phones) the address is copied so the
/// person can paste it anywhere.
Future<void> writeToSupport(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await supportMailLauncher(
      Uri(
        scheme: 'mailto',
        path: supportEmail,
        queryParameters: const {'subject': 'MadeByHands support'},
      ),
    );
  } catch (_) {
    opened = false;
  }
  if (opened) return;
  await Clipboard.setData(const ClipboardData(text: supportEmail));
  messenger.showSnackBar(
    const SnackBar(content: Text('Email address copied: $supportEmail')),
  );
}
