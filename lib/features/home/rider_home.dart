import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../services/rider_services.dart';
import '../../services/rider_app_config.dart';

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
import '../notifications/rider_notifications.dart';
import '../notifications/sauri_notification.dart';
import '../notifications/sauri_notification_hub.dart';
import '../notifications/widgets/sauri_notification_badge.dart';
import '../deliveries/rider_delivery_offer.dart';
import '../deliveries/rider_available_deliveries.dart';
import 'rider_dashboard.dart';
import '../deliveries/rider_deliveries.dart';
import '../earnings/rider_earnings.dart';
import '../earnings/rider_weekly_summary.dart';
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
    this.reviewTotal,
    this.reviewAverage,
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
    this.onOpenActiveDelivery,
    this.onSecurityTap,
    this.loadDeliveryEarnings,
    this.identityGateway,
    this.initialVehicles = const [],
    this.vehicleAdded = false,
    this.appConfig = const RiderAppConfig(),
    this.session,
    this.notificationHub,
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
  final int? reviewTotal;
  final double? reviewAverage;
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
  final VoidCallback? onSecurityTap;
  final String profileCountry;
  final bool settingsAvailable;
  final Future<void> Function(DeliveryItem item, String action, String? pin)?
  onDeliveryProgress;
  final ValueChanged<String>? onOpenActiveDelivery;
  final Future<String?> Function(String deliveryId)? loadDeliveryEarnings;
  final IdentitySubmissionGateway? identityGateway;
  final List<VehicleDetails> initialVehicles;
  final bool vehicleAdded;
  final RiderAppConfig appConfig;
  final RiderSession? session;

  /// App notifications. When set, the bell shows the unread badge, banner and
  /// push taps route into this shell, and preferences are saved.
  final SauriNotificationHub? notificationHub;

  @override
  State<RiderHome> createState() => _RiderHomeState();
}

class _RiderHomeState extends State<RiderHome> {
  bool _openNotificationSettings = false;
  bool _online = false;
  bool _changingOnline = false;
  Future<void>? _reconcileOffline;
  PayoutMethod? _payoutMethod;
  final List<VehicleDetails> _vehicles = [];
  final List<SupportTicket> _tickets = [];
  final ValueNotifier<List<DeliveryRequest>> _availableOffers = ValueNotifier(
    [],
  );

