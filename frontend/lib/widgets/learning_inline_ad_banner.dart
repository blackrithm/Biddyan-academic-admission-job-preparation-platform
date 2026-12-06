export 'learning_inline_ad_banner_stub.dart'
    if (dart.library.js_interop) 'learning_inline_ad_banner_web.dart';

bool shouldShowLearningAd(int zeroBasedIndex) =>
    zeroBasedIndex >= 0 && zeroBasedIndex % 5 == 0;
