///|
/// Exhaustive audit tests (2026-12-27): every public feature across
/// normal paths, boundaries, invalid input and consistency
/// properties. Regression tests for bugs found by this audit are
/// marked as such.
fn dt(
  year : Int32,
  month : Int32,
  day : Int32,
  hour : Int32,
  minute : Int32,
) -> DateTime {
  { year, month, day, hour, minute, second: 0, }
}

///|
test "audit: parse whitespace, case, leading zeros" {
  let cron = parse("  09\t09  *  *  mon-fri ").unwrap()
  assert_eq(cron.minutes, [9])
  assert_eq(cron.hours, [9])
  assert_eq(cron.days_of_week, [1, 2, 3, 4, 5])
  assert_true(parse("0 9 * * Mon") is Ok(_))
  assert_true(parse("@Daily") is Ok(_))
  assert_true(parse("0 9 ? * ?") is Ok(_))
}

///|
test "audit: parse invalid matrix" {
  let invalid = [
    "", "   ", "* * * *", "* * * * * * *", "60 * * * *", "* 24 * * *", "*/0 * * * *",
    "5-1 * * * *", "1,,2 * * * *", "1- * * * *", "-5 * * * *", "+5 * * * *", "JAN * * * *",
    "* * * JANUARY *", "* * * * FUNDAY", "0 9 L/2 * *", "0 9 W * *", "0 9 * * MON#",
    "0 9 * * #1", "0 9 * * LMON", "@reboot", "@daily extra", "0 9 0 * *", "0 9 * 0 *",
    "0 9 * * 8", "999999999 * * * *", "*/999999999 * * * *", "5/0 * * * *", "1-5/0 * * * *",
    "0 9 * DEC-JAN *", "0 9 * * FRI-MON", "0 9 15W/2 * *", "0 9 * * MON#1L", "1.5 * * * *",
    "0 9 * * MON-FUNDAY",
  ]
  for expr in invalid {
    assert_true(parse(expr) is Err(_))
  }
}

///|
test "audit: all aliases" {
  assert_eq(parse("@yearly").unwrap().to_expression(), "0 0 1 1 *")
  assert_eq(parse("@annually").unwrap().to_expression(), "0 0 1 1 *")
  assert_eq(parse("@monthly").unwrap().to_expression(), "0 0 1 * *")
  assert_eq(parse("@weekly").unwrap().to_expression(), "0 0 * * 0")
  assert_eq(parse("@midnight").unwrap().to_expression(), "0 0 * * *")
  assert_eq(parse("@hourly").unwrap().to_expression(), "0 * * * *")
}

///|
test "audit: steps and ranges matrix" {
  assert_eq(parse("0 9-17/2 * * *").unwrap().hours, [9, 11, 13, 15, 17])
  assert_eq(parse("*/7 * * * *").unwrap().minutes, [
    0, 7, 14, 21, 28, 35, 42, 49, 56,
  ])
  assert_eq(parse("0 0 * JAN-JUN/2 *").unwrap().months, [1, 3, 5])
  assert_eq(parse("0 0 * * MON-FRI/2").unwrap().days_of_week, [1, 3, 5])
  assert_eq(parse("5-5 * * * *").unwrap().minutes, [5])
  assert_eq(parse("0,0,30,30 * * * *").unwrap().minutes, [0, 30])
}

///|
test "audit: weekday known dates and century years" {
  assert_eq(weekday(1970, 1, 1), 4) // Thursday
  assert_eq(weekday(1900, 1, 1), 1) // Monday
  assert_eq(weekday(2000, 1, 1), 6) // Saturday
  assert_eq(weekday(2024, 2, 29), 4) // Thursday
  assert_eq(weekday(2100, 1, 1), 5) // Friday (2100 not a leap year)
  assert_eq(days_in_month(2100, 2), 28)
  assert_eq(days_in_month(2000, 2), 29)
  assert_eq(days_in_month(2026, 13), 0)
  assert_eq(weekday(2026, 0, 1), -1)
}

