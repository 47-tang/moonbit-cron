///|
/// A second-resolution date/time. `month` is 1-12, `day` is 1-31,
/// `hour` is 0-23, `minute` and `second` are 0-59.
#derive(Eq, Debug)
pub(all) struct DateTime {
  year : Int32
  month : Int32
  day : Int32
  hour : Int32
  minute : Int32
  second : Int32
}

///|
/// A parsed cron expression. The classic 5-field form is
/// `minute hour day-of-month month day-of-week`; the extended 6-field
/// form prepends a seconds field:
/// `second minute hour day-of-month month day-of-week`.
/// A 5-field schedule fires at second 0 of each matching minute.
#derive(Debug)
pub(all) struct Cron {
  seconds : Array[Int32]
  has_seconds : Bool
  minutes : Array[Int32]
  hours : Array[Int32]
  days_of_month : Array[Int32]
  months : Array[Int32]
  days_of_week : Array[Int32]
  dom_restricted : Bool
  dow_restricted : Bool
  source : String
}

///|
pub fn is_leap_year(year : Int32) -> Bool {
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

///|
pub fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// Day of week for a Gregorian date: 0 = Sunday .. 6 = Saturday.
/// Sakamoto's algorithm.
pub fn weekday(year : Int32, month : Int32, day : Int32) -> Int32 {
  let offsets = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
  let mut y = year
  if month < 3 {
    y = y - 1
  }
  (y + y / 4 - y / 100 + y / 400 + offsets[month - 1] + day) % 7
}

///|
fn contains(xs : Array[Int32], v : Int32) -> Bool {
  for x in xs {
    if x == v {
      return true
    }
  }
  false
}

///|
fn upper(s : String) -> String {
  let chars = s.to_array()
  let out : Array[Char] = []
  for c in chars {
    let n = c.to_int()
    if n >= 97 && n <= 122 {
      out.push((n - 32).unsafe_to_char())
    } else {
      out.push(c)
    }
  }
  String::from_array(out)
}

///|
fn split_ws(s : String) -> Array[String] {
  let chars = s.to_array()
  let words : Array[String] = []
  let mut current : Array[Char] = []
  for c in chars {
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      if current.length() > 0 {
        words.push(String::from_array(current))
        current = []
      }
    } else {
      current.push(c)
    }
  }
  if current.length() > 0 {
    words.push(String::from_array(current))
  }
  words
}

///|
fn split_char(s : String, sep : Char) -> Array[String] {
  let chars = s.to_array()
  let parts : Array[String] = []
  let mut current : Array[Char] = []
  for c in chars {
    if c == sep {
      parts.push(String::from_array(current))
      current = []
    } else {
      current.push(c)
    }
  }
  parts.push(String::from_array(current))
  parts
}

///|
fn name_value(token : String, kind : Int32) -> Int32? {
  // kind 0 = month names, kind 1 = weekday names
  let t = upper(token)
  if kind == 0 {
    match t {
      "JAN" => Some(1)
      "FEB" => Some(2)
      "MAR" => Some(3)
      "APR" => Some(4)
      "MAY" => Some(5)
      "JUN" => Some(6)
      "JUL" => Some(7)
      "AUG" => Some(8)
      "SEP" => Some(9)
      "OCT" => Some(10)
      "NOV" => Some(11)
      "DEC" => Some(12)
      _ => None
    }
  } else if kind == 1 {
    match t {
      "SUN" => Some(0)
      "MON" => Some(1)
      "TUE" => Some(2)
      "WED" => Some(3)
      "THU" => Some(4)
      "FRI" => Some(5)
      "SAT" => Some(6)
      _ => None
    }
  } else {
    None
  }
}

///|
fn parse_number(token : String, kind : Int32) -> Result[Int32, String] {
  match name_value(token, kind) {
    Some(v) => Ok(v)
    None => {
      let chars = token.to_array()
      if chars.length() == 0 {
        return Err("empty value")
      }
      let mut value = 0
      for c in chars {
        let n = c.to_int()
        if n < 48 || n > 57 {
          return Err("invalid value: " + token)
        }
        value = value * 10 + (n - 48)
      }
      Ok(value)
    }
  }
}

