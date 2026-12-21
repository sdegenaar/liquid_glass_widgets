import 'dart:async';

import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Enable leak_tracker so tests opting in via
  // `experimentalLeakTesting: LeakTesting.settings.withTrackedAll()...`
  // actually enforce leak checks, while keeping existing tests opt-in.
  LeakTesting.enable();
  LeakTesting.settings = LeakTesting.settings.withIgnoredAll();
  await testMain();
}
