import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../services/rider_services.dart';
import 'app_theme.dart';
import '../l10n/l10n.dart';

enum RiderNoticeType { information, success, warning, error }

class RiderErrorWidget extends StatelessWidget {
  const RiderErrorWidget({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: riderSurface,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'Poppins',
            color: riderInk,
            fontSize: 13,
          ),
          child: Text(
            context.l10n.feedbackThisPartOfTheApp,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}

class RiderInlineNotice extends StatelessWidget {
  const RiderInlineNotice({
    super.key,
    required this.message,
    this.isError = true,
  });
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFFAF322B) : const Color(0xFF145B83);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isError ? const Color(0xFFFFF3F1) : const Color(0xFFF1F7FB),
          border: Border.all(color: color.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.info_outline,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  color: riderInk,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String riderErrorMessage(
  Object error, {
  String fallback = 'Something went wrong. Please try again.',
  String? unauthorized,
}) {
  if (error is RiderApiException) {
    if (error.statusCode == 401 && unauthorized != null) return unauthorized;
    if (error.statusCode == 401 || error.statusCode == 403) {
      return 'Your session may have expired. Please sign in again.';
    }
    if (error.isMaintenance) {
      return 'SauriMart Rider is under maintenance. Deliveries already under way can still be finished.';
    }
    if (error.statusCode == 429) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (error.statusCode != null && error.statusCode! >= 500) {
      return 'The service is temporarily unavailable. Please try again.';
    }
    if (error.statusCode == null) return error.message;
    return fallback;
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is http.ClientException) {
    return 'Check your internet connection and try again.';
  }
  return fallback;
}

void showRiderNotice(
  BuildContext context, {
  required String message,
  RiderNoticeType type = RiderNoticeType.information,
  String? title,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final (color, background, icon, defaultTitle) = switch (type) {
    RiderNoticeType.information => (
      const Color(0xFF145B83),
      const Color(0xFFF1F7FB),
      Icons.info_outline,
      'Notice',
    ),
    RiderNoticeType.success => (
      const Color(0xFF11783D),
      const Color(0xFFF0F9F2),
      Icons.check_circle_outline,
      'Done',
    ),
    RiderNoticeType.warning => (
      const Color(0xFF935100),
      const Color(0xFFFFF7EA),
      Icons.warning_amber_rounded,
      'Please note',
    ),
    RiderNoticeType.error => (
      const Color(0xFFAF322B),
      const Color(0xFFFFF3F1),
      Icons.error_outline,
      'Something went wrong',
    ),
  };
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
      padding: EdgeInsets.zero,
      duration: const Duration(seconds: 6),
      content: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: color.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title ?? defaultTitle,
                    style: TextStyle(
                      fontFamily: 'Boing',
                      color: riderInk,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      color: riderInk,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: context.l10n.feedbackDismissMessage,
              onPressed: messenger.hideCurrentSnackBar,
              icon: const Icon(Icons.close, size: 19, color: riderInk),
            ),
          ],
        ),
      ),
    ),
  );
}
