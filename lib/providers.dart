import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dataset.dart';
import 'notifications.dart';
import 'progress.dart';
import 'sfx.dart';
import 'tts.dart';

final datasetProvider = Provider<DatasetService>((ref) => DatasetService());

/// Loaded once at startup; holds the full index (7298 words).
final datasetReadyProvider = FutureProvider<DatasetService>((ref) async {
  final ds = ref.watch(datasetProvider);
  await ds.load();
  return ds;
});

final progressProvider = ChangeNotifierProvider<ProgressStore>((ref) {
  return ProgressStore();
});

final progressReadyProvider = FutureProvider<ProgressStore>((ref) async {
  // .notifier: take the instance without subscribing to its
  // notifications — otherwise every settings change would re-run
  // this future, flash the loading screen and reset the nav tab.
  final p = ref.watch(progressProvider.notifier);
  await p.load();
  return p;
});

final ttsProvider = Provider<TtsService>((ref) => TtsService());

final sfxProvider = Provider<Sfx>((ref) {
  final s = Sfx();
  ref.onDispose(s.dispose);
  // mirror the persisted toggle
  s.enabled = ref.watch(progressProvider).sfxOn;
  return s;
});

/// false = en-US, true = en-GB
final britishAccentProvider = StateProvider<bool>((ref) => false);

final notificationProvider =
    Provider<NotificationService>((ref) => NotificationService());
