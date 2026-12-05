import '../entities/sira_entities.dart';

/// Arabic punctuation used to join content for display and sharing.
const String arabicComma = '، ';
const String arabicSemicolon = '؛ ';

/// How a citation reads: «title، chapter».
String citationText(SiraCatalog catalog, RefCite cite) {
  final String title = catalog.references[cite.refId]?.title ?? cite.refId;
  final String? at = cite.at;
  return at == null || at.isEmpty ? title : '$title$arabicComma$at';
}

/// Several citations on one line.
String citationsLine(SiraCatalog catalog, Iterable<RefCite> cites) =>
    cites.map((c) => citationText(catalog, c)).join(arabicSemicolon);
