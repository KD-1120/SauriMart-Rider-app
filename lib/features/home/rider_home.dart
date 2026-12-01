import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../services/rider_services.dart';

import 'package:geolocator/geolocator.dart';

import '../profile/rider_profile.dart';
import '../vehicle/rider_vehicle.dart';
import '../reviews/rider_reviews.dart';
import '../identity/rider_identity_verification.dart';
import '../identity/identity_verification_service.dart';
import '../support/rider_support_tickets.dart';
import '../support/rider_help_center.dart';
import '../settings/rider_settings.dart';
import '../settings/rider_navigation_settings.dart';
import '../deliveries/rider_delivery_offer.dart';
import '../deliveries/rider_available_deliveries.dart';
import 'rider_dashboard.dart';
import '../deliveries/rider_deliveries.dart';
import '../earnings/rider_earnings.dart';
import '../earnings/rider_delivery_log.dart';
import '../payout/payout_models.dart';
import '../payout/rider_payout_method.dart';
import '../../shared/widgets/shell_background.dart';

const _navy = riderInk;
const _orange = riderAccent;

class RiderHome extends StatefulWidget {
  const RiderHome({
    super.key,
    this.requests = const [],
    this.onAcceptRequest,
    this.earnings = const EarningsData(
      balancePesewas: 0,
      minimumWithdrawalPesewas: 0,
      hasPayoutMethod: false,
      deliveries: 0,
      daily: [],
    ),
    this.onSetupPayout,
    this.onWithdraw,
    this.logEntries,
    this.deliveries = const [],
    this.initialPayoutMethod,
    this.payoutGateway,
    this.onPayoutSaved,
    this.reviews = const [],
    this.identityVerified = false,
    this.verificationStatus = 'PENDING',
    this.verifiedIdentityDetails,
    this.onViewIdentityDocument,
    this.onContactSupport,
    this.initialTickets = const [],
    this.supportGateway,
    this.notificationPreferences = const NotificationPreferences(),
    this.onNotificationPreferencesChanged,
    this.deliveryOfferGateway,
    this.profileName = '',
    this.profileEmail = '',
    this.profilePhone = '',
    this.onRefresh,
    this.onReferralsTap,
    this.onTicketsTap,
    this.onVehicleTap,
    this.profileCountry = '',
    this.settingsAvailable = true,
    this.onDeliveryProgress,
    this.identityGateway,
    this.initialVehicles = const [],
  });

  final List<DeliveryRequest> requests;
  final ValueChanged<DeliveryRequest>? onAcceptRequest;
  final EarningsData earnings;
  final PayoutMethod? initialPayoutMethod;
  final PayoutGateway? payoutGateway;
  final ValueChanged<PayoutMethod>? onPayoutSaved;
  final List<DeliveryItem> deliveries;
  final List<DeliveryLogEntry>? logEntries;
  final VoidCallback? onSetupPayout, onWithdraw;
  final List<RiderReview> reviews;
  final bool identityVerified;
  final String verificationStatus;
  final VerifiedIdentityDetails? verifiedIdentityDetails;
  final VoidCallback? onViewIdentityDocument, onContactSupport;
  final List<SupportTicket> initialTickets;
  final SupportTicketGateway? supportGateway;
  final NotificationPreferences notificationPreferences;
  final ValueChanged<NotificationPreferences>? onNotificationPreferencesChanged;
  final DeliveryOfferGateway? deliveryOfferGateway;
  final String profileName, profileEmail, profilePhone;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onReferralsTap;
  final VoidCallback? onTicketsTap;
  final VoidCallback? onVehicleTap;
  final String profileCountry;
  final bool settingsAvailable;
  final Future<void> Function(DeliveryItem item, String action, String? pin)?
  onDeliveryProgress;
  final IdentitySubmissionGateway? identityGateway;
  final List<VehicleDetails> initialVehicles;

  @override
  State<RiderHome> createState() => _RiderHomeState();
}

class _RiderHomeState extends State<RiderHome> {
  bool _online = false;
  bool _changingOnline = false;
  Future<void>? _reconcileOffline;
  PayoutMethod? _payoutMethod;
  final List<VehicleDetails> _vehicles = [];
  final List<SupportTicket> _tickets = [];
  final ValueNotifier<List<DeliveryRequest>> _availableOffers = ValueNotifier(
    [],
  );

