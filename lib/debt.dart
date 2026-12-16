import 'reminders.dart';

// Fixed simple interest. Rates are in hundredths of one percent.
int repaymentTotal(int principal, int basisPoints, int months) =>
    principal + (principal * basisPoints * months + 60000) ~/ 120000;

class Installment {
  final DateTime due;
  final int amount, remaining;
  Installment(this.due, this.amount, this.remaining);
}

List<Installment> schedule(DateTime first, int months, int total, int paid) {
  final each = total ~/ months, extra = total % months;
  var credit = paid;
  return List.generate(months, (i) {
    final amount = each + (i < extra ? 1 : 0);
    final applied = credit.clamp(0, amount);
    credit -= applied;
    return Installment(nextMonth(first, i), amount, amount - applied);
  });
}
