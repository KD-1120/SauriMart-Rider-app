import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../l10n/l10n.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _muted = RiderColors.inkMuted;

class DeliveryRequest {
  const DeliveryRequest({
    required this.merchant,
    required this.pickup,
    required this.dropoff,
    required this.pickupDistance,
    required this.dropoffDistance,
    required this.duration,
    required this.distance,
    required this.amount,
    required this.icon,
    this.expiresAt,
    this.id,
    this.pickupLatitude,
    this.pickupLongitude,
    this.dropoffLatitude,
    this.dropoffLongitude,
    this.currency = 'GHS',
  });
  final String merchant,
      pickup,
      dropoff,
      pickupDistance,
      dropoffDistance,
      duration,
      distance,
      amount;
  final IconData icon;
  final DateTime? expiresAt;
  final String? id;
  final String currency;
  final double? pickupLatitude,
      pickupLongitude,
      dropoffLatitude,
      dropoffLongitude;
}

const sampleHomeRequests = <DeliveryRequest>[
  DeliveryRequest(
    merchant: 'SauriMart Supermarket',
    pickup: 'Osu, Accra',
    dropoff: 'Cantonments',
    pickupDistance: '2.4 km',
    dropoffDistance: '5.8 km',
    duration: '24 min',
    distance: '6.2 km',
    amount: '18.50',
    icon: Icons.shopping_cart_outlined,
  ),
  DeliveryRequest(
    merchant: "Mama's Kitchen",
    pickup: 'East Legon',
    dropoff: 'Adjiringanor',
    pickupDistance: '1.9 km',
    dropoffDistance: '4.7 km',
    duration: '20 min',
    distance: '5.1 km',
    amount: '16.00',
    icon: Icons.restaurant_rounded,
  ),
  DeliveryRequest(
    merchant: 'City Groceries',
    pickup: 'Madina',
    dropoff: 'Atomic Junction',
    pickupDistance: '3.2 km',
    dropoffDistance: '7.3 km',
    duration: '28 min',
    distance: '7.9 km',
    amount: '21.00',
    icon: Icons.shopping_basket_outlined,
  ),
];

class RiderDashboard extends StatefulWidget {
  const RiderDashboard({
    super.key,
    required this.requests,
    required this.online,
    required this.onOnlineChanged,
    required this.onAccept,
    this.balance = '31.15',
    this.name = 'KD',
    this.currency = 'GHS',
    this.onViewAll,
  });
  final List<DeliveryRequest> requests;
  final bool online;
  final ValueChanged<bool> onOnlineChanged;
  final ValueChanged<DeliveryRequest> onAccept;
  final String balance, name;
  final String currency;
  final VoidCallback? onViewAll;

  @override
  State<RiderDashboard> createState() => _RiderDashboardState();
}