///|
test "audit: DateTime validity matrix" {
  assert_true(dt(2028, 2, 29, 23, 59).is_valid())
  assert_false(dt(2026, 2, 29, 0, 0).is_valid())
  assert_false(dt(2026, 4, 31, 0, 0).is_valid())
  assert_false(dt(2026, 1, 0, 0, 0).is_valid())
  assert_false(dt(2026, 0, 1, 0, 0).is_valid())
  assert_false(dt(2026, 13, 1, 0, 0).is_valid())
  assert_false(dt(2026, 1, 1, 24, 0).is_valid())
  assert_false(dt(2026, 1, 1, 0, 60).is_valid())
  assert_false(
    { year: 2026, month: 1, day: 1, hour: 0, minute: 0, second: 60, }.is_valid(),
  )
}

///|
test "audit: next/prev reject invalid input (regression)" {
  let daily = parse("0 9 * * *").unwrap()
  assert_true(daily.next_after(dt(2026, 2, 30, 0, 0)) is None)
  assert_true(daily.prev_before(dt(2026, 2, 30, 12, 0)) is None)
  assert_true(daily.next_after(dt(2026, 13, 1, 0, 0)) is None)
  assert_true(daily.next_after(dt(2026, 12, 24, 24, 0)) is None)
  assert_true(daily.prev_before(dt(2026, 12, 24, 0, 60)) is None)
}

///|
test "audit: next boundaries and impossible dates" {
  let dom31 = parse("0 0 31 * *").unwrap()
  assert_eq(
    dom31.next_after(dt(2026, 2, 1, 0, 0)).unwrap().to_string(),
    "2026-03-31 00:00",
  )
  assert_true(
    parse("0 0 31 4 *").unwrap().next_after(dt(2026, 1, 1, 0, 0)) is None,
  )
  assert_true(
    parse("0 9 L-30 2 *").unwrap().next_after(dt(2026, 1, 1, 0, 0)) is None,
  )
  assert_eq(
    parse("0 9 L-30 * *")
    .unwrap()
    .next_after(dt(2026, 3, 1, 0, 0))
    .unwrap()
    .to_string(),
    "2026-03-01 09:00",
  )
  // Year boundary at second resolution.
  let every_sec = parse("* * * * * *").unwrap()
  assert_eq(
    every_sec
    .next_after({
      year: 2026,
      month: 12,
      day: 31,
      hour: 23,
      minute: 59,
      second: 59,
    })
    .unwrap()
    .to_string_seconds(),
    "2027-01-01 00:00:00",
  )
  assert_eq(
    every_sec.prev_before(dt(2027, 1, 1, 0, 0)).unwrap().to_string_seconds(),
    "2026-12-31 23:59:59",
  )
}

///|
test "audit: W/LW/# month-skip matrix" {
  // 31W in February clamps to Feb 28 (Saturday in 2026) -> Fri 27th.
  assert_eq(
    parse("0 9 31W 2 *")
    .unwrap()
    .next_after(dt(2026, 1, 1, 0, 0))
    .unwrap()
    .to_string(),
    "2026-02-27 09:00",
  )
  // 1W when the 1st is a Sunday -> Monday 2nd (Nov 2026).
  assert_eq(
    parse("0 9 1W 11 *")
    .unwrap()
    .next_after(dt(2026, 1, 1, 0, 0))
    .unwrap()
    .to_string(),
    "2026-11-02 09:00",
  )
  // LW: May 31 2026 is a Sunday -> Friday May 29.
  assert_eq(
    parse("0 9 LW 5 *")
    .unwrap()
    .next_after(dt(2026, 1, 1, 0, 0))
    .unwrap()
    .to_string(),
    "2026-05-29 09:00",
  )
  // Fifth Monday: Jan/Feb 2027 have none, Mar 29 2027 is the first.
  assert_eq(
    parse("0 9 * * MON#5")
    .unwrap()
    .next_after(dt(2027, 1, 1, 0, 0))
    .unwrap()
    .to_string(),
    "2027-03-29 09:00",
  )
  // Combined specials in one field.
  let combo = parse("0 9 1,L * *").unwrap()
  let runs = combo.next_n(dt(2026, 12, 1, 0, 0), 3)
  assert_eq(runs[0].to_string(), "2026-12-01 09:00")
  assert_eq(runs[1].to_string(), "2026-12-31 09:00")
  assert_eq(runs[2].to_string(), "2027-01-01 09:00")
}

