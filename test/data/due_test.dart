import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/due.dart';

void main() {
  // Friday 8 January 2027: the last day of its week.
  final friday = DateTime(2027, 1, 8);
  final tuesday = DateTime(2027, 1, 5);

  test('the week runs Saturday to Friday', () {
    expect(weekEnd(tuesday), friday);
    expect(weekEnd(friday), friday);
    expect(weekEnd(DateTime(2027, 1, 9)), DateTime(2027, 1, 15));
    expect(weekEnd(DateTime(2026, 12, 28)), DateTime(2027, 1, 1));
  });

  test('each choice gives its due date', () {
    expect(Due.today(tuesday), Due(DuePeriod.day, tuesday));
    expect(Due.tomorrow(DateTime(2026, 12, 31)).date, DateTime(2027, 1, 1));
    expect(Due.thisWeek(tuesday), Due(DuePeriod.week, friday));
    expect(
      Due.month(DateTime(2027, 2, 10)),
      Due(DuePeriod.month, DateTime(2027, 2, 28)),
    );
    expect(Due.month(DateTime(2028, 2)).date, DateTime(2028, 2, 29));
  });

  test('the section depends on the due date and today', () {
    TaskSection at(DateTime? due, [DateTime? today]) =>
        sectionFor(due, today ?? tuesday);

    expect(at(null), TaskSection.noDate);
    expect(at(DateTime(2027, 1, 4)), TaskSection.overdue);
    expect(at(tuesday), TaskSection.today);
    expect(at(DateTime(2027, 1, 6)), TaskSection.tomorrow);
    expect(at(friday), TaskSection.thisWeek);
    expect(at(DateTime(2027, 1, 9)), TaskSection.thisMonth);
    expect(at(DateTime(2027, 1, 31)), TaskSection.thisMonth);
    expect(at(DateTime(2027, 2, 1)), TaskSection.later);
    // On a Friday, Saturday is still "tomorrow".
    expect(at(DateTime(2027, 1, 9), friday), TaskSection.tomorrow);
    // A week that crosses into January.
    expect(
      at(DateTime(2027, 1, 1), DateTime(2026, 12, 28)),
      TaskSection.thisWeek,
    );
  });

  test('the due text shows what was chosen', () {
    expect(Due(DuePeriod.week, friday).describe(tuesday), 'Due Fri 8 Jan');
    expect(Due.month(DateTime(2027, 3)).describe(tuesday), 'Due March 2027');
    expect(
      Due(DuePeriod.day, DateTime(2028, 1, 1)).describe(tuesday),
      'Due Sat 1 Jan 2028',
    );
  });
}