///|
/// Parse one cron field into a sorted, de-duplicated list of values.
/// Supports `*`, `?`, lists (`1,15`), ranges (`1-5`), steps (`*/10`,
/// `1-30/2`, `2/5`) and month/weekday names where applicable.
fn parse_field(
  field : String,
  min_v : Int32,
  max_v : Int32,
  kind : Int32,
) -> Result[Array[Int32], String] {
  let values : Array[Int32] = []
  let items = split_char(field, ',')
  for item in items {
    if item.length() == 0 {
      return Err("empty list item in field: " + field)
    }
    let step_parts = split_char(item, '/')
    if step_parts.length() > 2 {
      return Err("invalid step in: " + item)
    }
    let mut step = 1
    if step_parts.length() == 2 {
      match parse_number(step_parts[1], -1) {
        Ok(v) => step = v
        Err(e) => return Err(e)
      }
      if step <= 0 {
        return Err("step must be positive: " + item)
      }
    }
    let base = step_parts[0]
    let mut lo = min_v
    let mut hi = max_v
    if base == "*" || base == "?" {
      lo = min_v
      hi = max_v
    } else {
      let range_parts = split_char(base, '-')
      if range_parts.length() == 1 {
        match parse_number(range_parts[0], kind) {
          Ok(v) => {
            lo = v
            hi = if step_parts.length() == 2 { max_v } else { v }
          }
          Err(e) => return Err(e)
        }
      } else if range_parts.length() == 2 {
        match parse_number(range_parts[0], kind) {
          Ok(v) => lo = v
          Err(e) => return Err(e)
        }
        match parse_number(range_parts[1], kind) {
          Ok(v) => hi = v
          Err(e) => return Err(e)
        }
      } else {
        return Err("invalid range: " + base)
      }
    }
    if lo < min_v || hi > max_v || lo > hi {
      return Err(
        "value out of range " +
        min_v.to_string() +
        "-" +
        max_v.to_string() +
        ": " +
        item,
      )
    }
    let mut v = lo
    while v <= hi {
      if !contains(values, v) {
        values.push(v)
      }
      v = v + step
    }
  }
  values.sort()
  Ok(values)
}

///|
fn expand_alias(expr : String) -> String {
  match upper(expr) {
    "@YEARLY" | "@ANNUALLY" => "0 0 1 1 *"
    "@MONTHLY" => "0 0 1 * *"
    "@WEEKLY" => "0 0 * * 0"
    "@DAILY" | "@MIDNIGHT" => "0 0 * * *"
    "@HOURLY" => "0 * * * *"
    _ => expr
  }
}

