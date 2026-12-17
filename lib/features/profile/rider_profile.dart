import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/app_theme.dart';
import '../../services/rider_services.dart';
import '../availability/rider_availability.dart';
import '../../services/rider_country_catalog.dart';
import '../../services/rider_app_config.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_option_icon.dart';

import '../referrals/rider_referrals.dart';
import '../identity/rider_identity_verification.dart';
import '../identity/identity_verification_service.dart';
import '../payout/payout_models.dart';
import '../payout/rider_payout_method.dart';
import '../vehicle/rider_vehicle.dart';
import '../reviews/rider_reviews.dart';
import '../support/rider_support_tickets.dart';
import 'rider_personal_information.dart';
import 'country_change.dart';
import 'profile_photo_cache.dart';

import '../onboarding/rider_launch.dart';
import '../../l10n/l10n.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _muted = Color(0xFF506587);

String maskMobileMoneyNumber(String? number) => maskPayoutAccount(number);

class RiderProfile extends StatelessWidget {
  const RiderProfile({
    super.key,
    this.name = '',
    this.email = '',
    this.phone = '',
    this.profilePhotoUrl,
    this.country = '',
    this.mobileMoneyNumber,
    this.payoutMethod,
    this.hasPayoutMethod = false,
    this.onPayoutTap,
    this.identityVerified = false,
    this.verificationStatus = 'PENDING',
    this.vehicleAdded = false,
    this.onVehicleTap,
    this.reviews = const [],
    this.reviewTotal,
    this.reviewAverage,
    this.verifiedIdentityDetails,
    this.onViewIdentityDocument,
    this.onContactSupport,
    this.onTicketsTap,
    this.onReferralsTap,
    this.identityGateway,
    this.appConfig = const RiderAppConfig(),
    this.session,
    this.isOnline,
    this.setOnline,
  });
  final String name;
  final String email;
  final String phone;
  final String? profilePhotoUrl;
  final String country;
  final String? mobileMoneyNumber;
  final PayoutMethod? payoutMethod;
  final bool hasPayoutMethod;
  final VoidCallback? onPayoutTap;
  final bool identityVerified;
  final String verificationStatus;
  final bool vehicleAdded;
  final VoidCallback? onVehicleTap;
  final List<RiderReview> reviews;
  final int? reviewTotal;
  final double? reviewAverage;
  final VerifiedIdentityDetails? verifiedIdentityDetails;
  final VoidCallback? onViewIdentityDocument;
  final VoidCallback? onContactSupport;
  final VoidCallback? onTicketsTap;
  final VoidCallback? onReferralsTap;
  final IdentitySubmissionGateway? identityGateway;
  final RiderAppConfig appConfig;
  final RiderSession? session;
  final bool Function()? isOnline;
  final Future<void> Function(bool)? setOnline;

