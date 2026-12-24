///|
fn main {
  let expr = "0 9 * * MON-FRI"
  match @moonbit-cron.parse(expr) {
    Ok(cron) => {
      println("Schedule: " + expr + " (weekdays at 09:00)")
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
    }
    Err(e) => println("parse error: " + e)
  }
}
