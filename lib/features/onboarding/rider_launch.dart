import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/sauri_error_state.dart';
import '../../services/rider_services.dart';
import '../home/server_rider_home.dart';
import 'rider_onboarding.dart';

import 'package:flutter/services.dart';

import '../auth/rider_registration.dart';
import '../auth/rider_sign_in.dart';
import '../../l10n/l10n.dart';

const orange = riderAccent;
const ink = Color(0xFF172534);
const splashBars = SystemUiOverlayStyle.dark;
const welcomeBars = SystemUiOverlayStyle.light;

class RiderLaunch extends StatefulWidget {
  const RiderLaunch({super.key, this.session});

  final RiderSession? session;

  @override
  State<RiderLaunch> createState() => _RiderLaunchState();
}

class _RiderLaunchState extends State<RiderLaunch> {
  late final Timer _splashTimer;

  /// Lets launch continue if warming the brand images takes too long;
  /// cancelled on dispose so no timer outlives the screen.
  Timer? _preloadFallback;
  bool _showWelcome = false;
  bool _signedIn = false;
  bool _restored = false;
  bool _restoreFailed = false;
  bool _assetsReady = false;
  bool _preloadStarted = false;
  late final RiderSession _session = widget.session ?? RiderSession.instance;
  ({String country, int page})? _onboarding;

  @override
  void initState() {
    super.initState();
    _restoreSession();
    _splashTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _showWelcome = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_preloadStarted) {
      _preloadStarted = true;
      _preloadFallback = Timer(const Duration(seconds: 8), () {
        if (mounted && !_assetsReady) setState(() => _assetsReady = true);
      });
      unawaited(_preloadBrandImages().whenComplete(() => _preloadFallback?.cancel()));
    }
  }

  Future<void> _preloadBrandImages() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(
        DefaultAssetBundle.of(context),
      );
      final assets = manifest
          .listAssets()
          .where(
            (asset) =>
                asset.startsWith('assets/brand/') &&
                RegExp(
                  r'\.(png|jpe?g|webp)$',
                  caseSensitive: false,
                ).hasMatch(asset),
          )
          .toList();
      // Limit concurrent decodes so launch does not spike memory or CPU.
      for (var index = 0; index < assets.length && mounted; index += 3) {
        await Future.wait(
          assets
              .skip(index)
              .take(3)
              .map(
                (asset) => precacheImage(
                  AssetImage(asset),
                  context,
                  onError: (_, _) {},
                ),
              ),
        );
      }
    } catch (_) {
      // A missing or corrupt illustration must not prevent sign-in.
    } finally {
      if (mounted) setState(() => _assetsReady = true);
    }
  }

  Future<void> _restoreSession() async {
    if (mounted) {
      setState(() {
        _restoreFailed = false;
        _restored = false;
      });
    }
    try {
      final signedIn = await _session.restore();
      final onboarding = signedIn
          ? await _session.readOnboardingProgress()
          : null;
      if (mounted) {
        setState(() {
          _signedIn = signedIn;
          _onboarding = onboarding;
          _restored = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _restoreFailed = true;
          _restored = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _splashTimer.cancel();
    _preloadFallback?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showWelcome && _restored && _assetsReady) {
      if (_restoreFailed) {
        return SauriErrorState(
          heading: context.l10n.launchUnableToRestoreYourSession,
          description:
              context.l10n.launchYourSavedSessionCouldNot,
          actionLabel: context.l10n.commonRetry,
          onAction: _restoreSession,
        );
      }
      if (!_signedIn) return const RiderWelcome();
      if (_onboarding case final progress?) {
        return RiderOnboarding(
          country: progress.country,
          initialPage: progress.page,
        );
      }
      return ServerRiderHome(session: _session);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: splashBars,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => Align(
              alignment: const Alignment(0, .08),
              child: Image.asset(
                'assets/brand/splash-logo.png',
                width: (constraints.maxWidth * .56)
                    .clamp(120.0, 258.0)
                    .toDouble(),
                semanticLabel: context.l10n.appTitle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RiderWelcome extends StatelessWidget {
  const RiderWelcome({super.key});

  void _openAccount(BuildContext context, {required bool signIn}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) =>
            signIn ? const RiderSignIn() : const RiderRegistration(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: welcomeBars,
      child: Scaffold(
        backgroundColor: const Color(0xFF151B21),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/brand/rider-hero.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  excludeFromSemantics: true,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x55000000),
                        Color(0x00000000),
                        Color(0x10000000),
                        Color(0xDC000000),
                      ],
                      stops: [0, .19, .54, 1],
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: _WelcomeBrand(),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 24),
                                child: _WelcomeContent(
                                  onGetStarted: () =>
                                      _openAccount(context, signIn: false),
                                  onSignIn: () =>
                                      _openAccount(context, signIn: true),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeBrand extends StatelessWidget {
  const _WelcomeBrand();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.launchSaurimart,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/brand/cart-mark.png', width: 20, height: 20),
          const SizedBox(width: 5),
          const Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Sauri'),
                TextSpan(
                  text: 'Mart',
                  style: TextStyle(color: orange),
                ),
              ],
            ),
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontFamily: 'Boing',
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeContent extends StatelessWidget {
  const _WelcomeContent({required this.onGetStarted, required this.onSignIn});

  final VoidCallback onGetStarted;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.launchRideWithUsEarnWith,
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            height: 1.12,
            fontFamily: 'Boing',
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          context.l10n.launchAcceptDeliveryRequestsHitThe,
          style: TextStyle(
            color: Color(0xFFE4E0DC),
            fontSize: 15,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 20),
        const ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PageMarker(active: true),
              SizedBox(width: 6),
              _PageMarker(),
              SizedBox(width: 6),
              _PageMarker(),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: onGetStarted,
          style: FilledButton.styleFrom(
            backgroundColor: orange,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontSize: 17,
              fontFamily: 'Boing',
              fontWeight: FontWeight.w700,
            ),
          ),
          child: Text(context.l10n.launchGetStarted),
        ),
        Center(
          child: TextButton(
            onPressed: onSignIn,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: 'Have an account already? '),
                  TextSpan(
                    text: 'Sign In',
                    style: TextStyle(
                      fontFamily: 'Boing',
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

class _PageMarker extends StatelessWidget {
  const _PageMarker({this.active = false});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: active ? 18 : 6,
      height: 6,
      decoration: BoxDecoration(
        color: active ? orange : const Color(0xFF858585),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}