///|
/// Parse a 5-field or 6-field (with seconds) cron expression, or an
/// alias such as `@daily`.
///
/// # Example
/// ```mbt check
/// test {
///   let cron = @moonbit-cron.parse("0 9 * * MON-FRI").unwrap()
///   assert_eq(cron.hours, [9])
///   let with_seconds = @moonbit-cron.parse("30 0 9 * * MON-FRI").unwrap()
///   assert_eq(with_seconds.seconds, [30])
/// }
/// ```
pub fn parse(expr : String) -> Result[Cron, String] {
  let expanded = expand_alias(expr)
  let fields = split_ws(expanded)
  if fields.length() != 5 && fields.length() != 6 {
    return Err(
      "expected 5 fields (minute hour day-of-month month day-of-week) or " +
      "6 fields (second minute hour day-of-month month day-of-week), got " +
      fields.length().to_string(),
    )
  }
  let has_seconds = fields.length() == 6
  let base = if has_seconds { 1 } else { 0 }
  let seconds = if has_seconds {
    match parse_field(fields[0], 0, 59, -1) {
      Ok(v) => v
      Err(e) => return Err("second: " + e)
    }
  } else {
    [0]
  }
  let minutes = match parse_field(fields[base], 0, 59, -1) {
    Ok(v) => v
    Err(e) => return Err("minute: " + e)
  }
  let hours = match parse_field(fields[base + 1], 0, 23, -1) {
    Ok(v) => v
    Err(e) => return Err("hour: " + e)
  }
  let dom = match parse_field(fields[base + 2], 1, 31, -1) {
    Ok(v) => v
    Err(e) => return Err("day-of-month: " + e)
  }
  let months = match parse_field(fields[base + 3], 1, 12, 0) {
    Ok(v) => v
    Err(e) => return Err("month: " + e)
  }
  // Day-of-week accepts 0-7, where both 0 and 7 mean Sunday.
  let dow_raw = match parse_field(fields[base + 4], 0, 7, 1) {
    Ok(v) => v
    Err(e) => return Err("day-of-week: " + e)
  }
  let dow : Array[Int32] = []
  for d in dow_raw {
    let normalized = if d == 7 { 0 } else { d }
    if !contains(dow, normalized) {
      dow.push(normalized)
    }
  }
  dow.sort()
  Ok({
    seconds,
    has_seconds,
    minutes,
    hours,
    days_of_month: dom,
    months,
    days_of_week: dow,
    dom_restricted: fields[base + 2] != "*" && fields[base + 2] != "?",
    dow_restricted: fields[base + 4] != "*" && fields[base + 4] != "?",
    source: expr,
  })
}

///|
/// Whether the schedule fires at `dt` (second resolution).
/// When both day-of-month and day-of-week are restricted, standard cron
/// semantics apply: a day matches if either field matches.
pub fn Cron::matches(self : Cron, dt : DateTime) -> Bool {
  if !contains(self.seconds, dt.second) {
    return false
  }
  if !contains(self.minutes, dt.minute) {
    return false
  }
  if !contains(self.hours, dt.hour) {
    return false
  }
  if !contains(self.months, dt.month) {
    return false
  }
  let dom_ok = contains(self.days_of_month, dt.day)
  let dow_ok = contains(self.days_of_week, weekday(dt.year, dt.month, dt.day))
  if self.dom_restricted && self.dow_restricted {
    dom_ok || dow_ok
  } else if self.dom_restricted {
    dom_ok
  } else if self.dow_restricted {
    dow_ok
  } else {
    true
  }
}

///|
fn next_day(dt : DateTime) -> DateTime {
  if dt.day < days_in_month(dt.year, dt.month) {
    { ..dt, day: dt.day + 1, hour: 0, minute: 0, second: 0, }
  } else if dt.month < 12 {
    {
      year: dt.year,
      month: dt.month + 1,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    }
  } else {
    { year: dt.year + 1, month: 1, day: 1, hour: 0, minute: 0, second: 0, }
  }
}

///|
/// The first fire time strictly after `dt`, searching up to ~5 years.
/// Returns `None` for impossible schedules such as `0 0 30 2 *`.
pub fn Cron::next_after(self : Cron, dt : DateTime) -> DateTime? {
  // Start at the next second.
  let mut cur : DateTime = if dt.second < 59 {
    { ..dt, second: dt.second + 1, }
  } else if dt.minute < 59 {
    { ..dt, minute: dt.minute + 1, second: 0, }
  } else if dt.hour < 23 {
    { ..dt, hour: dt.hour + 1, minute: 0, second: 0, }
  } else {
    next_day(dt)
  }
  let mut days_left = 366 * 5
  while days_left >= 0 {
    if contains(self.months, cur.month) {
      let dom_ok = contains(self.days_of_month, cur.day)
      let dow_ok = contains(
        self.days_of_week,
        weekday(cur.year, cur.month, cur.day),
      )
      let day_ok = if self.dom_restricted && self.dow_restricted {
        dom_ok || dow_ok
      } else if self.dom_restricted {
        dom_ok
      } else if self.dow_restricted {
        dow_ok
      } else {
        true
      }
      if day_ok {
        for h in self.hours {
          if h >= cur.hour {
            for m in self.minutes {
              if h > cur.hour || m >= cur.minute {
                for sec in self.seconds {
                  if h > cur.hour || m > cur.minute || sec >= cur.second {
                    return Some({ ..cur, hour: h, minute: m, second: sec, })
                  }
                }
              }
            }
          }
        }
      }
    }
    cur = next_day(cur)
    days_left = days_left - 1
  }
  None
}

