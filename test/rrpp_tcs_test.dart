import 'package:blow_nights/screens/business/rrpp_screens.dart';
import 'package:blow_nights/widgets/address_autocomplete.dart';
import 'package:flutter_test/flutter_test.dart';

/// RRPP parties with TCS Gate: what the form sends (functions/lib/tcsRrpp.js checks it).
void main() {
  test('the hour goes in UTC, and the code only when there is one', () {
    final startsAt = DateTime(2027, 1, 15, 23);
    expect(rrppTcsFields(startsAt: startsAt, capacity: 80, linkCode: '  ', placeId: 'ChIJ_place', country: 'ES'), {
      'startsAt': startsAt.toUtc().toIso8601String(),
      'capacity': 80,
      'placeId': 'ChIJ_place',
      'country': 'ES',
    });
    expect(rrppTcsFields(startsAt: startsAt, capacity: 80, linkCode: ' K7Q2-M9XD ')['linkCode'], 'K7Q2-M9XD');
  });

  test('the country comes from the Google place', () {
    expect(placeCountry([
      {'types': ['locality'], 'shortText': 'Madrid'},
      {'types': ['country', 'political'], 'shortText': 'ES'},
    ]), 'ES');
    expect(placeCountry(null), isNull);
  });
}