  Widget _avatar() {
    final fallback = Center(
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
        style: const TextStyle(
          color: _navy,
          fontSize: 34,
          fontFamily: 'Boing',
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    final uri = Uri.tryParse(profilePhotoUrl ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return fallback;
    }
    return _CachedProfilePhoto(uri: uri, fallback: fallback);
  }

  void _open(BuildContext context, String title) {
    if (title == 'Chat with Support' && onContactSupport != null) {
      onContactSupport!();
      return;
    }
    if (title == 'Raise a Ticket') {
      if (onTicketsTap != null) {
        onTicketsTap!();
      } else {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => RiderSupportTickets(tickets: []),
          ),
        );
      }
      return;
    }
    if (title == 'Add Vehicle') {
      if (onVehicleTap != null) {
        onVehicleTap!();
      } else {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => RiderVehicle(vehicles: [])),
        );
      }
      return;
    }
    if (title == 'Identity Verification') {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RiderIdentityVerification(
            gateway: identityGateway,
            accountCountry: country.toUpperCase() == 'GH'
                ? IdentityCountry.ghana
                : country.toUpperCase() == 'NG'
                ? IdentityCountry.nigeria
                : null,
            verified: identityVerified,
            verifiedDetails: verifiedIdentityDetails,
            onViewDocument: onViewIdentityDocument,
            onContactSupport: onContactSupport,
          ),
        ),
      );
      return;
    }
    if (title == 'Availability & Shifts' && session != null) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RiderAvailabilityScreen(
            gateway: ServerAvailabilityGateway(session!),
            isOnline: isOnline,
            setOnline: setOnline,
          ),
        ),
      );
      return;
    }
    if (title == 'Reviews') {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RiderReviews(
            reviews: reviews,
            totalCount: reviewTotal,
            overallAverage: reviewAverage,
          ),
        ),
      );
      return;
    }
    if (title == 'Payout Method') {
      if (onPayoutTap != null) {
        onPayoutTap!();
      } else {
        Navigator.of(context).push<PayoutMethod>(
          MaterialPageRoute<PayoutMethod>(
            builder: (_) => RiderPayoutMethod(
              initialMethod: payoutMethod,
              country: country,
              hasExistingMethod: hasPayoutMethod,
            ),
          ),
        );
      }
      return;
    }
    if (title == 'Personal Information') {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RiderPersonalInformation(
            loadCountries: RiderCountryCatalog(session ?? RiderSession.instance)
                .load,
            countryChange: session == null
                ? null
                : ServerCountryChangeGateway(session!),
            information: PersonalInformation(
              firstName: name,
              email: email,
              phone: phone,
              country: country,
            ),
          ),
        ),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(context.l10n.profileThisFeatureWillBeAvailable),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonClose),
          ),
        ],
      ),
    );
  }

  void _details(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.profileProfileDetails,
                  style: TextStyle(
                    color: _navy,
                    fontSize: 22,
                    fontFamily: 'Boing',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  context.l10n.profileManageYourVerificationAndVehicle,
                  style: TextStyle(color: _muted),
                ),
                const SizedBox(height: 18),
                _detailOption(
                  icon: Icons.verified_user_outlined,
                  title: context.l10n.profileIdentityVerification,
                  subtitle: context.l10n.profileVerifyYourPersonalDetailsAnd,
                  status: identityVerified
                      ? 'Verified'
                      : switch (verificationStatus.toUpperCase()) {
                          'UNDER_REVIEW' => 'In review',
                          'REJECTED' ||
                          'FLAGGED' ||
                          'MORE_INFO_REQUESTED' => 'Action needed',
                          _ => 'Not verified',
                        },
                  verified: identityVerified,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _open(context, 'Identity Verification');
                  },
                ),
                const SizedBox(height: 10),
                _detailOption(
                  icon: Icons.two_wheeler_outlined,
                  title: context.l10n.profileVehicleDetails,
                  subtitle: context.l10n.profileAddAndManageYourDelivery,
                  status: vehicleAdded ? 'Added' : 'Not added',
                  verified: false,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _open(context, 'Add Vehicle');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required String status,
    required bool verified,
    required VoidCallback onTap,
  }) => Material(
    color: verified ? const Color(0xFFFFF7F0) : Colors.white,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: riderBorder),
      borderRadius: BorderRadius.circular(14),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFFFFEEE0),
              child: Icon(icon, color: _orange),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status,
                    style: TextStyle(
                      color: verified ? RiderColors.success4 : _muted,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: _muted),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (appConfig.updateUrl case final url?) ...[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3E8),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(Icons.system_update_alt, color: _orange),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.profileANewVersionIsAvailable,
                      style: TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      context.l10n.profileUpdateSaurimartRiderToGet,
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () async {
                  try {
                    if (await launchUrl(
                      url,
                      mode: LaunchMode.externalApplication,
                    )) {
                      return;
                    }
                  } catch (_) {}
                  if (context.mounted) {
                    showRiderNotice(
                      context,
                      message: context.l10n.profileCouldNotOpenTheUpdate,
                      type: RiderNoticeType.error,
                    );
                  }
                },
                child: Text(context.l10n.profileUpdate),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      Material(
        color: RiderColors.surfaceWarm,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context, 'Personal Information'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: [Color(0xFFF9F7F5), Color(0xFFF6F1ED)],
              ),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD7E4F1),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: _avatar(),
                    ),
                    const Positioned(
                      right: -2,
                      bottom: -1,
                      child: CircleAvatar(
                        radius: 13,
                        backgroundColor: _navy,
                        child: Icon(Icons.edit, size: 14, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.profileHello(name),
                        style: const TextStyle(
                          color: _navy,
                          fontSize: 23,
                          fontFamily: 'Boing',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _muted,
                  size: 28,
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      _verificationCard(context),
      if (appConfig.referrals) ...[
        const SizedBox(height: 12),
        Material(
          color: _navy,
          borderRadius: BorderRadius.circular(23),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap:
                onReferralsTap ??
                () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const RiderReferrals(),
                  ),
                ),
            child: CustomPaint(
              painter: const _ReferralMaskPainter(),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                child: CustomPaint(
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/brand/referral-gift.webp',
                        width: 67,
                        height: 67,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.profileReferAFriendEarnRewards,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              context.l10n.profileInviteAFellowRiderAnd,
                              style: TextStyle(
                                color: Color(0xFFD8E1EF),
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
      const SizedBox(height: 22),
      Text(
        context.l10n.profileAccount,
        style: TextStyle(
          color: _navy,
          fontSize: 23,
          fontFamily: 'Boing',
          fontWeight: FontWeight.w700,
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 50,
          height: 4,
          margin: const EdgeInsets.only(top: 3, bottom: 12),
          decoration: BoxDecoration(
            color: _orange,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _row(
              context,
              Icons.person_outline_rounded,
              'Personal Information',
              'Manage your account details',
              false,
            ),
            _row(
              context,
              Icons.account_balance_wallet_outlined,
              'Payout Method',
              payoutMethod != null
                  ? '${payoutMethod!.institution} • ${displayMaskedPayoutAccount(payoutMethod!.maskedAccount)}'
                  : mobileMoneyNumber != null
                  ? 'Mobile Money • ${maskMobileMoneyNumber(mobileMoneyNumber)}'
                  : hasPayoutMethod
                  ? 'Payout method configured'
                  : 'Not set up',
              true,
            ),
            if (session != null)
              _row(
                context,
                Icons.event_available_outlined,
                'Availability & Shifts',
                'Set your hours and book shifts',
                false,
              ),
            if (appConfig.reviews)
              _row(
                context,
                Icons.star_outline_rounded,
                'Reviews',
                'See your ratings from customers',
                false,
              ),
            _row(
              context,
              Icons.headset_mic_outlined,
              'Chat with Support',
              'Message dispatch directly',
              true,
            ),
            if (appConfig.tickets)
              _row(
                context,
                Icons.confirmation_number_outlined,
                'Raise a Ticket',
                'Report an issue and track its status',
                false,
                last: true,
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Material(
        color: const Color(0xFFFCE9E9),
        borderRadius: BorderRadius.circular(22),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 4,
          ),
          leading: const CircleAvatar(
            backgroundColor: Color(0xFFFFDCDD),
            child: Icon(Icons.logout_rounded, color: RiderColors.danger4),
          ),
          title: Text(
            context.l10n.profileLogOut,
            style: TextStyle(
              color: RiderColors.danger4,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: Text(
            context.l10n.profileSignOutOfYourAccount,
            style: TextStyle(color: _muted),
          ),
          trailing: const Icon(Icons.chevron_right_rounded, color: _muted),
          onTap: () async {
            try {
              await RiderLocationWorker.instance.stop();
            } catch (_) {
              /* Stop locally even when offline. */
            }
            try {
              await RiderSession.instance.logout();
            } catch (_) {
              /* Local credentials are still cleared. */
            }
            if (context.mounted) {
              Navigator.of(context).pushAndRemoveUntil<void>(
                MaterialPageRoute<void>(builder: (_) => const RiderWelcome()),
                (route) => false,
              );
            }
          },
        ),
      ),
    ],
  );

  Widget _verificationCard(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: RiderColors.tintSlate,
      borderRadius: BorderRadius.circular(18),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final progress = SizedBox(
          width: 60,
          height: 60,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: identityVerified ? 1 : 0,
                  strokeWidth: 5,
                  backgroundColor: Color(0xFFBCD6F1),
                  valueColor: AlwaysStoppedAnimation(Color(0xFF0875D1)),
                ),
              ),
              Icon(
                identityVerified ? Icons.check : Icons.person_outline,
                color: _navy,
              ),
            ],
          ),
        );
        final details = Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      identityVerified ? 'Profile Verified' : 'Profile details',
                      style: TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w500,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    identityVerified
                        ? Icons.verified_rounded
                        : Icons.shield_outlined,
                    color: Color(0xFF0875D1),
                    size: 18,
                  ),
                ],
              ),
              SizedBox(height: 3),
              Text(
                identityVerified
                    ? 'All steps completed'
                    : 'Complete your identity check',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        );
        final button = TextButton(
          onPressed: () => _details(context),
          style: TextButton.styleFrom(
            backgroundColor: const Color(0xFFF8FAFC),
            foregroundColor: const Color(0xFF0064BA),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          child: Text(
            context.l10n.profileViewDetails,
            style: TextStyle(fontSize: 12),
          ),
        );
        final narrow =
            constraints.maxWidth < 300 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                progress,
                const SizedBox(width: 14),
                details,
                if (!narrow) button,
              ],
            ),
            if (narrow) Align(alignment: Alignment.centerRight, child: button),
          ],
        );
      },
    ),
  );
  Widget _row(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    bool blue, {
    bool last = false,
  }) => Column(
    children: [
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        leading: RiderOptionIcon(icon, blue: blue),
        title: Text(
          title,
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: _muted, fontSize: 13),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: _muted),
        onTap: () => _open(context, title),
      ),
      if (!last)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: Divider(height: 1, color: Color(0xFFE7EBF1)),
        ),
    ],
  );
}

