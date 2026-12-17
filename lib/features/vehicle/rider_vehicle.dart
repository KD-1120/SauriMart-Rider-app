import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../identity/identity_verification_service.dart';
import 'vehicle_gateway.dart';
import '../../l10n/l10n.dart';

class VehicleDetails {
  const VehicleDetails({
    required this.type,
    required this.model,
    required this.registration,
    required this.registrationDocument,
    required this.vehiclePhoto,
    this.roadworthyDocument,
    this.verified = false,
  });
  final String type, model, registration;
  final Uint8List registrationDocument;
  final Uint8List vehiclePhoto;
  final Uint8List? roadworthyDocument;
  final bool verified;
}

class RiderVehicle extends StatefulWidget {
  const RiderVehicle({
    super.key,
    required this.vehicles,
    this.scanner = const NativeIdentityScanner(),
    this.photoCapture,
    this.gateway,
  });
  final List<VehicleDetails> vehicles;

  /// When set, the vehicle is loaded from and submitted to delivery-service
  /// (one vehicle per rider, the one dispatch matches on). Without it the
  /// screen keeps vehicles for the session only.
  final VehicleGateway? gateway;
  final IdentityScanner scanner;
  final Future<Uint8List?> Function()? photoCapture;

  @override
  State<RiderVehicle> createState() => _RiderVehicleState();
}

class _RiderVehicleState extends State<RiderVehicle> {
  final _model = TextEditingController();
  final _registration = TextEditingController();
  String? _type;
  Uint8List? _registrationDocument, _roadworthyDocument, _vehiclePhoto;
  int? _editing;
  bool _form = false, _busy = false;
  String? _error;
  VehicleRecord? _record;
  bool _loading = false;
  String? _loadError;

  bool get _server => widget.gateway != null;

