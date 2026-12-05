/// Which of the two sections an item belongs to.
enum SiraKind { battle, companion }

/// A stable pointer to one battle or companion, used by favourites, search
/// results and links between the two sections.
class SiraItemKey {
  const SiraItemKey(this.kind, this.id);

  const SiraItemKey.battle(this.id) : kind = SiraKind.battle;
  const SiraItemKey.companion(this.id) : kind = SiraKind.companion;

  final SiraKind kind;
  final String id;

  /// `battle:badr`, `companion:abu_bakr`: the stored form.
  String get storageKey => '${kind.name}:$id';

  /// The route of the item's page.
  String get location => switch (kind) {
    SiraKind.battle => '/sira/battles/$id',
    SiraKind.companion => '/sira/companions/$id',
  };

  /// Reads [storageKey]'s form; null for anything else.
  static SiraItemKey? tryParse(String value) {
    final int colon = value.indexOf(':');
    if (colon <= 0 || colon == value.length - 1) return null;
    final String id = value.substring(colon + 1);
    return switch (value.substring(0, colon)) {
      'battle' => SiraItemKey.battle(id),
      'companion' => SiraItemKey.companion(id),
      _ => null,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is SiraItemKey && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => storageKey;
}
