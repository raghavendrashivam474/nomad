/// Identifies which Android starter template to generate.
///
/// Each value represents a complete, self-contained Android application.
/// Templates share only the Gradle/Manifest build infrastructure and
/// the template-selection mechanism — never application logic, UI,
/// data models, or persistence.
enum AndroidStarterTemplate {
  counter('Counter Demo', 'Interactive counter'),
  memo('Memo', 'Notes manager'),
  penny('Penny', 'Expense tracker'),
  progress('Progress', 'Learning tracker'),
  goodHours('GoodHours', 'Volunteer tracker');

  final String displayName;
  final String description;

  const AndroidStarterTemplate(this.displayName, this.description);
}