  @override
  void initState() {
    super.initState();
    _form = !_server && widget.vehicles.isEmpty;
    _model.addListener(_changed);
    _registration.addListener(_changed);
    if (_server) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final record = await widget.gateway!.load();
      if (!mounted) return;
      setState(() {
        _record = record;
        _loading = false;
      });
      if (record == null) _openForm();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = 'We couldn’t load your vehicle. Check your connection and try again.';
        });
      }
    }
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _model.dispose();
    _registration.dispose();
    super.dispose();
  }

  bool get _valid {
    final details = _type != null &&
        _model.text.trim().isNotEmpty &&
        _registration.text.trim().isNotEmpty;
    if (!_server) return details && _registrationDocument != null && _vehiclePhoto != null;
    // Stored images count; a bicycle has no registration card.
    final photo = _vehiclePhoto != null || _record?.photoUrl != null;
    final registration = _type == 'Bicycle' ||
        _registrationDocument != null ||
        (_record?.hasRegistration ?? false);
    return details && photo && registration;
  }

  void _openForm([int? index]) {
    if (_server) {
      final record = _record;
      setState(() {
        _editing = null;
        _type = record == null || !vehicleTypeLabels.containsValue(record.type) ? null : record.type;
        _model.text = record?.model ?? '';
        _registration.text = record?.plate ?? '';
        _registrationDocument = null;
        _roadworthyDocument = null;
        _vehiclePhoto = null;
        _error = null;
        _form = true;
      });
      return;
    }
    final vehicle = index == null ? null : widget.vehicles[index];
    setState(() {
      _editing = index;
      _type = vehicle?.type;
      _model.text = vehicle?.model ?? '';
      _registration.text = vehicle?.registration ?? '';
      _registrationDocument = vehicle?.registrationDocument;
      _roadworthyDocument = vehicle?.roadworthyDocument;
      _vehiclePhoto = vehicle?.vehiclePhoto;
      _error = null;
      _form = true;
    });
  }

  Future<void> _capture(bool registration) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.scanner.capture(
        idNumber: '',
        checkNumber: false,
      );
      if (mounted && result != null) {
        setState(() {
          if (registration) {
            _registrationDocument = result.image;
          } else {
            _roadworthyDocument = result.image;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not capture the document. Check camera access and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _captureVehiclePhoto() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final capture = widget.photoCapture;
      final Uint8List? photo;
      if (capture != null) {
        photo = await capture();
      } else {
        final image = await ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
          maxWidth: 1920,
        );
        photo = image == null ? null : await image.readAsBytes();
      }
      if (mounted && photo != null && photo.isNotEmpty) {
        setState(() => _vehiclePhoto = photo);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not take the vehicle photo. Check camera access and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_valid || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final record = await widget.gateway!.submit(VehicleSubmission(
        type: _type!,
        model: _model.text.trim(),
        plate: _registration.text.trim(),
        photo: _vehiclePhoto,
        registration: _registrationDocument,
        roadworthy: _roadworthyDocument,
      ));
      if (!mounted) return;
      setState(() {
        _record = record;
        _form = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is RiderVehicleMessage
            ? error.message
            : context.l10n.vehicleWeCouldnTSubmitYour);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save() {
    if (_server) {
      _submit();
      return;
    }
    if (!_valid || _busy) return;
    final vehicle = VehicleDetails(
      type: _type!,
      model: _model.text.trim(),
      registration: _registration.text.trim(),
      registrationDocument: _registrationDocument!,
      vehiclePhoto: _vehiclePhoto!,
      roadworthyDocument: _roadworthyDocument,
    );
    setState(() {
      if (_editing == null) {
        widget.vehicles.add(vehicle);
      } else {
        widget.vehicles[_editing!] = vehicle;
      }
      _form = false;
    });
  }

  Future<void> _remove(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.vehicleRemoveVehicle),
        content: Text(
          context.l10n.vehicleThisRemovesTheVehicleAnd,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.commonRemove),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() {
        widget.vehicles.removeAt(index);
      });
      if (widget.vehicles.isEmpty) _openForm();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: RiderHeaderBar(
      onBack: () {
        if (_form && (_server ? _record != null : widget.vehicles.isNotEmpty)) {
          setState(() => _form = false);
        } else {
          Navigator.pop(context);
        }
      },
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: _server && _loading
            ? const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            : _server && _loadError != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RiderInlineNotice(message: _loadError!),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _load, child: Text(context.l10n.commonTryAgain)),
                ],
              )
            : _form
            ? _buildForm()
            : _server
            ? _buildServerVehicle()
            : _buildVehicles(),
      ),
    ),
  );

  Widget _heading(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontFamily: 'Boing',
          fontSize: 32,
          color: riderInk,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        subtitle,
        style: const TextStyle(fontSize: 15, color: RiderColors.inkSecondary),
      ),
    ],
  );

  Widget _notice(String text, {bool positive = false}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: positive ? const Color(0xFFE4F5E8) : RiderColors.accentSoft2,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          positive ? Icons.check_circle_outline : Icons.info_outline,
          color: positive ? RiderColors.success3 : riderAccent,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: riderInk, height: 1.5),
          ),
        ),
      ],
    ),
  );

  Widget _buildForm() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(
        _editing == null ? 'Add Vehicle' : 'Edit Vehicle',
        'Provide your vehicle details and capture the required documents.',
      ),
      const SizedBox(height: 22),
      _notice(
        _server
            ? 'SauriMart reviews your vehicle with your identity documents. Changing it sends it back for review.'
            : 'Your vehicle will need to be reviewed by SauriMart. Details are kept for this session until submission is available.',
      ),
      const SizedBox(height: 24),
      _label('Vehicle Type *'),
      RiderDropdown<String>(
        value: _type,
        label: context.l10n.vehicleVehicleType,
        icon: Icons.two_wheeler_outlined,
        hint: context.l10n.vehicleSelectVehicleType,
        options: [
          RiderDropdownOption(value: 'Bike', label: context.l10n.vehicleBike),
          RiderDropdownOption(value: 'Bicycle', label: context.l10n.vehicleBicycle),
          RiderDropdownOption(value: 'Car', label: context.l10n.vehicleCar),
        ],
        onChanged: _busy ? null : (value) => setState(() => _type = value),
      ),
      const SizedBox(height: 18),
      _label('Make and Model *'),
      TextField(
        controller: _model,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          prefixIcon: Icon(Icons.directions_bike_outlined),
          hintText: context.l10n.vehicleEGHondaCg125,
        ),
      ),
      const SizedBox(height: 18),
      _label('Registration Number (Plate Number) *'),
      TextField(
        controller: _registration,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          prefixIcon: Icon(Icons.confirmation_number_outlined),
          hintText: context.l10n.vehicleEGGh12316,
        ),
      ),
      const SizedBox(height: 26),
      Text(
        context.l10n.vehicleVehicleDocuments,
        style: TextStyle(fontFamily: 'Boing', fontSize: 21, color: riderInk),
      ),
      const SizedBox(height: 4),
      Text(
        context.l10n.vehicleCaptureClearPhotosOfThe,
        style: TextStyle(color: RiderColors.inkSecondary),
      ),
      const SizedBox(height: 14),
      _document(
        'Vehicle Photo',
        _record?.photoUrl != null ? 'On file. Retake to replace it.' : 'A clear photo of your vehicle',
        _vehiclePhoto != null,
        _captureVehiclePhoto,
      ),
      const SizedBox(height: 10),
      _document(
        _server && _type == 'Bicycle' ? 'Vehicle Registration Card (optional)' : 'Vehicle Registration Card',
        _record?.hasRegistration ?? false ? 'On file. Retake to replace it.' : 'Front or full document',
        _registrationDocument != null,
        () => _capture(true),
      ),
      const SizedBox(height: 10),
      _document(
        'Roadworthy Certificate',
        _record?.roadworthyUrl != null ? 'On file. Retake to replace it.' : 'If required',
        _roadworthyDocument != null,
        () => _capture(false),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: RiderInlineNotice(message: _error!),
        ),
      if (_error?.contains('camera access') ?? false)
        TextButton(
          onPressed: Geolocator.openAppSettings,
          child: Text(context.l10n.vehicleOpenAppSettings),
        ),
      const SizedBox(height: 28),
      SizedBox(
        height: 54,
        child: FilledButton.icon(
          onPressed: _valid && !_busy ? _save : null,
          icon: const Icon(Icons.check_circle_outline),
          label: Text(_server ? (_busy ? 'Submitting…' : 'Submit for Review') : 'Save Vehicle'),
        ),
      ),
    ],
  );

  Widget _label(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      label,
      style: const TextStyle(color: riderInk, fontWeight: FontWeight.w500),
    ),
  );

  Widget _document(
    String title,
    String subtitle,
    bool captured,
    VoidCallback capture,
  ) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: riderBorder),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.description_outlined, color: riderInk),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: riderInk,
                ),
              ),
              Text(
                captured ? 'Photo captured' : subtitle,
                style: const TextStyle(fontSize: 12, color: RiderColors.inkMuted),
              ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: _busy ? null : capture,
          icon: Icon(
            captured ? Icons.refresh : Icons.camera_alt_outlined,
            size: 20,
          ),
          label: Text(captured ? 'Retake' : 'Capture'),
        ),
      ],
    ),
  );

  Widget _buildVehicles() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading('My Vehicle', 'Your registered vehicles for deliveries.'),
      const SizedBox(height: 24),
      _notice(
        'Saved for this session. Your vehicle has not yet been submitted for review.',
      ),
      const SizedBox(height: 22),
      for (var i = 0; i < widget.vehicles.length; i++) ...[
        _vehicleCard(widget.vehicles[i], i),
        const SizedBox(height: 16),
      ],
      const SizedBox(height: 14),
      SizedBox(
        height: 54,
        child: FilledButton.icon(
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add_circle_outline),
          label: Text(context.l10n.vehicleAddAnotherVehicle),
        ),
      ),
    ],
  );

  Widget _vehicleCard(VehicleDetails vehicle, int index) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: riderBorder),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 90,
              height: 80,
              decoration: BoxDecoration(
                color: RiderColors.accentSoft2,
                borderRadius: BorderRadius.circular(12),
              ),
              child: vehicle.type == 'Bike'
                  ? Image.asset(
                      'assets/brand/vehicle-bike.png',
                      fit: BoxFit.contain,
                    )
                  : Icon(
                      vehicle.type == 'Car'
                          ? Icons.directions_car_outlined
                          : Icons.pedal_bike,
                      color: riderAccent,
                      size: 46,
                    ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vehicle.type,
                    style: const TextStyle(color: RiderColors.inkMuted),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    vehicle.model,
                    style: const TextStyle(
                      fontFamily: 'Boing',
                      fontSize: 22,
                      color: riderInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: riderSurface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.confirmation_number_outlined,
                    color: riderInk,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.l10n.vehicleRegistrationNumber)),
                  Flexible(
                    child: Text(
                      vehicle.registration,
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                children: [
                  const Icon(Icons.description_outlined, color: riderInk),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.l10n.vehicleDocumentStatus)),
                  Text(
                    vehicle.verified ? 'Verified' : 'Not submitted',
                    style: TextStyle(
                      color: vehicle.verified
                          ? RiderColors.success3
                          : RiderColors.warning,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _openForm(index),
                icon: const Icon(Icons.edit_outlined),
                label: Text(context.l10n.vehicleEdit),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _remove(index),
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: Text(
                  context.l10n.commonRemove,
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _buildServerVehicle() {
    final record = _record!;
    final (status, color) = switch (record.review) {
      VehicleReviewState.verified => ('Verified', RiderColors.success3),
      VehicleReviewState.underReview => ('Under review', RiderColors.warning),
      VehicleReviewState.needsChanges => ('Needs changes', Colors.red),
      VehicleReviewState.notSubmitted => ('Not submitted', RiderColors.warning),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('My Vehicle', 'The vehicle you deliver with.'),
        const SizedBox(height: 24),
        if (record.review == VehicleReviewState.needsChanges)
          _notice(record.reviewMessage ?? 'SauriMart asked you to update your vehicle details.')
        else if (record.review == VehicleReviewState.verified)
          _notice('Your vehicle is verified.', positive: true)
        else
          _notice('Submitted. SauriMart reviews it with your identity documents.'),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: riderBorder),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 90,
                      height: 80,
                      color: RiderColors.accentSoft2,
                      child: record.photoUrl != null
                          ? Image.network(
                              record.photoUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(Icons.two_wheeler, color: riderAccent, size: 46),
                            )
                          : const Icon(Icons.two_wheeler, color: riderAccent, size: 46),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(record.type, style: const TextStyle(color: RiderColors.inkMuted)),
                        const SizedBox(height: 5),
                        Text(
                          record.model.isEmpty ? 'Vehicle' : record.model,
                          style: const TextStyle(fontFamily: 'Boing', fontSize: 22, color: riderInk),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: riderSurface, borderRadius: BorderRadius.circular(10)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.confirmation_number_outlined, color: riderInk),
                        const SizedBox(width: 12),
                        Expanded(child: Text(context.l10n.vehicleRegistrationNumber)),
                        Flexible(
                          child: Text(record.plate, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w500)),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        const Icon(Icons.description_outlined, color: riderInk),
                        const SizedBox(width: 12),
                        Expanded(child: Text(context.l10n.vehicleReviewStatus)),
                        Text(status, style: TextStyle(color: color)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.edit_outlined),
                label: Text(context.l10n.vehicleUpdateVehicle),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          context.l10n.vehicleToDeliverWithADifferent,
          style: TextStyle(color: RiderColors.inkMuted, fontSize: 13),
        ),
      ],
    );
  }
}