///|
test "audit: between/count/next_n limits" {
  let cron = parse("0 9 * * *").unwrap()
  let start = dt(2026, 12, 24, 0, 0)
  let end = dt(2026, 12, 31, 0, 0)
  assert_eq(cron.between(start, end, 0).length(), 0)
  assert_eq(cron.between(start, end, -5).length(), 0)
  assert_eq(cron.between(end, start, 100).length(), 0)
  assert_eq(cron.between(start, start, 100).length(), 0)
  assert_eq(cron.count_between(start, end, 3), 3)
  assert_eq(cron.next_n(start, 0).length(), 0)
  assert_eq(cron.next_n(start, -1).length(), 0)
  assert_eq(cron.prev_n(end, 0).length(), 0)
}

///|
test "audit: fixed offset half-hour and year rollover" {
  let cron = parse("0 9 * * *").unwrap()
  // UTC+05:30 (India): 09:00 local = 03:30 UTC.
  assert_eq(
    cron.next_after_in_offset(dt(2026, 12, 24, 0, 0), 330).unwrap().to_string(),
    "2026-12-24 03:30",
  )
  // UTC+08:00 across the year boundary.
  let early = parse("30 0 * * *").unwrap()
  assert_eq(
    early
    .next_after_in_offset(dt(2026, 12, 31, 17, 0), 480)
    .unwrap()
    .to_string(),
    "2027-01-01 16:30",
  )
  assert_true(
    parse("0 0 30 2 *").unwrap().next_after_in_offset(dt(2026, 1, 1, 0, 0), 480)
    is None,
  )
}

///|
test "audit: all built-in zones winter/summer offsets" {
  let winter = dt(2026, 1, 15, 12, 0)
  let summer = dt(2026, 7, 15, 12, 0)
  let cases = [
    ("UTC", 0, 0),
    ("Asia/Shanghai", 480, 480),
    ("Asia/Tokyo", 540, 540),
    ("Asia/Kolkata", 330, 330),
    ("America/New_York", -300, -240),
    ("America/Chicago", -360, -300),
    ("America/Denver", -420, -360),
    ("America/Los_Angeles", -480, -420),
    ("Europe/London", 0, 60),
    ("Europe/Berlin", 60, 120),
    ("Europe/Paris", 60, 120),
    ("Australia/Sydney", 660, 600),
  ]
  for (name, w, s) in cases {
    let z = zone(name).unwrap()
    assert_eq(z.offset_at_utc(winter), w)
    assert_eq(z.offset_at_utc(summer), s)
  }
  assert_true(zone("") is None)
  assert_true(zone("america/new_york") is None)
  assert_eq(fixed_zone("X", -90).offset_at_utc(winter), -90)
}

