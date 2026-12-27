///|
/// A named time zone with daylight-saving rules.
///
/// Supported rules: fixed offset, US rules (DST from the second
/// Sunday of March to the first Sunday of November), EU rules
/// (last Sunday of March to last Sunday of October, switching at
/// 01:00 UTC) and southern-hemisphere rules as used by
/// Australia/Sydney (first Sunday of October to first Sunday of
/// April). This covers the common cases without a full tz database;
/// historical rule changes before 2007 (US) / 1996 (EU) are not
/// modelled.
#derive(Debug)
pub(all) struct Zone {
  name : String
  std_offset : Int32
  dst_offset : Int32
  // 0 = fixed, 1 = US, 2 = EU, 3 = southern (Sydney)
  rule : Int32
}

///|
/// A fixed-offset zone, e.g. `fixed_zone("UTC+08:00", 480)`.
pub fn fixed_zone(name : String, offset_minutes : Int32) -> Zone {
  { name, std_offset: offset_minutes, dst_offset: offset_minutes, rule: 0, }
}

///|
/// Look up a built-in zone by IANA-style name. Returns `None` for
/// unknown names; use `fixed_zone` for anything not listed.
pub fn zone(name : String) -> Zone? {
  match name {
    "UTC" | "Etc/UTC" => Some(fixed_zone("UTC", 0))
    "Asia/Shanghai" | "Asia/Chongqing" => Some(fixed_zone("Asia/Shanghai", 480))
    "Asia/Tokyo" => Some(fixed_zone("Asia/Tokyo", 540))
    "Asia/Kolkata" => Some(fixed_zone("Asia/Kolkata", 330))
    "America/New_York" =>
      Some({ name, std_offset: -300, dst_offset: -240, rule: 1, })
    "America/Chicago" =>
      Some({ name, std_offset: -360, dst_offset: -300, rule: 1, })
    "America/Denver" =>
      Some({ name, std_offset: -420, dst_offset: -360, rule: 1, })
    "America/Los_Angeles" =>
      Some({ name, std_offset: -480, dst_offset: -420, rule: 1, })
    "Europe/London" => Some({ name, std_offset: 0, dst_offset: 60, rule: 2, })
    "Europe/Berlin" | "Europe/Paris" =>
      Some({ name: "Europe/Berlin", std_offset: 60, dst_offset: 120, rule: 2, })
    "Australia/Sydney" =>
      Some({ name, std_offset: 600, dst_offset: 660, rule: 3, })
    _ => None
  }
}

///|
/// Day-of-month of the n-th `weekday` (0=Sunday) of a month.
fn nth_weekday_day(year : Int32, month : Int32, wd : Int32, n : Int32) -> Int32 {
  let first_wd = weekday(year, month, 1)
  let delta = (wd - first_wd + 7) % 7
  1 + delta + (n - 1) * 7
}

///|
/// Day-of-month of the last `weekday` (0=Sunday) of a month.
fn last_weekday_dom(year : Int32, month : Int32, wd : Int32) -> Int32 {
  let dim = days_in_month(year, month)
  let last_wd = weekday(year, month, dim)
  dim - (last_wd - wd + 7) % 7
}

///|
fn make_dt(year : Int32, month : Int32, day : Int32, hour : Int32) -> DateTime {
  { year, month, day, hour, minute: 0, second: 0, }
}

///|
/// (dst_start_utc, dst_end_utc) epoch seconds for the given year.
/// For southern rules the DST period wraps the year boundary, so
/// start > end within one calendar year.
fn Zone::dst_bounds(self : Zone, year : Int32) -> (Int64, Int64) {
  match self.rule {
    1 => {
      // Starts 02:00 local standard time, ends 02:00 local DST.
      let start_local = make_dt(year, 3, nth_weekday_day(year, 3, 0, 2), 2)
      let end_local = make_dt(year, 11, nth_weekday_day(year, 11, 0, 1), 2)
      (
        start_local.add_minutes(-self.std_offset).epoch_seconds(),
        end_local.add_minutes(-self.dst_offset).epoch_seconds(),
      )
    }
    2 => {
      let start_utc = make_dt(year, 3, last_weekday_dom(year, 3, 0), 1)
      let end_utc = make_dt(year, 10, last_weekday_dom(year, 10, 0), 1)
      (start_utc.epoch_seconds(), end_utc.epoch_seconds())
    }
    3 => {
      // Starts first Sunday of Oct 02:00 std, ends first Sunday of
      // Apr 03:00 DST.
      let start_local = make_dt(year, 10, nth_weekday_day(year, 10, 0, 1), 2)
      let end_local = make_dt(year, 4, nth_weekday_day(year, 4, 0, 1), 3)
      (
        start_local.add_minutes(-self.std_offset).epoch_seconds(),
        end_local.add_minutes(-self.dst_offset).epoch_seconds(),
      )
    }
    _ => (0L, 0L)
  }
}

