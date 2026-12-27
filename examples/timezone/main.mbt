///|
/// Named time zones with DST: a weekday 09:00 New York schedule
/// reported in UTC, across the spring-forward transition.
fn main {
  let cron = @moonbit-cron.parse("0 9 * * MON-FRI").unwrap()
  let ny = @moonbit-cron.zone("America/New_York").unwrap()
  let shanghai = @moonbit-cron.zone("Asia/Shanghai").unwrap()
  // Friday before the 2026 spring-forward (Mar 8).
  let start : @moonbit-cron.DateTime = {
    year: 2026,
    month: 3,
    day: 6,
    hour: 12,
    minute: 0,
    second: 0,
  }
  println("Weekday 09:00 America/New_York, in UTC:")
  for run in cron.next_n_in_zone(start, 3, ny) {
    println("  " + run.to_string() + " UTC")
  }
  println("Same schedule in Asia/Shanghai (fixed UTC+08:00), in UTC:")
  for run in cron.next_n_in_zone(start, 3, shanghai) {
    println("  " + run.to_string() + " UTC")
  }
}
