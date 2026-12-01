import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../identity/identity_verification_service.dart';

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
  });
  final List<VehicleDetails> vehicles;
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

  @override
  void initState() {
    super.initState();
    _form = widget.vehicles.isEmpty;
    _model.addListener(_changed);
    _registration.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _model.dispose();
    _registration.dispose();
    super.dispose();
  }

  bool get _valid =>
      _type != null &&
      _model.text.trim().isNotEmpty &&
      _registration.text.trim().isNotEmpty &&
      _registrationDocument != null &&
      _vehiclePhoto != null;

  void _openForm([int? index]) {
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

  void _save() {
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
        title: const Text('Remove vehicle?'),
        content: const Text(
          'This removes the vehicle and its documents from this session.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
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
    appBar: AppBar(
      backgroundColor: riderSurface,
      leading: BackButton(
        onPressed: () {
          if (_form && widget.vehicles.isNotEmpty) {
            setState(() => _form = false);
          } else {
            Navigator.pop(context);
          }
        },
      ),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: _form ? _buildForm() : _buildVehicles(),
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
        style: const TextStyle(fontSize: 15, color: Color(0xFF46566D)),
      ),
    ],
  );

  Widget _notice(String text, {bool positive = false}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: positive ? const Color(0xFFE4F5E8) : const Color(0xFFFFF1E8),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          positive ? Icons.check_circle_outline : Icons.info_outline,
          color: positive ? const Color(0xFF168343) : riderAccent,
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
        'Your vehicle will need to be reviewed by SauriMart. Details are kept for this session until submission is available.',
      ),
      const SizedBox(height: 24),
      _label('Vehicle Type *'),
      RiderDropdown<String>(
        value: _type,
        label: 'Vehicle Type',
        icon: Icons.two_wheeler_outlined,
        hint: 'Select vehicle type',
        options: const [
          RiderDropdownOption(value: 'Bike', label: 'Bike'),
          RiderDropdownOption(value: 'Bicycle', label: 'Bicycle'),
          RiderDropdownOption(value: 'Car', label: 'Car'),
        ],
        onChanged: _busy ? null : (value) => setState(() => _type = value),
      ),
      const SizedBox(height: 18),
      _label('Make and Model *'),
      TextField(
        controller: _model,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.directions_bike_outlined),
          hintText: 'e.g. Honda CG 125',
        ),
      ),
      const SizedBox(height: 18),
      _label('Registration Number (Plate Number) *'),
      TextField(
        controller: _registration,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.confirmation_number_outlined),
          hintText: 'e.g. GH-123-16',
        ),
      ),
      const SizedBox(height: 26),
      const Text(
        'Vehicle Documents *',
        style: TextStyle(fontFamily: 'Boing', fontSize: 21, color: riderInk),
      ),
      const SizedBox(height: 4),
      const Text(
        'Capture clear photos of the required documents.',
        style: TextStyle(color: Color(0xFF46566D)),
      ),
      const SizedBox(height: 14),
      _document(
        'Vehicle Photo',
        'A clear photo of your vehicle',
        _vehiclePhoto != null,
        _captureVehiclePhoto,
      ),
      const SizedBox(height: 10),
      _document(
        'Vehicle Registration Card',
        'Front or full document',
        _registrationDocument != null,
        () => _capture(true),
      ),
      const SizedBox(height: 10),
      _document(
        'Roadworthy Certificate',
        'If required',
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
          child: const Text('Open app settings'),
        ),
      const SizedBox(height: 28),
      SizedBox(
        height: 54,
        child: FilledButton.icon(
          onPressed: _valid && !_busy ? _save : null,
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Save Vehicle'),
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
                style: const TextStyle(fontSize: 12, color: Color(0xFF526581)),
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
          label: const Text('Add Another Vehicle'),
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
                color: const Color(0xFFFFF1E8),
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
                    style: const TextStyle(color: Color(0xFF526581)),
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
                  const Expanded(child: Text('Registration Number')),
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
                  const Expanded(child: Text('Document Status')),
                  Text(
                    vehicle.verified ? 'Verified' : 'Not submitted',
                    style: TextStyle(
                      color: vehicle.verified
                          ? const Color(0xFF168343)
                          : const Color(0xFF85551C),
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
                label: const Text('Edit'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _remove(index),
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text(
                  'Remove',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
