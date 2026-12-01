import 'package:material_ui/material_ui.dart';

class AuthCityFooter extends StatelessWidget {
  const AuthCityFooter({super.key});

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/auth-city-footer.webp',
    width: double.infinity,
    fit: BoxFit.fitWidth,
    excludeFromSemantics: true,
  );
}
