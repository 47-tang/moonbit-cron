///|
fn main {
  let expr = "0 9 * * MON-FRI"
  match @moonbit-cron.parse(expr) {
    Ok(cron) => {
      println("Schedule: " + expr)
      println("  " + cron.describe() + " / " + cron.describe_zh())
      let start : @moonbit-cron.DateTime = {
        year: 2026,
        month: 12,
        day: 24,
        hour: 12,
        minute: 0,
        second: 0,
      }
      println("Next 5 runs after " + start.to_string() + ":")
      for run in cron.next_n(start, 5) {
        println("  " + run.to_string())
      }
      // The same schedule read as UTC+08:00, reported back in UTC.
      match cron.next_after_in_offset(start, 480) {
        Some(next_utc) =>
          println(
            "Next run in UTC (schedule at UTC+08:00): " + next_utc.to_string(),
          )
        None => println("No upcoming run")
      }
      // Seconds and conflict detection.
      let every20 = @moonbit-cron.parse("*/20 * * * * *").unwrap()
      println("*/20 * * * * * -> " + every20.describe())
      let daily = @moonbit-cron.parse("0 9 * * *").unwrap()
      println(
        "Collides with daily 09:00 within 7 days: " +
        cron.conflicts_with(daily, start, 7).to_string(),
      )
    }
    Err(e) => println("parse error: " + e)
  }
  // Quartz-style specials, reverse lookup, canonical form, jitter.
  let payday = @moonbit-cron.parse("0 9 L * *").unwrap()
  println("0 9 L * * -> " + payday.describe() + " / " + payday.describe_zh())
  let first_monday = @moonbit-cron.parse("0 9 * * MON#1").unwrap()
  println("0 9 * * MON#1 -> " + first_monday.describe_zh())
  let start : @moonbit-cron.DateTime = {
    year: 2026,
    month: 12,
    day: 24,
    hour: 12,
    minute: 0,
    second: 0,
  }
  match payday.next_after(start) {
    Some(next) => println("Next payday run: " + next.to_string())
    None => println("No upcoming payday run")
  }
  match payday.prev_before(start) {
    Some(prev) => println("Previous payday run: " + prev.to_string())
    None => println("No previous payday run")
  }
  println(
    "Canonical form of 0 9 * * MON-FRI: " +
    @moonbit-cron.parse("0 9 * * MON-FRI").unwrap().to_expression(),
  )
  match payday.next_after_jittered(start, "host-a", 300) {
    Some(jittered) =>
      println(
        "Jittered next run (seed host-a, up to 5m): " +
        jittered.to_string_seconds(),
      )
    None => println("No jittered run")
  }
}
