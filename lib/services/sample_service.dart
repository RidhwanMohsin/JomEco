/// Implemented by every data source. The UI shows a "Sample data" badge
/// whenever [isSample] is true, so sample values are never shown as live.
abstract interface class DataSource {
  bool get isSample;
}
