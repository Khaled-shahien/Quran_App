import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_app/features/recitation/domain/entities/recitation.dart';
import 'package:sakina_app/features/recitation/presentation/providers/recitation_downloads_controller.dart';

import 'fakes.dart';

class _SlowRepository extends FakeRepository {
  final cleanedUp = Completer<void>();
  int started = 0;
  final _bodies = <StreamController<DownloadProgress>>[];
  StreamController<DownloadProgress> get body => _bodies.last;

  @override
  Stream<DownloadProgress> download(int r, int s) {
    started++;
    _bodies.add(
      StreamController<DownloadProgress>(
        // The partial file is deleted before a cancelled download lets go.
        onCancel: () => cleanedUp.future,
      ),
    );
    addTearDown(body.close);
    return body.stream;
  }
}

void main() {
  test('a cancelled download disappears at once and is no failure', () async {
    final repository = _SlowRepository();
    final downloads = RecitationDownloadsController(repository: repository);
    final result = downloads.start(7, 2);
    repository.body.add(const DownloadProgress(received: 5, total: 10));
    await pumpEventQueue();
    expect(downloads.progressOf(7, 2)?.fraction, 0.5);

    final cancelled = downloads.cancel(7, 2);
    expect(downloads.progressOf(7, 2), isNull);
    expect(await result, isNull);

    // Not started again over a file that is still being removed.
    expect(await downloads.start(7, 2), isNull);
    expect(repository.started, 1);
    repository.cleanedUp.complete();
    await cancelled;
    unawaited(downloads.start(7, 2));
    expect(repository.started, 2);
  });

  test('a download that fails says so', () async {
    final repository = _SlowRepository();
    final downloads = RecitationDownloadsController(repository: repository);
    final result = downloads.start(7, 2);
    repository.body.addError(Exception('lost'));
    repository.cleanedUp.complete();
    expect(await result, isFalse);
    expect(downloads.progressOf(7, 2), isNull);
  });
}
