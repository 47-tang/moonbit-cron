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
}
