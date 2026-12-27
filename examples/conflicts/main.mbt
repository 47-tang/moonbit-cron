///|
/// Conflict detection and canonical form / equivalence.
fn main {
  let standup = @moonbit-cron.parse("0 9 * * MON-FRI").unwrap()
  let daily = @moonbit-cron.parse("0 9 * * *").unwrap()
  let weekend = @moonbit-cron.parse("0 9 * * SAT,SUN").unwrap()
  let start : @moonbit-cron.DateTime = {
    year: 2026,
    month: 12,
    day: 24,
    hour: 12,
    minute: 0,
    second: 0,
  }
  println(
    "Standup collides with daily 09:00: " +
    standup.conflicts_with(daily, start, 7).to_string(),
  )
  println(
    "Standup collides with weekend 09:00: " +
    standup.conflicts_with(weekend, start, 30).to_string(),
  )
  match standup.first_conflict(daily, start, 7) {
    Some(hit) => println("First collision: " + hit.to_string())
    None => println("No collision")
  }
  println("Canonical: " + standup.to_expression())
  println(
    "Equivalent to 0 9 * * 1-5: " +
    standup
    .is_equivalent(@moonbit-cron.parse("0 9 * * 1-5").unwrap())
    .to_string(),
  )
}
