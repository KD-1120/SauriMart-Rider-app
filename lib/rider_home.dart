import 'package:material_ui/material_ui.dart';

const _navy = Color(0xFF10283F);
const _orange = Color(0xFFC94313);
const _requests = [
  (pickup: 'Osu', dropoff: 'Labone', distance: '3.2 km', offer: '28.00'),
  (
    pickup: 'East Legon',
    dropoff: 'Airport Residential',
    distance: '5.4 km',
    offer: '42.00',
  ),
];

class RiderHome extends StatefulWidget {
  const RiderHome({super.key});

  @override
  State<RiderHome> createState() => _RiderHomeState();
}

class _RiderHomeState extends State<RiderHome> {
  bool _online = true;
  int _tab = 0;
  final _bids = <int, String>{};

  Future<void> _placeBid(int index) async {
    final amount = await showDialog<String>(
      context: context,
      builder: (_) =>
          _BidDialog(initialAmount: _bids[index] ?? _requests[index].offer),
    );
    if (mounted && amount != null) setState(() => _bids[index] = amount);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F7),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFFFE6D9),
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: _orange),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.gavel_outlined),
            label: 'Bids',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: 'Earnings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Account',
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              key: PageStorageKey(_tab),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
              children: [
                if (_tab == 0) ...[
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
                              TextSpan(text: 'SauriMart '),
                              TextSpan(
                                text: 'Rider',
                                style: TextStyle(color: _orange),
                              ),
                            ],
                          ),
                          style: TextStyle(
                            color: _navy,
                            fontSize: 22,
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
                            content: const Text('No new notifications.'),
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
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Good morning, Ama',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 29,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Row(
                    children: [
                      Icon(Icons.place, size: 19, color: _orange),
                      SizedBox(width: 5),
                      Text(
                        'Accra',
                        style: TextStyle(color: _navy, fontSize: 17),
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                  Card(
                    margin: EdgeInsets.zero,
                    color: _navy,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: SwitchListTile(
                      value: _online,
                      onChanged: (value) => setState(() => _online = value),
                      activeTrackColor: const Color(0xFF25833A),
                      title: Text(
                        _online ? 'You’re online' : 'You’re offline',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        _online
                            ? 'Available for delivery requests'
                            : 'Go online to see delivery requests',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Nearby requests',
                          style: TextStyle(
                            color: _navy,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${_online ? _requests.length : 0} available',
                        style: const TextStyle(color: _navy),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_online)
                    for (var index = 0; index < _requests.length; index++)
                      _requestCard(index)
                  else
                    const Text('Go online to view nearby requests.'),
                ],
                if (_tab == 1) ...[
                  const Text(
                    'Bids',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_bids.isEmpty) const Text('No bids yet.'),
                  for (final bid in _bids.entries)
                    ListTile(
                      title: Text(
                        '${_requests[bid.key].pickup} to ${_requests[bid.key].dropoff}',
                      ),
                      subtitle: const Text('Preview bid'),
                      trailing: Text('GH₵ ${bid.value}'),
                    ),
                ],
                if (_tab == 2) ...[
                  const Text(
                    'Earnings',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text('No earnings to show in this preview.'),
                ],
                if (_tab == 3) ...[
                  const Text(
                    'Account',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const ListTile(
                    leading: Icon(Icons.person_outline),
                    title: Text('Ama'),
                    subtitle: Text('Accra · Preview rider'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Exit preview'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _requestCard(int index) {
    final request = _requests[index];
    final label = _bids.containsKey(index) ? 'Edit bid' : 'Place bid';
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _stop(request.pickup, _orange, 'Pickup')),
                const SizedBox(width: 6),
                Chip(
                  avatar: const Icon(
                    Icons.place_outlined,
                    color: _navy,
                    size: 17,
                  ),
                  label: Text(request.distance),
                  backgroundColor: const Color(0xFFFFEEE3),
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 5),
              child: Container(
                height: 12,
                width: 2,
                color: const Color(0xFFB4BCC3),
              ),
            ),
            _stop(request.dropoff, _navy, 'Drop-off'),
            const Divider(height: 20),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Customer offer'),
                    Text(
                      'GH₵ ${request.offer}',
                      style: const TextStyle(
                        color: _orange,
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (index == 0)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _orange,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _placeBid(index),
                    child: Text(label),
                  )
                else
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: _navy),
                    onPressed: () => _placeBid(index),
                    child: Text(label),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stop(String name, Color color, String label) {
    return Row(
      children: [
        Icon(Icons.circle, size: 12, color: color),
        const SizedBox(width: 10),
        Flexible(
          child: Semantics(
            label: '$label: $name',
            excludeSemantics: true,
            child: Text(
              name,
              style: const TextStyle(
                color: _navy,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BidDialog extends StatefulWidget {
  const _BidDialog({required this.initialAmount});

  final String initialAmount;

  @override
  State<_BidDialog> createState() => _BidDialogState();
}

class _BidDialogState extends State<_BidDialog> {
  final _form = GlobalKey<FormState>();

  void _submit() {
    if (!_form.currentState!.validate()) return;
    _form.currentState!.save();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Your bid'),
      content: Form(
        key: _form,
        child: TextFormField(
          initialValue: widget.initialAmount,
          decoration: const InputDecoration(
            labelText: 'Bid amount',
            prefixText: 'GH₵ ',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onFieldSubmitted: (_) => _submit(),
          validator: (value) {
            final amount = value?.trim() ?? '';
            if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(amount) ||
                double.parse(amount) <= 0) {
              return 'Enter a positive amount with up to two decimal places.';
            }
            return null;
          },
          onSaved: (value) =>
              Navigator.of(context)
                  .pop(double.parse(value!.trim()).toStringAsFixed(2)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save preview bid')),
      ],
    );
  }
}
