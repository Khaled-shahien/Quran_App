import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/sira/data/sira_catalog_parser.dart';

import 'sira_test_helpers.dart';

/// The parser refuses a catalog that would show something unsupported:
/// each case breaks one rule in a copy of the bundled file.
void main() {
  late String raw;

  setUpAll(() => raw = File(siraAssetPath).readAsStringSync());

  Map<String, dynamic> copy() => jsonDecode(raw) as Map<String, dynamic>;
  List<dynamic> battles(Map<String, dynamic> d) => d['battles'] as List;
  List<dynamic> companions(Map<String, dynamic> d) => d['companions'] as List;
  Map<String, dynamic> first(List<dynamic> list) =>
      list.first as Map<String, dynamic>;

  void rejects(String reason, void Function(Map<String, dynamic>) breakIt) {
    test('rejects $reason', () {
      final Map<String, dynamic> data = copy();
      breakIt(data);
      expect(() => parseSiraCatalog(jsonEncode(data)), throwsFormatException);
    });
  }

  test('accepts the bundled catalog', () {
    expect(() => parseSiraCatalog(raw), returnsNormally);
  });

  rejects('another schema version', (d) => d['schemaVersion'] = 2);
  rejects('a duplicate battle id', (d) {
    battles(d).add(battles(d).first);
  });
  rejects('a citation of an unknown book', (d) {
    (first(battles(d))['sources'] as List).add(<String, dynamic>{
      'ref': 'invented_book',
    });
  });
  rejects('an unknown evidence status', (d) {
    first(first(battles(d))['background'] as List)['status'] = 'certain';
  });
  rejects('an unknown battle kind', (d) {
    first(battles(d))['kind'] = 'war';
  });
  rejects('a Hijri month out of range', (d) {
    (first(battles(d))['hijri'] as Map)['month'] = 13;
  });
  rejects('a figure pointing at no profile', (d) {
    (first(battles(d))['figures'] as List).add(<String, dynamic>{
      'companion': 'nobody',
      'role': 'x',
    });
  });
  rejects('a participation the battle does not list', (d) {
    final Map<String, dynamic> c = companions(
      d,
    ).firstWhere((c) => (c as Map)['id'] == 'aisha');
    (c['battles'] as List).add(<String, dynamic>{
      'battle': 'tabuk',
      'role': 'x',
    });
  });
  rejects('a verse range that does not match its verses', (d) {
    final Map<String, dynamic> badr = first(battles(d));
    final Map<String, dynamic> q = first(badr['quran'] as List);
    q['to'] = (q['to'] as int) + 1;
  });
  rejects('an unknown companion category', (d) {
    (first(companions(d))['categories'] as List).add('heroes');
  });
  rejects('a missing category note', (d) {
    (d['categories'] as List).removeLast();
  });
  rejects('an empty companion name', (d) {
    first(companions(d))['name'] = '';
  });
  rejects('a figure of an unknown kind', (d) {
    first(first(battles(d))['stats'] as List)['kind'] = 'swords';
  });
  rejects('a figure that is not a positive number', (d) {
    first(first(battles(d))['stats'] as List)['value'] = 0;
  });
  rejects('a figure without the words it was read from', (d) {
    first(first(battles(d))['stats'] as List).remove('quote');
  });
}