class _RiderDashboardState extends State<RiderDashboard> {
  bool _showBalance = true;
  @override
  Widget build(BuildContext context) {
    final requests = widget.online ? widget.requests : <DeliveryRequest>[];
    final displayed = requests.take(3).toList();
    final name = widget.name.trim();
    final firstName = name.isEmpty ? 'Rider' : name.split(RegExp(r'\s+')).first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipPath(
          clipper: _WelcomeClipper(),
          child: Container(
            height:
                150 +
                (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2) *
                    160,
            color: _orange,
            padding: const EdgeInsets.only(bottom: 7),
            child: ClipPath(
              clipper: _WelcomeClipper(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/brand/home-rider-banner.webp',
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    excludeFromSemantics: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          context.l10n.dashboardWelcomeBack,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontFamily: 'Boing',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          firstName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontFamily: 'Boing',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: 50,
                          height: 3,
                          decoration: BoxDecoration(
                            color: _orange,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: widget.online
                ? const Color(0xFFF1F7F2)
                : const Color(0xFFF1F3F6),
            border: Border.all(
              color: widget.online
                  ? const Color(0xFF9BDF9E)
                  : const Color(0xFFD5DEE8),
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Material(
            color: Colors.transparent,
            child: SwitchListTile(
              secondary: Icon(
                Icons.circle,
                size: 15,
                color: widget.online ? const Color(0xFF27B143) : _muted,
              ),
              value: widget.online,
              onChanged: widget.onOnlineChanged,
              activeTrackColor: const Color(0xFF29AD3D),
              title: Text(
                widget.online ? 'You are Online' : 'You are Offline',
                style: TextStyle(
                  color: widget.online ? const Color(0xFF08620F) : _navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
              subtitle: Text(
                widget.online
                    ? 'Receiving nearby delivery offers'
                    : 'Go online to see delivery requests',
                style: const TextStyle(color: _navy, fontSize: 13),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFF2F5F8), Color(0xFFFAF9F7)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.dashboardAvailableBalance,
                      style: TextStyle(color: _muted, fontSize: 15),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _showBalance
                                ? '${riderCurrencySymbol(widget.currency)}${widget.balance}'
                                : '••••••',
                            style: const TextStyle(
                              color: _navy,
                              fontSize: 26,
                              fontFamily: 'Boing',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _showBalance
                              ? 'Hide balance'
                              : 'Show balance',
                          onPressed: () =>
                              setState(() => _showBalance = !_showBalance),
                          icon: Icon(
                            _showBalance
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: _muted,
                            size: 21,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 50, color: const Color(0xFFCCD6E1)),
              const SizedBox(width: 12),
              Image.asset(
                'assets/brand/home-wallet.webp',
                width: 85,
                height: 75,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.dashboardAvailableRequests,
                style: TextStyle(
                  color: _navy,
                  fontSize: 21,
                  fontFamily: 'Boing',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: requests.isEmpty ? null : widget.onViewAll,
              style: TextButton.styleFrom(foregroundColor: _orange),
              child: Text(
                'View all${requests.isNotEmpty ? ' (${requests.length})' : ''} →',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        if (requests.isEmpty) ...[
          const SizedBox(height: 34),
          Image.asset(
            'assets/brand/home-empty-map.webp',
            width: 185,
            height: 145,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: 14),
          Text(
            widget.online
                ? 'No delivery requests nearby\nright now.'
                : 'Go online to see nearby delivery requests.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _navy, fontSize: 17, height: 1.4),
          ),
          const SizedBox(height: 65),
        ] else ...[
          const SizedBox(height: 8),
          for (final request in displayed)
            _RequestCard(
              request: request,
              onAccept: () => widget.onAccept(request),
            ),
        ],
      ],
    );
  }
}

class _WelcomeClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 25)
    ..quadraticBezierTo(0, 0, 28, 0)
    ..lineTo(s.width - 50, 0)
    ..quadraticBezierTo(s.width, 0, s.width, 45)
    ..lineTo(s.width, s.height - 36)
    ..quadraticBezierTo(s.width, s.height + 8, s.width * .52, s.height - 10)
    ..quadraticBezierTo(s.width * .15, s.height - 28, 0, s.height)
    ..close();
  @override
  bool shouldReclip(_WelcomeClipper oldClipper) => false;
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onAccept});
  final DeliveryRequest request;
  final VoidCallback onAccept;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE5EBF2)),
    ),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: RiderColors.surfaceWarm,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(request.icon, color: const Color(0xFFD96200)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.merchant,
                    style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w500,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  _location(
                    Icons.location_on,
                    _navy,
                    request.pickupDistance.isEmpty
                        ? request.pickup
                        : '${request.pickup} (${request.pickupDistance})',
                  ),
                  _location(
                    Icons.location_on,
                    _orange,
                    request.dropoffDistance.isEmpty
                        ? request.dropoff
                        : '${request.dropoff} (${request.dropoffDistance})',
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              request.amount == '—'
                  ? ''
                  : '${riderCurrencySymbol(request.currency)}${request.amount}',
              style: const TextStyle(color: _navy, fontSize: 14),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: RiderColors.tintGrey,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.delivery_dining_rounded,
                      size: 18,
                      color: _navy,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        [
                          if (request.duration.isNotEmpty)
                            '~ ${request.duration}',
                          if (request.distance.isNotEmpty) request.distance,
                        ].join('    |    '),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _navy, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 40,
              child: FilledButton(
                onPressed: onAccept,
                style: FilledButton.styleFrom(
                  backgroundColor: _orange,
                  foregroundColor: Colors.white,
                ),
                child: Text(context.l10n.dashboardView),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  Widget _location(IconData icon, Color color, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Row(
      children: [
        Icon(icon, color: color, size: 15),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: _navy, fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}
