import 'package:material_ui/material_ui.dart';

class RiderCountryFlag extends StatelessWidget {
  const RiderCountryFlag({super.key, required this.country, this.imageUrl});
  final String country;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 16,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(2),
      border: Border.all(color: const Color(0xFFD9DEE5), width: 0.5),
    ),
    child: imageUrl != null && Uri.tryParse(imageUrl!)?.scheme == 'https'
        ? Image.network(
            imageUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(Icons.public, size: 12),
          )
        : country.toUpperCase() == 'GH'
        ? Stack(
            alignment: Alignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: ColoredBox(color: Color(0xFFCE1126))),
                  Expanded(child: ColoredBox(color: Color(0xFFFCD116))),
                  Expanded(child: ColoredBox(color: Color(0xFF006B3F))),
                ],
              ),
              const Icon(Icons.star, color: Colors.black, size: 6),
            ],
          )
        : country.toUpperCase() == 'NG'
        ? const Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ColoredBox(color: Color(0xFF008753))),
              Expanded(child: ColoredBox(color: Colors.white)),
              Expanded(child: ColoredBox(color: Color(0xFF008753))),
            ],
          )
        : const Icon(Icons.public, size: 12),
  );
}
