import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/prayers/domain/country_names_en.dart';

void main() {
  test('every country of the city list has an English name', () {
    final list =
        jsonDecode(File('assets/prayer_cities.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(
      countryNamesEn.keys.toSet(),
      (list['countries'] as Map).keys.toSet(),
    );
  });
}