///|
/// The next `n` fire times strictly after `dt`.
pub fn Cron::next_n(self : Cron, dt : DateTime, n : Int32) -> Array[DateTime] {
  let out : Array[DateTime] = []
  let mut cur = dt
  let mut i = 0
  while i < n {
    match self.next_after(cur) {
      Some(next) => {
        out.push(next)
        cur = next
      }
      None => return out
    }
    i = i + 1
  }
  out
}

///|
fn pad2(v : Int32) -> String {
  if v < 10 {
    "0" + v.to_string()
  } else {
    v.to_string()
  }
}

///|
/// Format as `YYYY-MM-DD HH:MM`, with `:SS` appended when the second
/// is non-zero.
pub fn DateTime::to_string(self : DateTime) -> String {
  let base = self.year.to_string() +
    "-" +
    pad2(self.month) +
    "-" +
    pad2(self.day) +
    " " +
    pad2(self.hour) +
    ":" +
    pad2(self.minute)
  if self.second == 0 {
    base
  } else {
    base + ":" + pad2(self.second)
  }
}

///|
/// Format as `YYYY-MM-DD HH:MM:SS` (always including seconds).
pub fn DateTime::to_string_seconds(self : DateTime) -> String {
  self.year.to_string() +
  "-" +
  pad2(self.month) +
  "-" +
  pad2(self.day) +
  " " +
  pad2(self.hour) +
  ":" +
  pad2(self.minute) +
  ":" +
  pad2(self.second)
}