  Future<void> _pullToRefresh() async {
    try {
      await widget.onRefresh!();
    } catch (_) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: 'Could not refresh',
          message: 'Please check your connection and try again.',
        );
      }
    }
  }

  Widget _refreshable(Widget child) {
    if (_settings || widget.onRefresh == null) return child;
    return RefreshIndicator(
      color: riderAccent,
      onRefresh: _pullToRefresh,
      child: child,
    );
  }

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
        message: 'Your identity and vehicle must be approved before you can go online. Open Account to continue setup.',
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
    _notificationPreferences =
        widget.notificationHub?.preferences ?? widget.notificationPreferences;
    widget.notificationHub?.attachRouter(_routeNotification);
    widget.notificationHub?.addListener(_syncPreferences);
    _syncOffers();
  }

  /// Follows the hub's preferences: server values after launch, and the
  /// previous values when a save fails.
  void _syncPreferences() {
    final preferences = widget.notificationHub?.preferences;
    if (preferences != null &&
        !identical(preferences, _notificationPreferences) &&
        mounted) {
      setState(() => _notificationPreferences = preferences);
    }
  }

  @override
  void dispose() {
    widget.notificationHub?.removeListener(_syncPreferences);
    widget.notificationHub?.detachRouter(_routeNotification);
    _availableOffers.dispose();
    super.dispose();
  }

  void _openAvailable() {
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
  }

  void _openWeeklySummary([DateTime? week]) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RiderWeeklySummary(
          load: serverWeeklySummaryLoader(
            widget.session ?? RiderSession.instance,
          ),
          initialWeek: week,
        ),
      ),
    );
  }

  /// Opens a notification's destination inside this shell. Pushed screens
  /// are closed first so the destination opens from a known state.
  Future<bool> _routeNotification(SauriNotification n) async {
    if (!mounted) return false;
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (_settings) setState(() => _settings = false);
    void tab(int index) => setState(() => _tab = index);
    switch (n.destination) {
      case SauriNotificationDestination.deliveryOffer:
      case SauriNotificationDestination.matching:
        final id = n.deliveryId;
        DeliveryRequest? find() {
          for (final request in [...widget.requests, ..._matches.keys]) {
            if (id != null && request.id == id) return request;
          }
          return null;
        }

        var request = find();
        if (request == null && !n.isExpired() && widget.onRefresh != null) {
          try {
            await widget.onRefresh!();
            await WidgetsBinding.instance.endOfFrame;
          } catch (_) {}
          if (!mounted) return true;
          request = find();
        }
        final matching = n.destination == SauriNotificationDestination.matching;
        if (request != null && (matching || !n.isExpired())) {
          _openOffer(request);
          return true;
        }
        showRiderNotice(
          context,
          type: RiderNoticeType.information,
          title: 'Request no longer available',
          message: _online
              ? 'This request has expired or was taken. Here are the requests available now.'
              : 'This request has expired or was taken. Go online to receive new requests.',
        );
        if (_online) _openAvailable();
        return true;
      case SauriNotificationDestination.availableRequests:
        tab(0);
        if (_online) _openAvailable();
        return true;
      case SauriNotificationDestination.deliveryDetails:
        tab(2);
        if (n.deliveryId != null &&
            widget.onOpenActiveDelivery != null &&
            widget.deliveries.any(
              (delivery) =>
                  delivery.id == n.deliveryId &&
                  delivery.status == DeliveryStatus.active,
            )) {
          widget.onOpenActiveDelivery!(n.deliveryId!);
        }
        return true;
      case SauriNotificationDestination.transactionDetails:
      case SauriNotificationDestination.payoutDetails:
        tab(1);
        return true;
      case SauriNotificationDestination.chat:
        final chat = widget.onContactSupport;
        if (chat == null) return false;
        chat();
        return true;
      case SauriNotificationDestination.identityVerification:
        tab(3);
        return true;
      case SauriNotificationDestination.vehicleVerification:
        tab(3);
        final vehicle = widget.onVehicleTap;
        if (vehicle != null) {
          vehicle();
        } else {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => RiderVehicle(vehicles: _vehicles),
            ),
          );
        }
        return true;
      case SauriNotificationDestination.referrals:
        final referrals = widget.onReferralsTap;
        if (referrals == null) return false;
        referrals();
        return true;
      case SauriNotificationDestination.security:
        final security = widget.onSecurityTap;
        if (security == null) return false;
        security();
        return true;
      case SauriNotificationDestination.weeklySummary:
        tab(1);
        _openWeeklySummary(
          DateTime.tryParse('${n.data['week_start']}T00:00:00Z'),
        );
        return true;
      case SauriNotificationDestination.details:
        return false;
    }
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
      if (request.id != null) widget.onOpenActiveDelivery?.call(request.id!);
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
                    label: 'Account',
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
              child: _refreshable(
                ListView(
                  key: PageStorageKey(_tab),
                  physics: !_settings && widget.onRefresh != null
                      ? const AlwaysScrollableScrollPhysics()
                      : null,
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                  children: [
                    if (!_settings) const ShellCornerPattern(),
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
                          ListenableBuilder(
                            listenable:
                                widget.notificationHub?.inbox ??
                                const AlwaysStoppedAnimation(0),
                            builder: (context, _) => SauriNotificationBell(
                              count:
                                  widget.notificationHub?.inbox.unreadCount ??
                                  0,
                              color: _navy,
                              onPressed: () => Navigator.of(context).push<void>(
                                MaterialPageRoute<void>(
                                  builder: (_) => RiderNotifications(
                                    session:
                                        widget.session ?? RiderSession.instance,
                                    hub: widget.notificationHub,
                                    onSettings: () {
                                      Navigator.of(context).pop();
                                      setState(() {
                                        _tab = 3;
                                        _openNotificationSettings = true;
                                        _settings = true;
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_tab == 0 && !_settings)
                            IconButton(
                              tooltip: 'Account',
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
                                    message: 'Account settings are not connected yet.',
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
                        initialNotifications: _openNotificationSettings,
                        onBack: () => setState(() {
                          _settings = false;
                          _openNotificationSettings = false;
                        }),
                        preferences: _notificationPreferences,
                        onPreferencesChanged: (value) {
                          final hub = widget.notificationHub;
                          if (hub != null) {
                            setState(() => _notificationPreferences = value);
                            widget.onNotificationPreferencesChanged?.call(
                              value,
                            );
                            // The hub restores the previous switches if the save fails.
                            hub.updatePreferences(value).catchError((
                              Object error,
                            ) {
                              if (!context.mounted) return;
                              showRiderNotice(
                                context,
                                type: RiderNoticeType.error,
                                title: 'Preferences not saved',
                                message: riderErrorMessage(
                                  error,
                                  fallback: 'We couldn’t save your notification settings. Please try again.',
                                ),
                              );
                            });
                            return;
                          }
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
                        onSecurity: widget.onSecurityTap,
                        onHelp: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => RiderHelpCenter(
                              onChat: widget.onContactSupport,
                            ),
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
                    if (!_settings &&
                        _tab == 0 &&
                        widget.onOpenActiveDelivery != null)
                      for (final delivery
                          in widget.deliveries
                              .where(
                                (item) => item.status == DeliveryStatus.active,
                              )
                              .take(1))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            elevation: 0,
                            child: ListTile(
                              leading: const Icon(
                                Icons.delivery_dining,
                                color: riderAccent,
                              ),
                              title: const Text('Delivery in progress'),
                              subtitle: Text(
                                '${delivery.pickup} → ${delivery.dropoff}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () =>
                                  widget.onOpenActiveDelivery!(delivery.id),
                            ),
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
                        loadEarnings: widget.loadDeliveryEarnings,
                        onRefresh: widget.onRefresh,
                        onProgress: widget.onDeliveryProgress,
                        onOpenActiveDelivery: widget.onOpenActiveDelivery,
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
                        // Only when connected to the server (tests and previews pass no session).
                        onWeeklySummary: widget.session == null
                            ? null
                            : _openWeeklySummary,
                      ),
                    if (!_settings && _tab == 3)
                      RiderProfile(
                        session: widget.session,
                        appConfig: widget.appConfig,
                        verificationStatus: widget.verificationStatus,
                        vehicleAdded:
                            widget.vehicleAdded || _vehicles.isNotEmpty,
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
                        reviewTotal: widget.reviewTotal,
                        reviewAverage: widget.reviewAverage,
                        identityVerified: widget.identityVerified,
                        verifiedIdentityDetails: widget.verifiedIdentityDetails,
                        onViewIdentityDocument: widget.onViewIdentityDocument,
                        onContactSupport: widget.onContactSupport,
                        onVehicleTap:
                            widget.onVehicleTap ??
                            () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    RiderVehicle(vehicles: _vehicles),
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
      ),
    );
  }
}
