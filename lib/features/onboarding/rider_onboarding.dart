import 'package:material_ui/material_ui.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../home/server_rider_home.dart';
import '../identity/identity_verification_service.dart';
import '../identity/rider_identity_verification.dart';
import '../payout/rider_payout_method.dart';
import '../vehicle/rider_vehicle.dart';
import '../vehicle/vehicle_gateway.dart';
import '../availability/rider_availability.dart';
import '../../l10n/l10n.dart';

class RiderOnboarding extends StatefulWidget {
  const RiderOnboarding({
    super.key,
    required this.country,
    this.onFinished,
    this.initialPage = 0,
  });
  final String country;
  final VoidCallback? onFinished;
  final int initialPage;
  @override
  State<RiderOnboarding> createState() => _RiderOnboardingState();
}

class _RiderOnboardingState extends State<RiderOnboarding> {
  late int _page;
  final _vehicles = <VehicleDetails>[];
  Future<void> _pendingSave = Future.value();

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(0, 6);
  }

  void _setPage(int page) {
    setState(() => _page = page);
    if (widget.onFinished == null) {
      _pendingSave = _pendingSave
          .then(
            (_) => RiderSession.instance.saveOnboardingProgress(
              widget.country,
              page,
            ),
          )
          .catchError((_) {});
    }
  }

  void _next() => _setPage(_page + 1);
  Future<void> _home() async {
    if (widget.onFinished != null) {
      widget.onFinished!();
      return;
    }
    await _pendingSave;
    try {
      await RiderSession.instance.clearOnboardingProgress();
    } catch (_) {
      /* The home setup banner still remains available. */
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(
        builder: (_) => ServerRiderHome(initialVehicles: _vehicles),
      ),
      (_) => false,
    );
  }

  Future<void> _openSetup() async {
    final Widget screen = switch (_page) {
      3 => RiderIdentityVerification(
        accountCountry: widget.country == 'NG'
            ? IdentityCountry.nigeria
            : IdentityCountry.ghana,
        gateway: ServerIdentityGateway(RiderSession.instance, widget.country),
      ),
      4 => RiderVehicle(
        vehicles: _vehicles,
        gateway: ServerVehicleGateway(RiderSession.instance),
      ),
      _ => RiderPayoutMethod(country: widget.country),
    };
    await Navigator.push<dynamic>(
      context,
      MaterialPageRoute<dynamic>(builder: (_) => screen),
    );
    if (mounted) _next();
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, image, icon) = switch (_page) {
      0 => (
        'Account created successfully!',
        'Welcome to SauriMart Rider.',
        null,
        Icons.check_circle,
      ),
      1 => (
        'Get delivery requests near you',
        'Receive delivery opportunities in your area and choose the ones that work for you.',
        'assets/brand/onboarding-deliveries.png',
        null,
      ),
      2 => (
        'Pick up and deliver with ease',
        'Follow simple, step-by-step instructions from pickup to drop-off.',
        'assets/brand/onboarding-pickup.png',
        null,
      ),
      3 => (
        'Verify your identity',
        'Submit your identity document and complete a liveness check. You can do this later.',
        'assets/brand/identity-verification.webp',
        null,
      ),
      4 => (
        'Add your vehicle',
        'Provide your vehicle details and documents. You can complete this later.',
        null,
        Icons.two_wheeler,
      ),
      5 => (
        'Set up your payout method',
        widget.country == 'NG'
            ? 'Add a Nigerian bank account to receive your earnings.'
            : 'Add a bank account or mobile money account to receive your earnings.',
        'assets/brand/payout-setup.webp',
        null,
      ),
      _ => (
        'You’re ready to explore',
        'Complete identity and vehicle verification before you go online and accept deliveries.',
        null,
        Icons.check_circle,
      ),
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 48,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_page >= 1 && _page <= 5)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _page < 3 ? () => _setPage(3) : _next,
                            child: Text(context.l10n.onboardingSkip),
                          ),
                        ),
                      const SizedBox(height: 30),
                      SizedBox(
                        height: 220,
                        child: image == null
                            ? Icon(
                                icon,
                                size: 100,
                                color: _page == 4
                                    ? riderAccent
                                    : const Color(0xFF36AD55),
                              )
                            : Image.asset(
                                image,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                      ),
                      const SizedBox(height: 26),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Boing',
                          fontSize: 28,
                          color: riderInk,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: RiderColors.inkSecondary,
                          fontSize: 15,
                        ),
                      ),
                      if (_page == 1 || _page == 2) ...[
                        const SizedBox(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 1; i <= 2; i++)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _page == i ? riderAccent : riderBorder,
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 40),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _page >= 6
                              ? _home
                              : _page >= 3
                              ? _openSetup
                              : _next,
                          child: Text(
                            _page == 0
                                ? 'Get started'
                                : _page == 3
                                ? 'Start identity verification'
                                : _page == 4
                                ? 'Add vehicle'
                                : _page == 5
                                ? 'Set up payout method'
                                : _page >= 6
                                ? 'Go to Home'
                                : 'Next',
                          ),
                        ),
                      ),
                      // Optional: tell dispatch when you usually ride before starting.
                      if (_page >= 6)
                        TextButton(
                          onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => RiderAvailabilityScreen(
                                gateway: ServerAvailabilityGateway(RiderSession.instance),
                              ),
                            ),
                          ),
                          child: Text(context.l10n.onboardingSetYourAvailability),
                        ),
                      if (_page > 1 && _page < 6)
                        TextButton(
                          onPressed: () => _setPage(_page - 1),
                          child: Text(context.l10n.commonBack),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