///|
/// Days since 1970-01-01 for a Gregorian date
/// (Howard Hinnant's days-from-civil algorithm).
fn days_from_civil(year : Int32, month : Int32, day : Int32) -> Int32 {
  let y = if month <= 2 { year - 1 } else { year }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = (month + 9) % 12
  let doy = (153 * mp + 2) / 5 + day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// Inverse of `days_from_civil`: returns (year, month, day).
fn civil_from_days(z : Int32) -> (Int32, Int32, Int32) {
  let zz = z + 719468
  let era = (if zz >= 0 { zz } else { zz - 146096 }) / 146097
  let doe = zz - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let day = doy - (153 * mp + 2) / 5 + 1
  let month = if mp < 10 { mp + 3 } else { mp - 9 }
  (if month <= 2 { y + 1 } else { y }, month, day)
}

///|
/// Seconds since 1970-01-01 00:00:00 for ordering/comparison.
pub fn DateTime::epoch_seconds(self : DateTime) -> Int64 {
  days_from_civil(self.year, self.month, self.day).to_int64() * 86400L +
  self.hour.to_int64() * 3600L +
  self.minute.to_int64() * 60L +
  self.second.to_int64()
}

///|
/// Shift a date/time by `delta` seconds (may be negative), rolling
/// over day, month and year boundaries correctly.
pub fn DateTime::add_seconds(self : DateTime, delta : Int32) -> DateTime {
  let total = self.hour * 3600 + self.minute * 60 + self.second + delta
  let mut day_delta = total / 86400
  let mut secs = total % 86400
  if secs < 0 {
    secs = secs + 86400
    day_delta = day_delta - 1
  }
  let (year, month, day) = civil_from_days(
    days_from_civil(self.year, self.month, self.day) + day_delta,
  )
  {
    year,
    month,
    day,
    hour: secs / 3600,
    minute: secs % 3600 / 60,
    second: secs % 60,
  }
}

///|
/// Shift a date/time by `delta` minutes (may be negative).
pub fn DateTime::add_minutes(self : DateTime, delta : Int32) -> DateTime {
  self.add_seconds(delta * 60)
}

///|
/// Whether the schedule fires at `dt_utc` when the schedule itself is
/// expressed in a fixed UTC offset (for example `480` for UTC+08:00,
/// China Standard Time; `-300` for UTC-05:00).
///
/// Only fixed offsets are supported: there is no daylight-saving or
/// named-timezone database. Callers in DST regions should pass the
/// offset in effect for the date in question.
pub fn Cron::matches_in_offset(
  self : Cron,
  dt_utc : DateTime,
  offset_minutes : Int32,
) -> Bool {
  self.matches(dt_utc.add_minutes(offset_minutes))
}

///|
/// The first fire time strictly after `dt_utc`, returned in UTC, for a
/// schedule expressed in a fixed UTC offset (see `matches_in_offset`).
/// For example a `0 9 * * MON-FRI` schedule at offset `480` fires at
/// 01:00 UTC on weekdays.
pub fn Cron::next_after_in_offset(
  self : Cron,
  dt_utc : DateTime,
  offset_minutes : Int32,
) -> DateTime? {
  match self.next_after(dt_utc.add_minutes(offset_minutes)) {
    Some(local_dt) => Some(local_dt.add_minutes(-offset_minutes))
    None => None
  }
}

///|
/// The next `n` fire times strictly after `dt_utc`, returned in UTC,
/// for a schedule expressed in a fixed UTC offset.
pub fn Cron::next_n_in_offset(
  self : Cron,
  dt_utc : DateTime,
  n : Int32,
  offset_minutes : Int32,
) -> Array[DateTime] {
  let out : Array[DateTime] = []
  let mut cur = dt_utc
  let mut i = 0
  while i < n {
    match self.next_after_in_offset(cur, offset_minutes) {
      Some(next) => {
        out.push(next)
        cur = next
      }
      None => return out
    }
    i = i + 1
  }
  out
}

///|
fn is_full(xs : Array[Int32], min_v : Int32, max_v : Int32) -> Bool {
  xs.length() == max_v - min_v + 1
}

///|
/// If `xs` is an even step starting at `min_v` (e.g. `[0, 15, 30, 45]`
/// in 0-59), return the step; otherwise `None`.
fn step_of(xs : Array[Int32], min_v : Int32, max_v : Int32) -> Int32? {
  if xs.length() < 2 || xs[0] != min_v {
    return None
  }
  let step = xs[1] - xs[0]
  if step <= 0 {
    return None
  }
  let mut expected = min_v
  for x in xs {
    if x != expected {
      return None
    }
    expected = expected + step
  }
  if expected - step + step <= max_v && expected <= max_v {
    // The step does not cover the whole range evenly from the top,
    // e.g. [0, 20] in 0-59 would also fire at 40.
    return None
  }
  Some(step)
}

///|
fn join_strs(parts : Array[String], sep : String) -> String {
  let mut out = ""
  let mut first = true
  for part in parts {
    if first {
      out = part
      first = false
    } else {
      out = out + sep + part
    }
  }
  out
}

///|
fn join_and(parts : Array[String]) -> String {
  if parts.length() == 0 {
    ""
  } else if parts.length() == 1 {
    parts[0]
  } else if parts.length() == 2 {
    parts[0] + " and " + parts[1]
  } else {
    let head : Array[String] = []
    let mut i = 0
    while i < parts.length() - 1 {
      head.push(parts[i])
      i = i + 1
    }
    join_strs(head, ", ") + ", and " + parts[parts.length() - 1]
  }
}

///|
fn weekday_name(d : Int32) -> String {
  match d {
    0 => "Sunday"
    1 => "Monday"
    2 => "Tuesday"
    3 => "Wednesday"
    4 => "Thursday"
    5 => "Friday"
    6 => "Saturday"
    _ => d.to_string()
  }
}

///|
fn month_name(m : Int32) -> String {
  match m {
    1 => "January"
    2 => "February"
    3 => "March"
    4 => "April"
    5 => "May"
    6 => "June"
    7 => "July"
    8 => "August"
    9 => "September"
    10 => "October"
    11 => "November"
    12 => "December"
    _ => m.to_string()
  }
}

///|
fn same_values(xs : Array[Int32], ys : Array[Int32]) -> Bool {
  if xs.length() != ys.length() {
    return false
  }
  let mut i = 0
  while i < xs.length() {
    if xs[i] != ys[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
fn Cron::time_of_day(self : Cron) -> String {
  let base = pad2(self.hours[0]) + ":" + pad2(self.minutes[0])
  if self.has_seconds {
    base + ":" + pad2(self.seconds[0])
  } else {
    base
  }
}

///|
fn Cron::day_unrestricted(self : Cron) -> Bool {
  !self.dom_restricted && !self.dow_restricted
}

///|
/// A human-readable English description of the schedule, for example
/// `"Every weekday at 09:00"` for `0 9 * * MON-FRI` and
/// `"Every 15 minutes"` for `*/15 * * * *`.
pub fn Cron::describe(self : Cron) -> String {
  let months_full = is_full(self.months, 1, 12)
  // Frequent schedules get a short form.
  if self.day_unrestricted() && months_full {
    if self.has_seconds &&
      is_full(self.minutes, 0, 59) &&
      is_full(self.hours, 0, 23) {
      if is_full(self.seconds, 0, 59) {
        return "Every second"
      }
      match step_of(self.seconds, 0, 59) {
        Some(step) => return "Every " + step.to_string() + " seconds"
        None => ()
      }
      if self.seconds.length() == 1 {
        return "At second " + self.seconds[0].to_string() + " of every minute"
      }
    }
    if self.seconds.length() == 1 &&
      self.seconds[0] == 0 &&
      is_full(self.hours, 0, 23) {
      if is_full(self.minutes, 0, 59) {
        return "Every minute"
      }
      match step_of(self.minutes, 0, 59) {
        Some(step) => return "Every " + step.to_string() + " minutes"
        None => ()
      }
    }
    if self.minutes.length() == 1 &&
      is_full(self.hours, 0, 23) &&
      self.seconds.length() == 1 &&
      self.seconds[0] == 0 {
      if self.minutes[0] == 0 {
        return "Every hour"
      }
      return "Every hour at minute " + self.minutes[0].to_string()
    }
  }
  // Single time of day: "<day phrase> at HH:MM[:SS]".
  if self.hours.length() == 1 &&
    self.minutes.length() == 1 &&
    self.seconds.length() == 1 {
    let at = " at " + self.time_of_day()
    if self.dom_restricted &&
      self.days_of_month.length() == 1 &&
      !self.dow_restricted &&
      self.months.length() == 1 {
      return "On " +
        month_name(self.months[0]) +
        " " +
        self.days_of_month[0].to_string() +
        at
    }
    let mut phrase = ""
    if self.day_unrestricted() {
      phrase = "Every day"
    } else if self.dow_restricted && !self.dom_restricted {
      if same_values(self.days_of_week, [1, 2, 3, 4, 5]) {
        phrase = "Every weekday"
      } else if same_values(self.days_of_week, [0, 6]) {
        phrase = "Every weekend day"
      } else {
        let names : Array[String] = []
        for d in self.days_of_week {
          names.push(weekday_name(d))
        }
        phrase = "Every " + join_and(names)
      }
    } else if self.dom_restricted && !self.dow_restricted {
      let days : Array[String] = []
      for d in self.days_of_month {
        days.push(d.to_string())
      }
      phrase = "On day " + join_and(days) + " of the month"
    } else {
      // Both restricted: standard cron OR semantics.
      let days : Array[String] = []
      for d in self.days_of_month {
        days.push(d.to_string())
      }
      let names : Array[String] = []
      for d in self.days_of_week {
        names.push(weekday_name(d) + "s")
      }
      phrase = "On day " +
        join_and(days) +
        " of the month and on " +
        join_and(names) +
        " (either condition)"
    }
    let mut out = phrase + at
    if !months_full {
      let names : Array[String] = []
      for m in self.months {
        names.push(month_name(m))
      }
      out = out + " in " + join_and(names)
    }
    return out
  }
  // General fallback: enumerate the time fields.
  let minute_parts : Array[String] = []
  for m in self.minutes {
    minute_parts.push(m.to_string())
  }
  let hour_parts : Array[String] = []
  for h in self.hours {
    hour_parts.push(h.to_string())
  }
  let mut out = "At minute " +
    join_and(minute_parts) +
    " past hour " +
    join_and(hour_parts)
  if self.has_seconds {
    let second_parts : Array[String] = []
    for s in self.seconds {
      second_parts.push(s.to_string())
    }
    out = out + ", at second " + join_and(second_parts)
  }
  if self.dow_restricted && !self.dom_restricted {
    if same_values(self.days_of_week, [1, 2, 3, 4, 5]) {
      out = out + " on weekdays"
    } else {
      let names : Array[String] = []
      for d in self.days_of_week {
        names.push(weekday_name(d) + "s")
      }
      out = out + " on " + join_and(names)
    }
  } else if self.dom_restricted {
    let days : Array[String] = []
    for d in self.days_of_month {
      days.push(d.to_string())
    }
    out = out + " on day " + join_and(days) + " of the month"
  }
  if !months_full {
    let names : Array[String] = []
    for m in self.months {
      names.push(month_name(m))
    }
    out = out + " in " + join_and(names)
  }
  out
}

///|
fn weekday_name_zh(d : Int32) -> String {
  match d {
    0 => "周日"
    1 => "周一"
    2 => "周二"
    3 => "周三"
    4 => "周四"
    5 => "周五"
    6 => "周六"
    _ => d.to_string()
  }
}

///|
/// A human-readable Chinese description of the schedule, for example
/// `"工作日 09:00"` for `0 9 * * MON-FRI` and `"每15分钟"` for
/// `*/15 * * * *`. Uncommon shapes fall back to the English
/// description.
pub fn Cron::describe_zh(self : Cron) -> String {
  let months_full = is_full(self.months, 1, 12)
  if self.day_unrestricted() && months_full {
    if self.has_seconds &&
      is_full(self.minutes, 0, 59) &&
      is_full(self.hours, 0, 23) {
      if is_full(self.seconds, 0, 59) {
        return "每秒"
      }
      match step_of(self.seconds, 0, 59) {
        Some(step) => return "每" + step.to_string() + "秒"
        None => ()
      }
    }
    if self.seconds.length() == 1 &&
      self.seconds[0] == 0 &&
      is_full(self.hours, 0, 23) {
      if is_full(self.minutes, 0, 59) {
        return "每分钟"
      }
      match step_of(self.minutes, 0, 59) {
        Some(step) => return "每" + step.to_string() + "分钟"
        None => ()
      }
    }
    if self.minutes.length() == 1 &&
      self.minutes[0] == 0 &&
      is_full(self.hours, 0, 23) &&
      self.seconds.length() == 1 &&
      self.seconds[0] == 0 {
      return "每小时"
    }
  }
  if self.hours.length() == 1 &&
    self.minutes.length() == 1 &&
    self.seconds.length() == 1 {
    let at = " " + self.time_of_day()
    if self.dom_restricted &&
      self.days_of_month.length() == 1 &&
      !self.dow_restricted &&
      self.months.length() == 1 {
      return "每年" +
        self.months[0].to_string() +
        "月" +
        self.days_of_month[0].to_string() +
        "日" +
        at
    }
    let mut phrase = ""
    if self.day_unrestricted() {
      phrase = "每天"
    } else if self.dow_restricted && !self.dom_restricted {
      if same_values(self.days_of_week, [1, 2, 3, 4, 5]) {
        phrase = "工作日"
      } else if same_values(self.days_of_week, [0, 6]) {
        phrase = "周末"
      } else {
        let names : Array[String] = []
        for d in self.days_of_week {
          names.push(weekday_name_zh(d))
        }
        phrase = "每" + join_strs(names, "、")
      }
    } else if self.dom_restricted && !self.dow_restricted {
      let days : Array[String] = []
      for d in self.days_of_month {
        days.push(d.to_string() + "日")
      }
      phrase = "每月" + join_strs(days, "、")
    } else {
      return self.describe()
    }
    let mut out = phrase + at
    if !months_full {
      let names : Array[String] = []
      for m in self.months {
        names.push(m.to_string() + "月")
      }
      out = out + "（" + join_strs(names, "、") + "）"
    }
    return out
  }
  self.describe()
}

///|
/// All fire times in the half-open interval `(start, end]`, in order.
/// At most `limit` times are returned, so dense schedules (for example
/// every second over a long window) cannot run away.
pub fn Cron::between(
  self : Cron,
  start : DateTime,
  end : DateTime,
  limit : Int32,
) -> Array[DateTime] {
  let out : Array[DateTime] = []
  let mut cur = start
  while out.length() < limit {
    match self.next_after(cur) {
      Some(next) => {
        if next.epoch_seconds() > end.epoch_seconds() {
          return out
        }
        out.push(next)
        cur = next
      }
      None => return out
    }
  }
  out
}

///|
/// The first time strictly after `start` at which both schedules fire
/// together, searching up to `max_days` ahead. Returns `None` when the
/// schedules never collide in that window (for example a weekday
/// schedule and a weekend schedule).
pub fn Cron::first_conflict(
  self : Cron,
  other : Cron,
  start : DateTime,
  max_days : Int32,
) -> DateTime? {
  let deadline = start.add_seconds(max_days * 86400).epoch_seconds()
  let mut a = match self.next_after(start) {
    Some(v) => v
    None => return None
  }
  let mut b = match other.next_after(start) {
    Some(v) => v
    None => return None
  }
  let mut steps = 0
  while steps < 100000 {
    let ea = a.epoch_seconds()
    let eb = b.epoch_seconds()
    if ea > deadline || eb > deadline {
      return None
    }
    if ea == eb {
      return Some(a)
    }
    if ea < eb {
      // Advance `a` to just before `b`, then take its next fire time.
      match self.next_after(b.add_seconds(-1)) {
        Some(v) => a = v
        None => return None
      }
    } else {
      match other.next_after(a.add_seconds(-1)) {
        Some(v) => b = v
        None => return None
      }
    }
    steps = steps + 1
  }
  None
}

///|
/// Whether the two schedules ever fire at the same time within
/// `max_days` after `start`.
pub fn Cron::conflicts_with(
  self : Cron,
  other : Cron,
  start : DateTime,
  max_days : Int32,
) -> Bool {
  self.first_conflict(other, start, max_days) is Some(_)
}

///|
/// All times in `(start, end]` at which both schedules fire together,
/// at most `limit` of them.
pub fn Cron::conflicts_between(
  self : Cron,
  other : Cron,
  start : DateTime,
  end : DateTime,
  limit : Int32,
) -> Array[DateTime] {
  let out : Array[DateTime] = []
  let mut cur = start
  while out.length() < limit {
    let remaining_days = ((end.epoch_seconds() - cur.epoch_seconds()) / 86400L).to_int() +
      1
    match self.first_conflict(other, cur, remaining_days) {
      Some(hit) => {
        if hit.epoch_seconds() > end.epoch_seconds() {
          return out
        }
        out.push(hit)
        cur = hit
      }
      None => return out
    }
  }
  out
}