class _CachedProfilePhoto extends StatefulWidget {
  const _CachedProfilePhoto({required this.uri, required this.fallback});
  final Uri uri;
  final Widget fallback;

  @override
  State<_CachedProfilePhoto> createState() => _CachedProfilePhotoState();
}

class _CachedProfilePhotoState extends State<_CachedProfilePhoto> {
  static final _cache = ProfilePhotoCache();
  late Future<Uint8List> _photo;

  @override
  void initState() {
    super.initState();
    _photo = _cache.load(widget.uri);
  }

  @override
  void didUpdateWidget(covariant _CachedProfilePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uri != widget.uri) _photo = _cache.load(widget.uri);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _photo,
    builder: (context, snapshot) => snapshot.hasData
        ? ClipOval(child: Image.memory(snapshot.data!, width: 72, height: 72,
            fit: BoxFit.cover, errorBuilder: (_, _, _) => widget.fallback))
        : widget.fallback,
  );
}

class _ReferralMaskPainter extends CustomPainter {
  const _ReferralMaskPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF041E46), Color(0xFF082957)],
        ).createShader(bounds),
    );
    final darkWave = Path()
      ..moveTo(size.width * .72, size.height)
      ..cubicTo(
        size.width * .80,
        size.height * .82,
        size.width * .80,
        size.height * .68,
        size.width * .86,
        size.height * .54,
      )
      ..cubicTo(
        size.width * .93,
        size.height * .36,
        size.width * .91,
        size.height * .10,
        size.width,
        0,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(darkWave, Paint()..color = const Color(0xFF142E55));
    final orangeWave = Path()
      ..moveTo(size.width * .78, size.height)
      ..cubicTo(
        size.width * .84,
        size.height * .88,
        size.width * .88,
        size.height * .90,
        size.width * .92,
        size.height * .75,
      )
      ..cubicTo(
        size.width * .98,
        size.height * .57,
        size.width * .96,
        size.height * .33,
        size.width,
        size.height * .23,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      orangeWave,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFFF7800), Color(0xFFFF8D21), Color(0xFFDD6509)],
        ).createShader(bounds),
    );
    final highlight = Path()
      ..moveTo(size.width * .85, size.height)
      ..quadraticBezierTo(
        size.width * .94,
        size.height * .94,
        size.width,
        size.height * .68,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(highlight, Paint()..color = const Color(0x55FFAE56));
  }

  @override
  bool shouldRepaint(_ReferralMaskPainter oldDelegate) => false;
}
