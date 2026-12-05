/// Optional: print an extra human line at the start of a test.
///
/// Prefer **descriptive `group` / `test` names** — the repo `dart_test.yaml`
/// uses the **expanded** reporter so each test already prints one line
/// (path + group + name) when it runs.
void logTestPurpose(String sentence) {
  // ignore: avoid_print
  print('Purpose: $sentence');
}
