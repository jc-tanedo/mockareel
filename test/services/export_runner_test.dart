import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/services/export_background_session.dart';
import 'package:mockareel/services/export_runner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cancelled export releases its session and can be retried', () async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ExportBackgroundSession.channel, (
      call,
    ) async {
      calls.add(call);
      return call.method == 'start' ? true : null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        ExportBackgroundSession.channel,
        null,
      ),
    );
    final started = Completer<void>();
    final encode = Completer<String>();
    final cancellation = Completer<void>();
    final outputs = <String>[];
    final runner = ExportRunner(
      onChanged: () {},
      cancelNative: () {
        encode.complete('cancelled.mp4');
        return cancellation.future;
      },
    );

    final pending = runner.run(
      title: 'Reel',
      initialStatus: 'Preparing',
      prepare: () async => true,
      export: () {
        started.complete();
        return encode.future;
      },
      onComplete: (path) async => outputs.add(path),
    );
    await started.future;
    final cancelled = runner.cancel();
    await Future<void>.delayed(Duration.zero);
    final runningDuringCancel = runner.running;
    cancellation.complete();
    await cancelled;
    await pending;
    expect(runningDuringCancel, isTrue);
    expect(runner.running, isFalse);
    expect(outputs, isEmpty);

    await runner.run(
      title: 'Reel',
      initialStatus: 'Preparing',
      prepare: () async => true,
      export: () async => 'retry.mp4',
      onComplete: (path) async => outputs.add(path),
    );
    expect(outputs, ['retry.mp4']);
    expect(
      calls
          .where((call) => call.method == 'finish')
          .map((call) => call.arguments),
      [
        {'complete': false},
        {'complete': true},
      ],
    );
  });
}
