import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme_notifier.dart';

enum WelcomeStage { intro, meet }

@immutable
class WelcomeViewState {
  const WelcomeViewState({
    this.stage = WelcomeStage.intro,
    this.isEntering = false,
  });

  final WelcomeStage stage;
  final bool isEntering;

  WelcomeViewState copyWith({WelcomeStage? stage, bool? isEntering}) {
    return WelcomeViewState(
      stage: stage ?? this.stage,
      isEntering: isEntering ?? this.isEntering,
    );
  }
}

class WelcomeController extends Notifier<WelcomeViewState> {
  @override
  WelcomeViewState build() => const WelcomeViewState();

  void setStage(WelcomeStage stage) {
    if (state.stage == stage) return;
    state = state.copyWith(stage: stage);
  }

  void beginEntering() {
    if (state.isEntering) return;
    state = state.copyWith(isEntering: true);
  }

  void cancelEntering() {
    if (!state.isEntering) return;
    state = state.copyWith(isEntering: false);
  }

  Future<void> persistOnboardingComplete() async {
    await ref.read(themeNotifierProvider.notifier).setOnboardingCompleted(true);
    if (!ref.mounted) return;
  }
}

final welcomeControllerProvider =
    NotifierProvider<WelcomeController, WelcomeViewState>(
      WelcomeController.new,
    );
