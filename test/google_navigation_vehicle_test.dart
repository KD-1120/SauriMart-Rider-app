import 'package:flutter_test/flutter_test.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart'
    as google;
import 'package:saurimart_rider/features/navigation/google_guidance_screen.dart';

void main() {
  test('chooses the travel mode for the vehicle types used by the app', () {
    expect(travelModeFor('Bike'), google.NavigationTravelMode.twoWheeler);
    expect(travelModeFor('Motorcycle'), google.NavigationTravelMode.twoWheeler);
    expect(travelModeFor('Bicycle'), google.NavigationTravelMode.cycling);
    expect(travelModeFor('Car'), google.NavigationTravelMode.driving);
  });
}