///|
/// The UTC offset (minutes) in effect in this zone at `dt_utc`,
/// accounting for daylight saving.
pub fn Zone::offset_at_utc(self : Zone, dt_utc : DateTime) -> Int32 {
  if self.rule == 0 {
    return self.std_offset
  }
  let t = dt_utc.epoch_seconds()
  let (start, end) = self.dst_bounds(dt_utc.year)
  let in_dst = if self.rule == 3 {
    // DST wraps the year end: Oct..Dec and Jan..Apr.
    t >= start || t < end
  } else {
    t >= start && t < end
  }
  if in_dst {
    self.dst_offset
  } else {
    self.std_offset
  }
}

///|
/// Convert a UTC instant to wall-clock time in this zone.
pub fn Zone::to_local(self : Zone, dt_utc : DateTime) -> DateTime {
  dt_utc.add_minutes(self.offset_at_utc(dt_utc))
}

///|
/// Whether the schedule fires at `dt_utc` when read in this zone.
pub fn Cron::matches_in_zone(
  self : Cron,
  dt_utc : DateTime,
  zone : Zone,
) -> Bool {
  self.matches(zone.to_local(dt_utc))
}

///|
/// The first fire time strictly after `dt_utc`, returned in UTC,
/// for a schedule read as wall-clock time in `zone`.
///
/// Daylight-saving edges: a wall time inside the spring-forward gap
/// never fires that day (the schedule resumes the next matching
/// day); a wall time in the fall-back overlap fires at its first
/// (DST) occurrence.
pub fn Cron::next_after_in_zone(
  self : Cron,
  dt_utc : DateTime,
  zone : Zone,
) -> DateTime? {
  let mut cursor = dt_utc
  let mut attempts = 0
  // Each retry advances `cursor` strictly (past a DST gap candidate
  // or past a fall-back second occurrence), so this terminates; the
  // cap only guards pathological dense schedules in the overlap hour
  // (at most 3600 one-second skips).
  while attempts < 100000 {
    let mut best : DateTime? = None
    let mut earliest_rejected : DateTime? = None
    let mut any_candidate = false
    for offset in [zone.std_offset, zone.dst_offset] {
      match self.next_after(cursor.add_minutes(offset)) {
        Some(local_dt) => {
          any_candidate = true
          let candidate = local_dt.add_minutes(-offset)
          if candidate.epoch_seconds() > cursor.epoch_seconds() &&
            zone.offset_at_utc(candidate) == offset &&
            self.matches_in_zone(candidate, zone) {
            match best {
              None => best = Some(candidate)
              Some(b) =>
                if candidate.epoch_seconds() < b.epoch_seconds() {
                  best = Some(candidate)
                }
            }
          } else if candidate.epoch_seconds() > cursor.epoch_seconds() {
            // Wall time inside the spring-forward gap: remember it so
            // we can jump straight past it, however far ahead it is.
            match earliest_rejected {
              None => earliest_rejected = Some(candidate)
              Some(r) =>
                if candidate.epoch_seconds() < r.epoch_seconds() {
                  earliest_rejected = Some(candidate)
                }
            }
          }
        }
        None => ()
      }
    }
    match best {
      Some(v) => {
        // Fall-back overlap: if the same wall time already fired an
        // hour earlier, this is the second occurrence; skip it.
        let earlier = v.add_seconds(-3600)
        if self.matches_in_zone(earlier, zone) &&
          zone.to_local(earlier) == zone.to_local(v) {
          cursor = v
          attempts = attempts + 1
        } else {
          return Some(v)
        }
      }
      None => {
        if !any_candidate {
          return None
        }
        match earliest_rejected {
          Some(r) => {
            cursor = r
            attempts = attempts + 1
          }
          None => return None
        }
      }
    }
  }
  None
}

///|
/// The next `n` fire times strictly after `dt_utc`, returned in UTC,
/// for a schedule read in `zone`.
pub fn Cron::next_n_in_zone(
  self : Cron,
  dt_utc : DateTime,
  n : Int32,
  zone : Zone,
) -> Array[DateTime] {
  let out : Array[DateTime] = []
  let mut cur = dt_utc
  let mut i = 0
  while i < n {
    match self.next_after_in_zone(cur, zone) {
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
