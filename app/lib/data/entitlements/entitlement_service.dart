/// Features that a future plan or account could gate. v1 unlocks all of them.
enum Feature { export4k, hdrExport, proEffects, removeWatermark, cloudBackup }

abstract interface class EntitlementService {
  bool isEnabled(Feature feature);
  Stream<Set<Feature>> get enabledFeatures;
}

class AllFeaturesUnlocked implements EntitlementService {
  static final _all = Set<Feature>.unmodifiable(Feature.values);

  @override
  bool isEnabled(Feature feature) => feature != Feature.cloudBackup;

  @override
  Stream<Set<Feature>> get enabledFeatures =>
      Stream.value(_all.where(isEnabled).toSet());
}