///|
test "audit: DST spring-forward gap never fires that day (regression)" {
  let daily230 = parse("30 2 * * *").unwrap()
  // New York 2026-03-08 02:30 does not exist; queried a day ahead
  // this used to return None.
  let ny = zone("America/New_York").unwrap()
  assert_eq(
    daily230.next_after_in_zone(dt(2026, 3, 7, 12, 0), ny).unwrap().to_string(),
    "2026-03-09 06:30",
  )
  // Berlin 2026-03-29 02:30 does not exist.
  let berlin = zone("Europe/Berlin").unwrap()
  assert_eq(
    daily230
    .next_after_in_zone(dt(2026, 3, 28, 12, 0), berlin)
    .unwrap()
    .to_string(),
    "2026-03-30 00:30",
  )
  // Sydney 2026-10-04 02:30 does not exist.
  let sydney = zone("Australia/Sydney").unwrap()
  assert_eq(
    daily230
    .next_after_in_zone(dt(2026, 10, 3, 12, 0), sydney)
    .unwrap()
    .to_string(),
    "2026-10-04 15:30",
  )
  // A yearly schedule inside the gap resumes the next year.
  let yearly = parse("30 2 8 3 *").unwrap()
  assert_eq(
    yearly.next_after_in_zone(dt(2026, 1, 1, 0, 0), ny).unwrap().to_string(),
    "2027-03-08 07:30",
  )
}

///|
test "audit: DST fall-back overlap fires once (regression)" {
  // New York 2026-11-01 01:30 occurs twice; only the first fires.
  let ny = zone("America/New_York").unwrap()
  let runs = parse("30 1 * * *")
    .unwrap()
    .next_n_in_zone(dt(2026, 10, 31, 12, 0), 3, ny)
  assert_eq(runs[0].to_string(), "2026-11-01 05:30")
  assert_eq(runs[1].to_string(), "2026-11-02 06:30")
  assert_eq(runs[2].to_string(), "2026-11-03 06:30")
  // Berlin 2026-10-25 02:30 occurs twice.
  let berlin = zone("Europe/Berlin").unwrap()
  let bruns = parse("30 2 * * *")
    .unwrap()
    .next_n_in_zone(dt(2026, 10, 24, 12, 0), 2, berlin)
  assert_eq(bruns[0].to_string(), "2026-10-25 00:30")
  assert_eq(bruns[1].to_string(), "2026-10-26 01:30")
  // Sydney 2026-04-05 02:30 occurs twice.
  let sydney = zone("Australia/Sydney").unwrap()
  let sruns = parse("30 2 * * *")
    .unwrap()
    .next_n_in_zone(dt(2026, 4, 3, 12, 0), 3, sydney)
  assert_eq(sruns[0].to_string(), "2026-04-03 15:30")
  assert_eq(sruns[1].to_string(), "2026-04-04 15:30")
  assert_eq(sruns[2].to_string(), "2026-04-05 16:30")
  // Dense schedule through the overlap hour: no duplicate wall times.
  let dense = parse("* 1 * * *").unwrap()
  let druns = dense.next_n_in_zone(dt(2026, 11, 1, 4, 0), 61, ny)
  assert_eq(druns.length(), 61)
  assert_eq(druns[59].to_string(), "2026-11-01 05:59")
  assert_eq(druns[60].to_string(), "2026-11-02 06:00")
  // Every-minute schedule: the repeated hour is skipped entirely.
  let every_min = parse("* * * * *").unwrap()
  let eruns = every_min.next_n_in_zone(dt(2026, 11, 1, 4, 0), 121, ny)
  assert_eq(eruns[118].to_string(), "2026-11-01 05:59")
  assert_eq(eruns[119].to_string(), "2026-11-01 07:00")
  assert_eq(eruns[120].to_string(), "2026-11-01 07:01")
}

///|
test "audit: matches_in_zone and zone year rollover" {
  let ny = zone("America/New_York").unwrap()
  let work = parse("0 9 * * MON-FRI").unwrap()
  assert_true(work.matches_in_zone(dt(2026, 1, 15, 14, 0), ny))
  assert_false(work.matches_in_zone(dt(2026, 1, 15, 13, 0), ny))
  assert_true(work.matches_in_zone(dt(2026, 7, 15, 13, 0), ny))
  // Sydney New Year: 2027-01-01 00:30 AEDT = 2026-12-31 13:30 UTC.
  let sydney = zone("Australia/Sydney").unwrap()
  assert_eq(
    parse("30 0 1 1 *")
    .unwrap()
    .next_after_in_zone(dt(2026, 12, 1, 0, 0), sydney)
    .unwrap()
    .to_string(),
    "2026-12-31 13:30",
  )
  assert_true(
    parse("0 0 30 2 *").unwrap().next_after_in_zone(dt(2026, 1, 1, 0, 0), ny)
    is None,
  )
}

