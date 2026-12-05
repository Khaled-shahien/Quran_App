import '../../../../core/result/result.dart';
import '../entities/sira_entities.dart';

abstract class SiraRepository {
  /// The bundled battles and companions, parsed and validated once.
  Future<Result<SiraCatalog>> getCatalog();
}
