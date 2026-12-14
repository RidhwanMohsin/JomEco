/// Air quality bands of Malaysia's Air Pollutant Index (API/IPU).
enum AqiCategory {
  good('Good'),
  moderate('Moderate'),
  unhealthy('Unhealthy'),
  veryUnhealthy('Very unhealthy'),
  hazardous('Hazardous');

  const AqiCategory(this.label);

  final String label;

  static AqiCategory fromIndex(int index) {
    if (index <= 50) return AqiCategory.good;
    if (index <= 100) return AqiCategory.moderate;
    if (index <= 200) return AqiCategory.unhealthy;
    if (index <= 300) return AqiCategory.veryUnhealthy;
    return AqiCategory.hazardous;
  }
}

class AirQuality {
  const AirQuality({required this.index, required this.area});

  /// Air Pollutant Index value.
  final int index;

  /// Where the reading applies, for example "Johor Bahru".
  final String area;

  AqiCategory get category => AqiCategory.fromIndex(index);
}