///|
test "audit: describe both-restricted and specials (regression)" {
  assert_eq(
    parse("0,30 9 1 * MON").unwrap().describe(),
    "At minute 0 and 30 past hour 9 on day 1 of the month and on Mondays (either condition)",
  )
  assert_eq(
    parse("0,30 9 * * MON#1").unwrap().describe(),
    "At minute 0 and 30 past hour 9 on the first Monday of the month",
  )
  assert_eq(
    parse("0 9 L * MON").unwrap().describe_zh(),
    "每月最后一天、每周一（任一条件） 09:00",
  )
  assert_eq(parse("0 9 */1 * *").unwrap().describe(), "Every day at 09:00")
  assert_eq(parse("0 9 * * */1").unwrap().describe(), "Every day at 09:00")
  assert_eq(parse("0 9 */1 * *").unwrap().describe_zh(), "每天 09:00")
  assert_eq(
    parse("0 9 15W * *").unwrap().describe(),
    "On the weekday nearest day 15 of the month at 09:00",
  )
  assert_eq(
    parse("0 9 * * FRIL").unwrap().describe_zh(),
    "每月最后一个周五 09:00",
  )
  assert_eq(parse("0 0 29 2 *").unwrap().describe_zh(), "每年2月29日 00:00")
  assert_eq(parse("* * * * * *").unwrap().describe(), "Every second")
  assert_eq(parse("* * * * * *").unwrap().describe_zh(), "每秒")
}

///|
test "audit: canonical form matrix and dedup (regression)" {
  assert_eq(
    parse("0 9 * * MON#1,MON#1").unwrap().to_expression(),
    "0 9 * * 1#1",
  )
  assert_eq(parse("0 9 L,L * *").unwrap().to_expression(), "0 9 L * *")
  assert_eq(parse("0 9 15W,15W * *").unwrap().to_expression(), "0 9 15W * *")
  assert_eq(parse("09 09 * * *").unwrap().to_expression(), "9 9 * * *")
  assert_eq(parse("0 9 * JAN *").unwrap().to_expression(), "0 9 * 1 *")
  assert_eq(parse("*/1 * * * *").unwrap().to_expression(), "* * * * *")
  assert_eq(parse("0 9 * * 0-7").unwrap().to_expression(), "0 9 * * */1")
  assert_eq(parse("0 9 L-0 * *").unwrap().to_expression(), "0 9 L * *")
  assert_eq(parse("0 9 * * 7L").unwrap().to_expression(), "0 9 * * 0L")
}

///|
test "audit: equivalence symmetry and false cases" {
  let pairs = [
    ("0 9 * * MON-FRI", "0 9 * * 1-5"),
    ("@weekly", "0 0 * * SUN"),
    ("*/15 * * * *", "0,15,30,45 * * * *"),
    ("0 9 L * *", "0 9 L * *"),
  ]
  for (a, b) in pairs {
    assert_true(parse(a).unwrap().is_equivalent(parse(b).unwrap()))
    assert_true(parse(b).unwrap().is_equivalent(parse(a).unwrap()))
  }
  assert_false(
    parse("0 9 * * MON").unwrap().is_equivalent(parse("0 9 * * TUE").unwrap()),
  )
  assert_false(
    parse("0 9 1 * *").unwrap().is_equivalent(parse("0 9 2 * *").unwrap()),
  )
}