  List<DeliveryRequest> get _visibleOffers => widget.requests
      .where(
        (request) =>
            !_handledOffers.contains(request) &&
            (request.id == null || !_handledOfferIds.contains(request.id)),
      )
      .toList();

  void _syncOffers() => _availableOffers.value = _online ? _visibleOffers : [];

  Future<void> _setOnline(bool online) async {
    if (_changingOnline) return;
    if (online && !widget.identityVerified) {
      showRiderNotice(
        context,
        type: RiderNoticeType.warning,
        title: 'Complete verification',
        message: 'Your identity and vehicle must be approved before you can go online. Open Profile to continue setup.',
      );
      return;
    }
    setState(() => _changingOnline = true);
    try {
      await _reconcileOffline;
      if (!mounted) return;
      if (online) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Location while online'),
            content: const Text(
              'SauriMart uses your location while you are online, including when the app is in the background, to find deliveries and share your progress. Allow location all the time in device settings.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
        if (proceed != true) return;
        await RiderLocationWorker.instance.start((error) {
          if (mounted) {
            if (!RiderSession.instance.signedIn ||
                !RiderLocationWorker.instance.active) {
              setState(() => _online = false);
              _syncOffers();
            }
            showRiderNotice(
              context,
              type: RiderNoticeType.warning,
              title: 'Location update unavailable',
              message: riderErrorMessage(
                error,
                fallback: 'We couldn’t update your location. Please try again.',
              ),
            );
          }
        });
      } else {
        await RiderLocationWorker.instance.stop();
      }
      if (mounted) {
        setState(() => _online = online);
        _syncOffers();
      }
      if (online && widget.onRefresh != null) {
        try {
          await widget.onRefresh!();
        } catch (_) {
          /* The online state is already active. */
        }
      }
    } catch (error) {
      if (!online && mounted) {
        setState(() => _online = false);
        _syncOffers();
      }
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Unable to change availability'),
            content: Text(
              riderErrorMessage(
                error,
                fallback:
                    'We couldn’t update your availability. Please try again.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () {
                  Geolocator.openAppSettings();
                  Navigator.pop(context);
                },
                child: const Text('Settings'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _changingOnline = false);
    }
  }

  late NotificationPreferences _notificationPreferences;

  @override
  void initState() {
    super.initState();
    // A new app process starts offline; reconcile any previous server status.
    if (RiderSession.instance.signedIn &&
        !RiderLocationWorker.instance.active) {
      _reconcileOffline = RiderSession.instance
          .patch('/rider/status', {'online': false})
          .catchError((Object error) {
            if (mounted) {
              showRiderNotice(
                context,
                type: RiderNoticeType.warning,
                title: 'Status update unavailable',
                message: 'Could not update your offline status. Check your connection.',
              );
            }
          });
    }
    _payoutMethod = widget.initialPayoutMethod;
    _tickets.addAll(widget.initialTickets);
    _vehicles.addAll(widget.initialVehicles);
    _notificationPreferences = widget.notificationPreferences;
    _syncOffers();
  }

  @override
  void dispose() {
    _availableOffers.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant RiderHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncOffers();
    });
    if (oldWidget.initialPayoutMethod != widget.initialPayoutMethod) {
      _payoutMethod = widget.initialPayoutMethod;
    }
  }

  void _openPayout() {
    Navigator.of(context).push<PayoutMethod>(
      MaterialPageRoute<PayoutMethod>(
        builder: (_) => RiderPayoutMethod(
          initialMethod: _payoutMethod,
          country: widget.profileCountry,
          hasExistingMethod: widget.earnings.hasPayoutMethod,
          gateway: widget.payoutGateway,
          onManualReview: widget.onTicketsTap == null
              ? null
              : () {
                  Navigator.of(context).pop();
                  widget.onTicketsTap!();
                },
          minimumPesewas: widget.earnings.minimumWithdrawalPesewas,
          onSaved: (method) {
            if (mounted) setState(() => _payoutMethod = method);
            widget.onPayoutSaved?.call(method);
          },
        ),
      ),
    );
  }

  int _tab = 0;
  bool _settings = false;
  final _handledOffers = <DeliveryRequest>{};
  final _handledOfferIds = <String>{};
  final _matches = <DeliveryRequest, MatchUpdate>{};
  Future<DeliveryOfferResult?> _openOffer(DeliveryRequest request) async {
    final result = await Navigator.of(context).push<DeliveryOfferResult>(
      MaterialPageRoute<DeliveryOfferResult>(
        builder: (_) => RiderDeliveryOffer(
          request: request,
          gateway: widget.deliveryOfferGateway,
          initialMatch: _matches[request],
          onMatchChanged: (update) {
            if (mounted) setState(() => _matches[request] = update);
          },
          onAccepted: () {
            if (mounted) {
              setState(() {
                _handledOffers.add(request);
                if (request.id != null) _handledOfferIds.add(request.id!);
              });
              _syncOffers();
            }
            widget.onAcceptRequest?.call(request);
          },
        ),
      ),
    );
    if (mounted && result == DeliveryOfferResult.declined) {
      setState(() {
        _handledOffers.add(request);
        if (request.id != null) _handledOfferIds.add(request.id!);
      });
      _syncOffers();
    }
    if (mounted && result == DeliveryOfferResult.assigned) {
      setState(() => _tab = 2);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.verificationStatus.toUpperCase() == 'UNDER_REVIEW';
    final attention = const {
      'FLAGGED',
      'REJECTED',
      'MORE_INFO_REQUESTED',
    }.contains(widget.verificationStatus.toUpperCase());
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                labelTextStyle: WidgetStateProperty.resolveWith(
                  (states) => TextStyle(
                    color: states.contains(WidgetState.selected)
                        ? riderAccentText
                        : const Color(0xFF526581),
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
                iconTheme: WidgetStateProperty.resolveWith(
                  (states) => IconThemeData(
                    color: states.contains(WidgetState.selected)
                        ? _orange
                        : const Color(0xFF627594),
                  ),
                ),
              ),
              child: NavigationBar(
                backgroundColor: Colors.white,
                indicatorColor: Colors.transparent,
                selectedIndex: _tab,
                onDestinationSelected: (index) => setState(() {
                  _tab = index;
                  _settings = false;
                }),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home, color: _orange),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    selectedIcon: Icon(Icons.account_balance_wallet),
                    label: 'Earnings',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.calendar_today_outlined),
                    selectedIcon: Icon(Icons.calendar_month),
                    label: 'Deliveries',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person, color: _orange),
                    label: 'Profile',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: ShellBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: ListView(
                key: PageStorageKey(_tab),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                children: [
                  if (!_settings)
                    Row(
                      children: [
                        Image.asset(
                          'assets/brand/cart-mark.png',
                          width: 32,
                          height: 32,
                          excludeFromSemantics: true,
                        ),
                        const SizedBox(width: 7),
                        const Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: 'Sauri'),
                                TextSpan(
                                  text: 'Mart',
                                  style: TextStyle(color: _orange),
                                ),
                                TextSpan(text: ' Rider'),
                              ],
                            ),
                            style: TextStyle(
                              color: _navy,
                              fontSize: 21,
                              fontFamily: 'Boing',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Notifications',
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Notifications'),
                              content: const Text(
                                'Notifications are not connected yet.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          ),
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            color: _navy,
                          ),
                        ),
                        if (_tab == 0 && !_settings)
                          IconButton(
                            tooltip: 'Profile',
                            onPressed: () => setState(() => _tab = 3),
                            icon: CircleAvatar(
                              backgroundColor: const Color(0xFFDAE6F2),
                              child: Text(
                                widget.profileName.isEmpty
                                    ? '?'
                                    : widget.profileName
                                          .substring(0, 1)
                                          .toUpperCase(),
                                style: const TextStyle(
                                  color: _navy,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          )
                        else
                          IconButton(
                            tooltip: 'Settings',
                            onPressed: () {
                              if (!widget.settingsAvailable) {
                                showRiderNotice(
                                  context,
                                  message:
                                      'Account settings are not connected yet.',
                                );
                                return;
                              }
                              setState(() => _settings = true);
                            },
                            icon: const Icon(
                              Icons.settings_outlined,
                              color: _navy,
                            ),
                          ),
                      ],
                    ),
                  if (!_settings) const SizedBox(height: 16),
                  if (_settings)
                    RiderSettings(
                      onBack: () => setState(() => _settings = false),
                      preferences: _notificationPreferences,
                      onPreferencesChanged: (value) {
                        if (widget.onNotificationPreferencesChanged == null) {
                          showRiderNotice(
                            context,
                            message: 'Notification preferences are not connected yet.',
                          );
                          return;
                        }
                        setState(() => _notificationPreferences = value);
                        widget.onNotificationPreferencesChanged?.call(value);
                      },
                      onNavigation: () =>
                          Navigator.of(context).push<RiderNavigationApp>(
                            MaterialPageRoute<RiderNavigationApp>(
                              builder: (_) => const RiderNavigationSettings(),
                            ),
                          ),
                      onHelp: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              RiderHelpCenter(onChat: widget.onContactSupport),
                        ),
                      ),
                    ),
                  if (!_settings && _tab == 0 && !widget.identityVerified)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1E7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            color: riderAccent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  review
                                      ? 'Verification under review'
                                      : attention
                                      ? 'Verification needs attention'
                                      : 'Complete your profile',
                                  style: const TextStyle(
                                    fontFamily: 'Boing',
                                    color: riderInk,
                                  ),
                                ),
                                Text(
                                  review
                                      ? 'We’ll let you know when your review is complete.'
                                      : attention
                                      ? 'Check your profile for the next step.'
                                      : 'Complete identity and vehicle verification to go online.',
                                  style: const TextStyle(
                                    color: riderInk,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _tab = 3),
                            child: const Text('Continue'),
                          ),
                        ],
                      ),
                    ),
                  if (!_settings &&
                      _tab == 0 &&
                      _payoutMethod == null &&
                      !widget.earnings.hasPayoutMethod)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF1F7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: riderInk,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Set up a payout method to receive your earnings.',
                              style: TextStyle(color: riderInk, fontSize: 12),
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onSetupPayout ?? _openPayout,
                            child: const Text('Set up'),
                          ),
                        ],
                      ),
                    ),
                  if (!_settings && _tab == 0)
                    RiderDashboard(
                      requests: widget.requests
                          .where(
                            (request) =>
                                !_handledOffers.contains(request) &&
                                (request.id == null ||
                                    !_handledOfferIds.contains(request.id)),
                          )
                          .toList(),
                      online: _online,
                      onOnlineChanged: _setOnline,
                      onAccept: _openOffer,
                      onViewAll: () {
                        _syncOffers();
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => RiderAvailableDeliveries(
                              requests: _availableOffers,
                              onViewOffer: _openOffer,
                              onRefresh: widget.onRefresh,
                            ),
                          ),
                        );
                      },
                      name: widget.profileName,
                      balance: (widget.earnings.balancePesewas / 100)
                          .toStringAsFixed(2),
                      currency: widget.earnings.currency,
                    ),
                  if (!_settings && _tab == 2)
                    RiderDeliveries(
                      deliveries: widget.deliveries,
                      onRefresh: widget.onRefresh,
                      onProgress: widget.onDeliveryProgress,
                      pendingBids: [
                        for (final entry in _matches.entries)
                          if (entry.value.status == MatchStatus.processing ||
                              entry.value.status == MatchStatus.inRunning)
                            ListTile(
                              title: Text(entry.key.merchant),
                              subtitle: const Text('Matching in progress'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _openOffer(entry.key),
                            ),
                      ],
                    ),
                  if (!_settings && _tab == 1)
                    RiderEarnings(
                      data: widget.earnings,
                      logEntries: widget.logEntries,
                      onSetupPayout: widget.onSetupPayout ?? _openPayout,
                      hasPayoutMethod:
                          _payoutMethod != null ||
                          widget.earnings.hasPayoutMethod,
                      onWithdraw: widget.onWithdraw,
                      onViewDeliveries: () => setState(() => _tab = 2),
                    ),
                  if (!_settings && _tab == 3)
                    RiderProfile(
                      identityGateway: widget.identityGateway,
                      onReferralsTap: widget.onReferralsTap,
                      name: widget.profileName,
                      email: widget.profileEmail,
                      phone: widget.profilePhone,
                      country: widget.profileCountry,
                      onTicketsTap:
                          widget.onTicketsTap ??
                          () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => RiderSupportTickets(
                                tickets: _tickets,
                                gateway: widget.supportGateway,
                              ),
                            ),
                          ),
                      reviews: widget.reviews,
                      identityVerified: widget.identityVerified,
                      verifiedIdentityDetails: widget.verifiedIdentityDetails,
                      onViewIdentityDocument: widget.onViewIdentityDocument,
                      onContactSupport: widget.onContactSupport,
                      onVehicleTap:
                          widget.onVehicleTap ??
                          () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => RiderVehicle(vehicles: _vehicles),
                            ),
                          ),
                      payoutMethod: _payoutMethod,
                      hasPayoutMethod:
                          _payoutMethod != null ||
                          widget.earnings.hasPayoutMethod,
                      onPayoutTap: _openPayout,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
