import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:trueface_liveness/trueface_liveness.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../shared/widgets/rider_page_header.dart';
import 'identity_verification_service.dart';
import '../../l10n/l10n.dart';

typedef IdentityLivenessRunner = Future<Uint8List?> Function(
  BuildContext context,
);

class VerifiedIdentityDetails {
  const VerifiedIdentityDetails({
    required this.documentType,
    required this.idNumber,
    this.fullName,
    this.submittedAt,
    this.verifiedAt,
    this.frontUrl,
    this.backUrl,
  });
  final String documentType;
  final String idNumber;
  final String? fullName, frontUrl, backUrl;
  final DateTime? submittedAt, verifiedAt;
}

class RiderIdentityVerification extends StatefulWidget {
  const RiderIdentityVerification({
    super.key,
    this.scanner = const NativeIdentityScanner(),
    this.livenessRunner,
    this.gateway,
    this.verified = false,
    this.verifiedDetails,
    this.onViewDocument,
    this.onContactSupport,
    this.accountCountry,
  });
  final IdentityScanner scanner;
  final IdentityLivenessRunner? livenessRunner;
  final IdentitySubmissionGateway? gateway;
  final bool verified;
  final VerifiedIdentityDetails? verifiedDetails;
  final VoidCallback? onViewDocument;
  final VoidCallback? onContactSupport;
  final IdentityCountry? accountCountry;

  @override
  State<RiderIdentityVerification> createState() =>
      _RiderIdentityVerificationState();
}

class _RiderIdentityVerificationState extends State<RiderIdentityVerification> {
  final _number = TextEditingController();
  final _verifiedDetailsKey = GlobalKey();
  IdentityCountry _country = IdentityCountry.ghana;
  Uint8List? _front, _back, _selfie;
  bool _busy = false;
  int _step = 0;
  String? _message;

  @override
  void initState() {
    super.initState();
    _country = widget.accountCountry ?? IdentityCountry.ghana;
  }

  @override
  void dispose() {
    _number.dispose();
    _front = _back = _selfie = null;
    super.dispose();
  }

  void _resetEvidence() {
    _front = _back = _selfie = null;
    _message = null;
  }

  bool get _validNumber =>
      _number.text.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').length >= 5;
  bool get _idReady =>
      _front != null && (_country == IdentityCountry.nigeria || _back != null);

  Future<void> _capture(bool front) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final scan = await widget.scanner.capture(
        idNumber: _number.text,
        checkNumber: front,
      );
      if (!mounted || scan == null) return;
      setState(() {
        if (front) {
          _front = scan.matches ? scan.image : null;
          _selfie = null;
          if (!scan.matches) _message = 'We couldn’t match the ID number in this photo. Check the number and try again in good lighting.';
        } else {
          _back = scan.image;
          _selfie = null;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Couldn’t capture the document. Check your camera access and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _liveness() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final image = await (widget.livenessRunner ?? _runLiveness)(context);
      if (!mounted) return;
      setState(() {
        _selfie = image;
        if (image == null) {
          _message = 'Liveness check not completed. Please try again.';
        } else {
          _step = 3;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Couldn’t start the liveness check. Check your camera access and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final gateway = widget.gateway;
    if (gateway == null || !_idReady || _selfie == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await gateway.submitForReview(
        IdentityEvidence(
          country: _country,
          idNumber: _number.text.trim(),
          front: _front!,
          back: _back,
          selfie: _selfie!,
        ),
      );
      if (mounted) {
        setState(() {
          _resetEvidence();
          _step = 4;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Couldn’t submit your details. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const RiderHeaderBar(),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.verified)
              ..._verified()
            else if (_step == 0)
              ..._intro(),
            if (_step == 1) ..._document(),
            if (_step == 2) ..._face(),
            if (_step == 3) ..._review(),
            if (_step == 4) ..._submitted(),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: RiderInlineNotice(message: _message!),
              ),
            if (_message?.contains('camera access') ?? false)
              TextButton(
                onPressed: Geolocator.openAppSettings,
                child: Text(context.l10n.identityVerificationOpenAppSettings),
              ),
          ],
        ),
      ),
    ),
  );

  Text _title(String text) => Text(
    text,
    style: const TextStyle(
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      fontSize: 30,
      color: riderInk,
    ),
  );
  Widget _button(String text, VoidCallback? callback, {IconData? icon}) =>
      SizedBox(
        height: 54,
        child: FilledButton.icon(
          onPressed: _busy ? null : callback,
          icon: icon == null ? const SizedBox.shrink() : Icon(icon),
          label: Text(text),
        ),
      );
  Widget _note(String text) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3E9),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: riderAccent),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );

  String _maskedId(String value) {
    final text = value.trim();
    if (text.isEmpty || text == 'Not available') return 'Not available';
    if (text.length <= 4) return '••••';
    return '•••• ${text.substring(text.length - 4)}';
  }

  String _maskedName(String? value) {
    final parts = (value ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty);
    if (parts.isEmpty) return 'Not available';
    return parts
        .map((part) => '${part.substring(0, 1)}${part.length > 1 ? '•••' : ''}')
        .join(' ');
  }

  String _verifiedDate(DateTime? date) {
    if (date == null) return 'Not available';
    final local = date.toLocal();
    final labels = MaterialLocalizations.of(context);
    return '${labels.formatMediumDate(local)} · ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
  }

  Widget _identityRow(IconData icon, String title, String value) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: CircleAvatar(
      backgroundColor: const Color(0xFFEAF0F7),
      child: Icon(icon, color: riderInk, size: 20),
    ),
    title: Text(
      title,
      style: const TextStyle(color: RiderColors.inkMuted, fontSize: 12),
    ),
    subtitle: Text(
      value,
      style: const TextStyle(color: riderInk, fontWeight: FontWeight.w600),
    ),
  );

  void _viewIdentity(String? url) {
    if (widget.onViewDocument != null) {
      widget.onViewDocument!();
      return;
    }
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.identityVerificationUploadedDocument),
        content: Image.network(
          uri.toString(),
          fit: BoxFit.contain,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : const SizedBox(
                  width: 200,
                  height: 200,
                  child: Center(child: CircularProgressIndicator()),
                ),
          errorBuilder: (_, _, _) =>
              Text(context.l10n.identityVerificationUnableToLoadTheDocument),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.l10n.commonClose),
          ),
        ],
      ),
    );
  }

  Widget _documentCard(String label, String? url) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      border: Border.all(color: riderBorder),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Image.asset(
          'assets/brand/identity-card-thumb.webp',
          width: 60,
          height: 48,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: riderInk,
                ),
              ),
              Text(
                context.l10n.identityVerificationVerified,
                style: TextStyle(color: RiderColors.success4, fontSize: 12),
              ),
            ],
          ),
        ),
        if (widget.onViewDocument != null ||
            (Uri.tryParse(url ?? '')?.scheme == 'https'))
          TextButton.icon(
            onPressed: () => _viewIdentity(url),
            icon: const Icon(Icons.visibility_outlined),
            label: Text(context.l10n.identityVerificationView),
          ),
      ],
    ),
  );

  List<Widget> _verified() => [
    _title('Identity Verification'),
    const SizedBox(height: 6),
    Text(
      context.l10n.identityVerificationVerifyYourIdentityToKeep,
      style: TextStyle(color: RiderColors.inkMuted),
    ),
    const SizedBox(height: 20),
    Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F7E9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_rounded, color: Color(0xFF159B42), size: 42),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.identityVerificationVerified,
                  style: TextStyle(
                    fontFamily: 'Boing',
                    color: riderInk,
                    fontSize: 20,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  context.l10n.identityVerificationYourIdentityHasBeenVerified,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 24),
    Container(
      key: _verifiedDetailsKey,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.identityVerificationVerificationDetails,
            style: TextStyle(
              fontFamily: 'Boing',
              color: riderInk,
              fontSize: 19,
            ),
          ),
          _identityRow(
            Icons.person_outline,
            'Full Name',
            _maskedName(widget.verifiedDetails?.fullName),
          ),
          const Divider(height: 1),
          _identityRow(
            Icons.badge_outlined,
            'Document Type',
            widget.verifiedDetails?.documentType ?? 'Not available',
          ),
          const Divider(height: 1),
          _identityRow(
            Icons.tag,
            'ID Number',
            _maskedId(widget.verifiedDetails?.idNumber ?? ''),
          ),
          const Divider(height: 1),
          _identityRow(
            Icons.calendar_today_outlined,
            'Submitted On',
            _verifiedDate(widget.verifiedDetails?.submittedAt),
          ),
          const Divider(height: 1),
          _identityRow(
            Icons.event_available_outlined,
            'Verified On',
            _verifiedDate(widget.verifiedDetails?.verifiedAt),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.identityVerificationUploadedDocument2,
            style: TextStyle(
              fontFamily: 'Boing',
              color: riderInk,
              fontSize: 19,
            ),
          ),
          if (widget.verifiedDetails?.frontUrl != null ||
              widget.onViewDocument != null)
            _documentCard(
              '${widget.verifiedDetails?.documentType ?? 'Identity document'} (Front)',
              widget.verifiedDetails?.frontUrl,
            )
          else
            Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                context.l10n.identityVerificationDocumentImageIsNotAvailable,
              ),
            ),
          if (widget.verifiedDetails?.backUrl != null)
            _documentCard(
              '${widget.verifiedDetails?.documentType ?? 'Identity document'} (Back)',
              widget.verifiedDetails?.backUrl,
            ),
        ],
      ),
    ),
    const SizedBox(height: 22),
    _button('Update Information', () {
      if (widget.onContactSupport != null) {
        widget.onContactSupport!();
      } else {
        showRiderNotice(
          context,
          title: context.l10n.commonContactSupport,
          message: context
              .l10n
              .identityVerificationToUpdateVerifiedIdentityInformation,
        );
      }
    }, icon: Icons.edit_outlined),
    const SizedBox(height: 10),
    SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: () {
          final target = _verifiedDetailsKey.currentContext;
          if (target != null) {
            Scrollable.ensureVisible(
              target,
              duration: const Duration(milliseconds: 300),
            );
          }
        },
        icon: const Icon(Icons.visibility_outlined),
        label: Text(context.l10n.identityVerificationReviewDetails),
      ),
    ),
  ];

  List<Widget> _intro() => [
    _title('Identity Verification'),
    const SizedBox(height: 8),
    Text(context.l10n.identityVerificationVerifyYourIdentityToActivate),
    const SizedBox(height: 20),
    Image.asset(
      'assets/brand/identity-verification.webp',
      height: 190,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    ),
    const SizedBox(height: 20),
    Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: riderBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.identityVerificationWhyVerifyYourIdentity,
            style: TextStyle(
              fontFamily: 'Boing',
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
          ),
          SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.delivery_dining, color: riderAccent),
            title: Text(context.l10n.identityVerificationAccessDeliveries),
            subtitle: Text(
              context.l10n.identityVerificationGetVerifiedToGoOnline,
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.account_balance_wallet_outlined,
              color: riderAccent,
            ),
            title: Text(context.l10n.identityVerificationGetPaid),
            subtitle: Text(
              context.l10n.identityVerificationReceiveYourEarningsInYour,
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.shield_outlined, color: riderAccent),
            title: Text(context.l10n.identityVerificationASaferCommunity),
            subtitle: Text(
              context.l10n.identityVerificationHelpKeepSaurimartSecureFor,
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 18),
    _note(
      'Have a valid government-issued ID ready. You’ll photograph it and complete a liveness check.',
    ),
    const SizedBox(height: 22),
    _button(
      'Start Identity Verification',
      () => setState(() => _step = 1),
      icon: Icons.document_scanner_outlined,
    ),
  ];

  List<Widget> _document() => [
    _title('Your identity document'),
    const SizedBox(height: 8),
    Text(context.l10n.identityVerificationEnterYourIdNumberThen),
    const SizedBox(height: 24),
    RiderDropdown<IdentityCountry>(
      value: _country,
      label: context.l10n.commonCountry,
      options: [
        RiderDropdownOption(
          value: IdentityCountry.ghana,
          label: context.l10n.identityVerificationGhana,
        ),
        RiderDropdownOption(
          value: IdentityCountry.nigeria,
          label: context.l10n.identityVerificationNigeria,
        ),
      ],
      onChanged: _busy || widget.accountCountry != null
          ? null
          : (value) => setState(() {
              _country = value!;
              _resetEvidence();
            }),
    ),
    const SizedBox(height: 16),
    TextField(
      controller: _number,
      enabled: !_busy,
      maxLength: 32,
      textCapitalization: TextCapitalization.characters,
      decoration: InputDecoration(
        labelText: context.l10n.identityVerificationIdNumber,
        prefixIcon: Icon(Icons.badge_outlined),
      ),
      onChanged: (_) => setState(_resetEvidence),
    ),
    const SizedBox(height: 12),
    _captureRow('Front of ID', _front != null, () => _capture(true)),
    if (_country == IdentityCountry.ghana) ...[
      const SizedBox(height: 12),
      _captureRow('Back of ID', _back != null, () => _capture(false)),
    ],
    const SizedBox(height: 18),
    _note(
      _country == IdentityCountry.ghana
          ? 'Photograph both sides of your ID. The number on the front must match what you entered.'
          : 'Photograph the front of your ID. The number must match what you entered.',
    ),
    const SizedBox(height: 24),
    _button(
      'Continue to liveness',
      _idReady
          ? () => setState(() {
              _message = null;
              _step = 2;
            })
          : null,
      icon: Icons.arrow_forward,
    ),
  ];

  Widget _captureRow(String label, bool captured, VoidCallback onTap) =>
      OutlinedButton.icon(
        onPressed: !_busy && _validNumber ? onTap : null,
        icon: Icon(
          captured
              ? Icons.check_circle_outline
              : Icons.document_scanner_outlined,
        ),
        label: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(captured ? '$label captured · Retake' : 'Capture $label'),
        ),
      );

  List<Widget> _face() => [
    _title('Liveness check'),
    const SizedBox(height: 8),
    Text(context.l10n.identityVerificationLookAtTheCameraAnd),
    const SizedBox(height: 28),
    const Icon(Icons.face_retouching_natural, size: 120, color: riderInk),
    const SizedBox(height: 28),
    _note(
      'This check helps us review your identity. Your account is verified only after review.',
    ),
    const SizedBox(height: 24),
    _button('Start liveness check', _liveness, icon: Icons.camera_alt_outlined),
    TextButton(
      onPressed: _busy
          ? null
          : () => setState(() {
              _step = 1;
              _message = null;
            }),
      child: Text(context.l10n.identityVerificationBackToDocument),
    ),
  ];

  List<Widget> _review() => [
    _title('Review your details'),
    const SizedBox(height: 8),
    Text(context.l10n.identityVerificationYourDocumentAndLivenessCheck),
    const SizedBox(height: 24),
    ListTile(
      leading: Icon(Icons.check_circle_outline, color: Colors.green),
      title: Text(context.l10n.identityVerificationIdNumberMatched),
    ),
    ListTile(
      leading: Icon(Icons.check_circle_outline, color: Colors.green),
      title: Text(context.l10n.identityVerificationLivenessCheckCompleted),
    ),
    const SizedBox(height: 16),
    if (widget.gateway == null)
      _note(
        'Submission will be available once identity verification is connected to your account.',
      ),
    const SizedBox(height: 24),
    _button('Submit for review', widget.gateway == null ? null : _submit),
    TextButton(
      onPressed: _busy
          ? null
          : () => setState(() {
              _step = 1;
              _message = null;
            }),
      child: Text(context.l10n.identityVerificationEditDocumentDetails),
    ),
  ];

  List<Widget> _submitted() => [
    _title('Identity details submitted'),
    const SizedBox(height: 8),
    Text(context.l10n.identityVerificationYourIdentityDetailsHaveBeen),
    const SizedBox(height: 24),
    _button('Done', () => Navigator.pop(context)),
  ];
}

Future<Uint8List?> _runLiveness(BuildContext context) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    throw UnsupportedError('Unsupported platform');
  }
  return Navigator.of(context).push<Uint8List>(
    MaterialPageRoute(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.identityVerificationLivenessCheck),
        ),
        body: LivenessCameraView(
          config: const LivenessConfig(backendBaseUrl: null),
          onResult: (result) {
            if (context.mounted) {
              Navigator.of(context).pop(result.success ? result.image : null);
            }
          },
        ),
      ),
    ),
  );
}