///|
test "audit: jitter bounds and determinism" {
  for seed in ["", "a", "host-a", "very-long-seed-value-123456789"] {
    for max_s in [1, 60, 300, 86400] {
      let offset = jitter_offset(seed, max_s)
      assert_true(offset >= 0 && offset <= max_s)
      assert_eq(offset, jitter_offset(seed, max_s))
    }
  }
  assert_eq(jitter_offset("host-a", -10), 0)
  assert_true(
    parse("0 0 30 2 *")
    .unwrap()
    .next_after_jittered(dt(2026, 1, 1, 0, 0), "host-a", 300)
    is None,
  )
}

///|
test "audit: iterator edges" {
  let impossible = parse("0 0 30 2 *").unwrap().iter_from(dt(2026, 1, 1, 0, 0))
  assert_true(impossible.next() is None)
  assert_true(impossible.next() is None)
  assert_eq(impossible.take(3).length(), 0)
  let cron = parse("0 9 * * *").unwrap()
  assert_eq(cron.iter_from(dt(2026, 12, 24, 0, 0)).take(0).length(), 0)
  assert_eq(cron.iter_from(dt(2026, 12, 24, 0, 0)).take(-2).length(), 0)
  assert_eq(
    cron.iter_from(dt(2026, 12, 24, 0, 0)).take(4),
    cron.next_n(dt(2026, 12, 24, 0, 0), 4),
  )
}

///|
test "audit: validate field positions" {
  assert_eq(validate("@daily").unwrap(), "0 0 * * *")
  match validate("60 * * * * *") {
    Err(e) => assert_eq(e, "field 1 (second): value out of range 0-59: 60")
    Ok(_) => assert_true(false)
  }
  match validate("* * 24 * * *") {
    Err(e) => assert_eq(e, "field 3 (hour): value out of range 0-23: 24")
    Ok(_) => assert_true(false)
  }
  match validate("0 9 32 * *") {
    Err(e) =>
      assert_eq(e, "field 3 (day-of-month): value out of range 1-31: 32")
    Ok(_) => assert_true(false)
  }
  match validate("0 9 * 13 *") {
    Err(e) => assert_eq(e, "field 4 (month): value out of range 1-12: 13")
    Ok(_) => assert_true(false)
  }
  match validate("0 9 * * 8") {
    Err(e) => assert_eq(e, "field 5 (day-of-week): value out of range 0-7: 8")
    Ok(_) => assert_true(false)
  }
  assert_true(validate("") is Err(_))
  assert_true(validate("@every 90m") is Err(_))
}

///|
test "audit: duration matrix and overflow (regression)" {
  assert_eq(parse_duration("90s").unwrap(), 90)
  assert_eq(parse_duration("15m").unwrap(), 900)
  assert_eq(parse_duration("1h30m").unwrap(), 5400)
  assert_eq(parse_duration("2h45m10s").unwrap(), 9910)
  assert_eq(parse_duration("1d").unwrap(), 86400)
  assert_eq(parse_duration("24855d").unwrap(), 2147472000)
  assert_true(parse_duration("24856d") is Err(_))
  assert_true(parse_duration("100000d") is Err(_))
  assert_true(parse_duration("1000000d") is Err(_))
  for bad in ["", "10", "0s", "0h0m", "-5m", "1.5h", "h", "1x", "1h30", " 90m"] {
    assert_true(parse_duration(bad) is Err(_))
  }
}

