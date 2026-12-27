///|
/// Basic scheduling: parse, describe, next/previous fire times.
fn main {
  let cron = @moonbit-cron.parse("0 9 * * MON-FRI").unwrap()
  println(cron.describe() + " / " + cron.describe_zh())
  let start : @moonbit-cron.DateTime = {
    year: 2026,
    month: 12,
    day: 24,
    hour: 12,
    minute: 0,
    second: 0,
  }
  println("Next 3 runs:")
  for run in cron.next_n(start, 3) {
    println("  " + run.to_string())
  }
  match cron.prev_before(start) {
    Some(prev) => println("Previous run: " + prev.to_string())
    None => println("No previous run")
  }
  // Month-end payroll schedule with Quartz L syntax.
  let payday = @moonbit-cron.parse("0 9 L * *").unwrap()
  println(payday.describe_zh())
  match payday.next_after(start) {
    Some(next) => println("Next payday: " + next.to_string())
    None => println("No payday run")
  }
}
