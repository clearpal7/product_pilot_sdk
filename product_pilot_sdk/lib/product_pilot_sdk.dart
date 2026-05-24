/// ProductPilot Flutter SDK.
///
/// This barrel re-exports every public symbol from the canonical
/// `product_pilot.dart` entry point. Both imports work and produce the
/// same surface:
///
/// ```dart
/// import 'package:product_pilot_sdk/product_pilot.dart';      // preferred
/// import 'package:product_pilot_sdk/product_pilot_sdk.dart';  // also OK
/// ```
///
/// The `product_pilot.dart` entry exists for readability — the SDK's
/// public facade class is `ProductPilot`, so `import '… / product_pilot.dart'`
/// reads naturally. pub.dev recommends the package-name-matching variant for
/// discoverability, so this file is the alias.
library product_pilot_sdk;

export 'product_pilot.dart';