///|
test "audit: @every before anchor, exact, far future (regression)" {
  let every = parse_every("@every 90m").unwrap()
  let anchor = dt(2026, 12, 24, 0, 0)
  // Exactly on a fire time before the anchor: strictly after.
  assert_eq(
    every.next_after(anchor, dt(2026, 12, 23, 22, 30)).to_string(),
    "2026-12-24 00:00",
  )
  assert_eq(
    every.next_after(anchor, dt(2026, 12, 23, 21, 0)).to_string(),
    "2026-12-23 22:30",
  )
  assert_eq(
    every.next_after(anchor, dt(2026, 12, 23, 23, 0)).to_string(),
    "2026-12-24 00:00",
  )
  assert_eq(every.next_after(anchor, anchor).to_string(), "2026-12-24 01:30")
  // Far future: no 32-bit overflow in k * interval.
  let every_sec = parse_every("@every 1s").unwrap()
  assert_eq(
    every_sec
    .next_after(dt(1970, 1, 1, 0, 0), dt(2100, 1, 1, 0, 0))
    .to_string_seconds(),
    "2100-01-01 00:00:01",
  )
  for bad in ["@every", "@every 90", "every 90m", "@every 90m extra", ""] {
    assert_true(parse_every(bad) is Err(_))
  }
  assert_true(parse_every("@EVERY 90m") is Ok(_))
}

///|
test "audit: conflicts edges and huge window (regression)" {
  let daily = parse("0 9 * * *").unwrap()
  let monday = parse("0 9 * * MON").unwrap()
  let start = dt(2026, 12, 24, 0, 0)
  assert_false(daily.conflicts_with(monday, start, 0))
  assert_false(daily.conflicts_with(monday, start, -10))
  assert_true(daily.conflicts_with(monday, start, 30000))
  assert_true(daily.conflicts_with(monday, start, 100000))
  let impossible = parse("0 0 30 2 *").unwrap()
  assert_false(daily.conflicts_with(impossible, start, 366))
  assert_eq(
    daily.conflicts_between(monday, start, dt(2027, 12, 31, 0, 0), 0).length(),
    0,
  )
  // Seconds-level conflict.
  let a = parse("30 0 9 * * *").unwrap()
  let b = parse("30 0 9 * * MON").unwrap()
  assert_eq(
    a.first_conflict(b, start, 7).unwrap().to_string_seconds(),
    "2026-12-28 09:00:30",
  )
}

///|
test "audit: add_seconds/minutes boundaries and large spans (regression)" {
  assert_eq(
    dt(1970, 1, 1, 0, 0).add_seconds(-1).to_string_seconds(),
    "1969-12-31 23:59:59",
  )
  assert_eq(
    dt(2026, 12, 24, 0, 0).add_minutes(100000000).to_string(),
    "2217-02-10 10:40",
  )
  assert_eq(
    dt(2026, 3, 1, 0, 0).add_minutes(-1).to_string(),
    "2026-02-28 23:59",
  )
  assert_eq(
    dt(2028, 3, 1, 0, 0).add_minutes(-1).to_string(),
    "2028-02-29 23:59",
  )
  assert_eq(
    dt(2100, 3, 1, 0, 0).add_minutes(-1).to_string(),
    "2100-02-28 23:59",
  )
  assert_eq(
    dt(2026, 1, 31, 0, 0).add_seconds(86400).to_string(),
    "2026-02-01 00:00",
  )
  // Round trip.
  let base = dt(2026, 12, 24, 12, 34)
  assert_eq(base.add_seconds(1000000).add_seconds(-1000000), base)
  assert_eq(base.add_minutes(-100000).add_minutes(100000), base)
}

///|
test "audit: epoch_seconds known values" {
  assert_eq(dt(1970, 1, 1, 0, 0).epoch_seconds(), 0L)
  assert_eq(dt(2000, 1, 1, 0, 0).epoch_seconds(), 946684800L)
  assert_eq(dt(1900, 1, 1, 0, 0).epoch_seconds(), -2208988800L)
  assert_eq(
    { year: 1969, month: 12, day: 31, hour: 23, minute: 59, second: 59, }.epoch_seconds(),
    -1L,
  )
}

