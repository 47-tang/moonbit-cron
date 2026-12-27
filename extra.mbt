///|
/// A lazy iterator over a schedule's fire times. Unlike `next_n`,
/// it computes one fire time at a time and never materializes a
/// list, so it suits long-running schedulers and dense schedules.
pub struct CronIter {
  cron : Cron
  mut cur : DateTime
}

///|
/// Start iterating fire times strictly after `dt`.
pub fn Cron::iter_from(self : Cron, dt : DateTime) -> CronIter {
  { cron: self, cur: dt, }
}

///|
/// The next fire time, or `None` if the schedule never fires again
/// within the search horizon.
pub fn CronIter::next(self : CronIter) -> DateTime? {
  match self.cron.next_after(self.cur) {
    Some(next) => {
      self.cur = next
      Some(next)
    }
    None => None
  }
}

///|
/// Take up to `n` fire times from the iterator.
pub fn CronIter::take(self : CronIter, n : Int32) -> Array[DateTime] {
  let out : Array[DateTime] = []
  let mut i = 0
  while i < n {
    match self.next() {
      Some(v) => out.push(v)
      None => return out
    }
    i = i + 1
  }
  out
}

///|
/// Validate an expression without keeping the parsed schedule.
/// On failure the error names the offending field and its 1-based
/// position, e.g. `field 2 (hour): value out of range 0-23: 24`.
/// Returns the canonical expression on success, handy for
/// normalizing user input in one step.
pub fn validate(expr : String) -> Result[String, String] {
  match parse(expr) {
    Ok(cron) => Ok(cron.to_expression())
    Err(e) => {
      let names = [
        "second", "minute", "hour", "day-of-month", "month", "day-of-week",
      ]
      let fields = split_ws(join_strs(split_ws(expr), " "))
      if fields.length() != 5 && fields.length() != 6 {
        return Err(e)
      }
      let offset = if fields.length() == 6 { 0 } else { 1 }
      let mut i = 0
      while i < fields.length() {
        let name = names[i + offset]
        if starts_with(e, name + ":") {
          return Err(
            "field " +
            (i + 1).to_string() +
            " (" +
            name +
            "): " +
            strip_prefix(e, name.length() + 2),
          )
        }
        i = i + 1
      }
      Err(e)
    }
  }
}

///|
/// An interval schedule in the Go cron `@every` style: fire every
/// `interval_seconds`, anchored at a reference time. Unlike a cron
/// expression it is not aligned to wall-clock boundaries.
#derive(Debug, Eq)
pub(all) struct Every {
  interval_seconds : Int32
}

///|
/// Parse a duration such as `90s`, `15m`, `1h30m`, `2h45m10s` or
/// `1d`. Units: `s`, `m`, `h`, `d`. Returns total seconds.
pub fn parse_duration(text : String) -> Result[Int32, String] {
  let chars = text.to_array()
  if chars.length() == 0 {
    return Err("empty duration")
  }
  let mut total : Int64 = 0L
  let mut num = 0
  let mut have_num = false
  let mut seen_unit = false
  for c in chars {
    let n = c.to_int()
    if n >= 48 && n <= 57 {
      num = num * 10 + (n - 48)
      if num > 1000000 {
        return Err("duration too large: " + text)
      }
      have_num = true
    } else {
      if !have_num {
        return Err("invalid duration: " + text)
      }
      let mult = match c {
        's' => 1
        'm' => 60
        'h' => 3600
        'd' => 86400
        _ => return Err("unknown duration unit in: " + text)
      }
      total = total + num.to_int64() * mult.to_int64()
      if total > 2147483647L {
        return Err("duration too large: " + text)
      }
      num = 0
      have_num = false
      seen_unit = true
    }
  }
  if have_num || !seen_unit {
    return Err("duration needs a unit (s/m/h/d): " + text)
  }
  if total <= 0L {
    return Err("duration must be positive: " + text)
  }
  Ok(total.to_int())
}

///|
/// Parse `@every <duration>`, e.g. `@every 1h30m`.
pub fn parse_every(expr : String) -> Result[Every, String] {
  let parts = split_ws(expr)
  if parts.length() != 2 || upper(parts[0]) != "@EVERY" {
    return Err("expected '@every <duration>', got: " + expr)
  }
  match parse_duration(parts[1]) {
    Ok(secs) => Ok({ interval_seconds: secs, })
    Err(e) => Err(e)
  }
}

///|
/// The first fire time strictly after `dt` for an interval schedule
/// anchored at `anchor` (fires at anchor + k * interval).
pub fn Every::next_after(
  self : Every,
  anchor : DateTime,
  dt : DateTime,
) -> DateTime {
  if self.interval_seconds <= 0 {
    // Only reachable by constructing Every directly with a
    // non-positive interval (parse_every rejects those); never
    // divide by zero.
    return dt.add_seconds(1)
  }
  let elapsed = dt.epoch_seconds() - anchor.epoch_seconds()
  let interval = self.interval_seconds.to_int64()
  // floor(elapsed / interval) + 1, also for negative elapsed, so the
  // result is always strictly after `dt`.
  let k = if elapsed < 0L {
    -((-elapsed - 1L) / interval)
  } else {
    elapsed / interval + 1L
  }
  anchor.add_seconds64(k * interval)
}
