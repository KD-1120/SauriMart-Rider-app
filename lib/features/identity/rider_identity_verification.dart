import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:trueface_liveness/trueface_liveness.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_dropdown.dart';
import 'identity_verification_service.dart';

typedef IdentityLivenessRunner = Future<Uint8List?> Function(
  BuildContext context,
);

class VerifiedIdentityDetails {
  const VerifiedIdentityDetails({
    required this.documentType,
    required this.idNumber,
  });
  final String documentType;
  final String idNumber;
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
    appBar: AppBar(backgroundColor: riderSurface, title: const Text('')),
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
                child: const Text('Open app settings'),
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

  List<Widget> _verified() => [
    _title('Identity Verification'),
    const SizedBox(height: 20),
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F7E9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(Icons.check_circle, color: Color(0xFF009B43), size: 30),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verified',
                  style: TextStyle(
                    fontFamily: 'Boing',
                    color: riderInk,
                    fontSize: 18,
                  ),
                ),
                SizedBox(height: 3),
                Text('Your identity has been submitted and verified.'),
              ],
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 24),
    const Text(
      'Verification Details',
      style: TextStyle(fontFamily: 'Boing', color: riderInk, fontSize: 19),
    ),
    const SizedBox(height: 10),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.badge_outlined, color: riderInk),
            title: const Text('Document Type'),
            subtitle: Text(
              widget.verifiedDetails?.documentType ?? 'Not available',
            ),
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.tag, color: riderInk),
            title: const Text('ID Number'),
            subtitle: Text(widget.verifiedDetails?.idNumber ?? 'Not available'),
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined, color: riderInk),
            title: const Text('Uploaded Document'),
            trailing: widget.onViewDocument == null
                ? null
                : OutlinedButton.icon(
                    onPressed: widget.onViewDocument,
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('View'),
                  ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 28),
    SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed:
            widget.onContactSupport ??
            () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Contact Support'),
                content: const Text(
                  'Support will be available when your account is connected.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
        icon: const Icon(Icons.headset_mic_outlined),
        label: const Text('Contact Support'),
      ),
    ),
  ];

  List<Widget> _intro() => [
    _title('Identity Verification'),
    const SizedBox(height: 8),
    const Text(
      'Verify your identity to activate your rider account and start receiving deliveries.',
    ),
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
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Why verify your identity?',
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
            title: Text('Access deliveries'),
            subtitle: Text(
              'Get verified to go online and receive delivery requests.',
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.account_balance_wallet_outlined,
              color: riderAccent,
            ),
            title: Text('Get paid'),
            subtitle: Text('Receive your earnings in your chosen account.'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.shield_outlined, color: riderAccent),
            title: Text('A safer community'),
            subtitle: Text('Help keep SauriMart secure for everyone.'),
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
    const Text(
      'Enter your ID number, then photograph your document in a well-lit place.',
    ),
    const SizedBox(height: 24),
    RiderDropdown<IdentityCountry>(
      value: _country,
      label: 'Country',
      options: const [
        RiderDropdownOption(value: IdentityCountry.ghana, label: 'Ghana'),
        RiderDropdownOption(value: IdentityCountry.nigeria, label: 'Nigeria'),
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
      decoration: const InputDecoration(
        labelText: 'ID number',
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
    const Text(
      'Look at the camera and follow the on-screen instructions. Find a well-lit place and remove anything covering your face.',
    ),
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
      child: const Text('Back to document'),
    ),
  ];

  List<Widget> _review() => [
    _title('Review your details'),
    const SizedBox(height: 8),
    const Text(
      'Your document and liveness check are ready to submit for review.',
    ),
    const SizedBox(height: 24),
    const ListTile(
      leading: Icon(Icons.check_circle_outline, color: Colors.green),
      title: Text('ID number matched'),
    ),
    const ListTile(
      leading: Icon(Icons.check_circle_outline, color: Colors.green),
      title: Text('Liveness check completed'),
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
      child: const Text('Edit document details'),
    ),
  ];

  List<Widget> _submitted() => [
    _title('Identity details submitted'),
    const SizedBox(height: 8),
    const Text(
      'Your identity details have been saved. Your application can enter review once all required identity and vehicle details are complete.',
    ),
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
        appBar: AppBar(title: const Text('Liveness check')),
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
