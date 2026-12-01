import 'package:material_ui/material_ui.dart';

import 'features/onboarding/rider_launch.dart';
import 'shared/app_theme.dart';
import 'shared/rider_feedback.dart';

void main() {
  ErrorWidget.builder = (_) => const RiderErrorWidget();
  runApp(const RiderApp());
}

class RiderApp extends StatelessWidget {
  const RiderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SauriMart Rider',
      debugShowCheckedModeBanner: false,
      theme: riderTheme,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: AppTextScaler(media.textScaler)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const RiderLaunch(),
    );
  }
}

/// Applies the app's typography adjustment after the device's text scaling.
class AppTextScaler extends TextScaler {
  const AppTextScaler(this.parent);

  final TextScaler parent;

  @override
  double scale(double fontSize) => parent.scale(fontSize) * 0.95;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => parent.textScaleFactor * 0.95;

  @override
  bool operator ==(Object other) =>
      other is AppTextScaler && other.parent == parent;

  @override
  int get hashCode => parent.hashCode;
}