///|
test "audit: README examples" {
  let cron = parse("0 9 * * MON-FRI").unwrap()
  assert_eq(cron.describe(), "Every weekday at 09:00")
  assert_eq(cron.describe_zh(), "工作日 09:00")
  let start = dt(2026, 12, 24, 12, 0)
  let runs = cron.next_n(start, 5)
  assert_eq(runs[0].to_string(), "2026-12-25 09:00")
  assert_eq(runs[1].to_string(), "2026-12-28 09:00")
  assert_eq(parse("*/20 * * * * *").unwrap().describe(), "Every 20 seconds")
  assert_eq(
    cron.next_after_in_offset(start, 480).unwrap().to_string(),
    "2026-12-25 01:00",
  )
  assert_true(cron.conflicts_with(parse("0 9 * * *").unwrap(), start, 7))
  assert_eq(
    parse("0 9 L * *").unwrap().describe_zh(),
    "每月最后一天 09:00",
  )
  assert_eq(cron.prev_before(start).unwrap().to_string(), "2026-12-24 09:00")
  assert_eq(cron.to_expression(), "0 9 * * 1-5")
  assert_true(cron.is_equivalent(parse("0 9 * * 1-5").unwrap()))
  let ny = zone("America/New_York").unwrap()
  assert_eq(
    cron.next_after_in_zone(start, ny).unwrap().to_string(),
    "2026-12-24 14:00",
  )
  assert_eq(cron.iter_from(start).take(3).length(), 3)
  assert_eq(validate("0 9 * * MON-FRI").unwrap(), "0 9 * * 1-5")
  let every = parse_every("@every 90m").unwrap()
  assert_eq(every.next_after(start, start).to_string(), "2026-12-24 13:30")
}

///|
test "audit: property sweep across expressions and start dates" {
  let exprs = [
    "*/15 9-17 * * MON-FRI", "0 9 L * *", "30 4 1,15 * *", "0 0 29 2 *", "*/20 * * * * *",
    "0 9 * * MON#1", "0 12 15W * *", "0 0 * * FRIL", "0 9 1 * MON", "0 9 LW * *",
    "0 9 * * 5#5", "30 2 * * *", "0 0 */1 * MON", "0,30 9 1 * MON",
  ]
  let starts = [
    dt(2026, 1, 1, 0, 0),
    dt(2026, 2, 28, 23, 59),
    dt(2026, 12, 31, 23, 59),
    dt(2028, 2, 29, 12, 0),
    dt(2100, 2, 28, 12, 0),
  ]
  for expr in exprs {
    let cron = parse(expr).unwrap()
    assert_true(cron.describe().length() > 0)
    assert_true(cron.describe_zh().length() > 0)
    assert_true(cron.is_equivalent(parse(cron.to_expression()).unwrap()))
    for start in starts {
      let mut cur = start
      for _ in 0..<6 {
        let next = cron.next_after(cur).unwrap()
        assert_true(cron.matches(next))
        assert_true(next.is_valid())
        assert_true(next.epoch_seconds() > cur.epoch_seconds())
        let prev = cron.prev_before(next).unwrap()
        assert_true(cron.matches(prev))
        assert_true(prev.epoch_seconds() <= cur.epoch_seconds())
        assert_eq(cron.next_after(prev).unwrap(), next)
        cur = next
      }
    }
  }
}

///|
test "audit: property between/count/iter/next_n agree" {
  let exprs = ["*/15 * * * *", "0 9 * * MON-FRI", "0 9 L * *", "*/20 * * * * *"]
  let start = dt(2026, 12, 24, 0, 0)
  let end = dt(2027, 1, 31, 0, 0)
  for expr in exprs {
    let cron = parse(expr).unwrap()
    let window = cron.between(start, end, 100000)
    assert_eq(cron.count_between(start, end, 100000), window.length())
    assert_eq(cron.next_n(start, window.length()), window)
    assert_eq(cron.iter_from(start).take(window.length()), window)
    for run in window {
      assert_true(cron.matches(run))
      assert_true(run.epoch_seconds() > start.epoch_seconds())
      assert_true(run.epoch_seconds() <= end.epoch_seconds())
    }
  }
}
