///|
test "parse basic fields" {
  let cron = parse("*/15 9-17 * * MON-FRI").unwrap()
  assert_eq(cron.minutes, [0, 15, 30, 45])
  assert_eq(cron.hours, [9, 10, 11, 12, 13, 14, 15, 16, 17])
  assert_eq(cron.days_of_week, [1, 2, 3, 4, 5])
}

///|
test "parse lists ranges steps and names" {
  let cron = parse("0,30 8 1,15 JAN,MAR *").unwrap()
  assert_eq(cron.minutes, [0, 30])
  assert_eq(cron.days_of_month, [1, 15])
  assert_eq(cron.months, [1, 3])
  let stepped = parse("2/20 * * * *").unwrap()
  assert_eq(stepped.minutes, [2, 22, 42])
}

///|
test "aliases and sunday as 7" {
  assert_eq(parse("@daily").unwrap().hours, [0])
  assert_eq(parse("@hourly").unwrap().minutes, [0])
  assert_eq(parse("0 0 * * 7").unwrap().days_of_week, [0])
  assert_eq(parse("0 0 * * SUN").unwrap().days_of_week, [0])
}

///|
test "invalid expressions are rejected" {
  assert_true(parse("* * * *") is Err(_))
  assert_true(parse("60 * * * *") is Err(_))
  assert_true(parse("* 24 * * *") is Err(_))
  assert_true(parse("*/0 * * * *") is Err(_))
  assert_true(parse("5-1 * * * *") is Err(_))
  assert_true(parse("x * * * *") is Err(_))
  assert_true(parse("* * * FOO *") is Err(_))
}

///|
test "weekday and leap years" {
  // 2026-12-24 is a Thursday.
  assert_eq(weekday(2026, 12, 24), 4)
  assert_eq(weekday(1970, 1, 1), 4)
  assert_true(is_leap_year(2028))
  assert_false(is_leap_year(2026))
  assert_false(is_leap_year(2100))
  assert_true(is_leap_year(2000))
  assert_eq(days_in_month(2028, 2), 29)
}

///|
test "matches with dom/dow OR semantics" {
  // Fires on the 1st of the month OR on Mondays (standard cron rule).
  let cron = parse("0 9 1 * MON").unwrap()
  // 2026-12-28 is a Monday, not the 1st.
  assert_true(
    cron.matches({
      year: 2026,
      month: 12,
      day: 28,
      hour: 9,
      minute: 0,
      second: 0,
    }),
  )
  // 2027-01-01 is a Friday, but it is the 1st.
  assert_true(
    cron.matches({
      year: 2027,
      month: 1,
      day: 1,
      hour: 9,
      minute: 0,
      second: 0,
    }),
  )
  // 2026-12-29 is a Tuesday and not the 1st.
  assert_false(
    cron.matches({
      year: 2026,
      month: 12,
      day: 29,
      hour: 9,
      minute: 0,
      second: 0,
    }),
  )
}

///|
test "next_after same day and next day" {
  let cron = parse("30 9 * * *").unwrap()
  let a = cron
    .next_after({
      year: 2026,
      month: 12,
      day: 24,
      hour: 9,
      minute: 0,
      second: 0,
    })
    .unwrap()
  assert_eq(a.to_string(), "2026-12-24 09:30")
  // Strictly after: exactly at fire time rolls to tomorrow.
  let b = cron.next_after(a).unwrap()
  assert_eq(b.to_string(), "2026-12-25 09:30")
}

///|
test "next_after weekdays only" {
  let cron = parse("0 9 * * MON-FRI").unwrap()
  // Friday 2026-12-25 10:00 -> Monday 2026-12-28 09:00.
  let next = cron
    .next_after({
      year: 2026,
      month: 12,
      day: 25,
      hour: 10,
      minute: 0,
      second: 0,
    })
    .unwrap()
  assert_eq(next.to_string(), "2026-12-28 09:00")
}

///|
test "next_after month and year boundaries, leap day" {
  let monthly = parse("0 0 1 * *").unwrap()
  let next = monthly
    .next_after({
      year: 2026,
      month: 12,
      day: 24,
      hour: 12,
      minute: 0,
      second: 0,
    })
    .unwrap()
  assert_eq(next.to_string(), "2027-01-01 00:00")
  let leap = parse("0 12 29 2 *").unwrap()
  let leap_next = leap
    .next_after({ year: 2026, month: 3, day: 1, hour: 0, minute: 0, second: 0, })
    .unwrap()
  assert_eq(leap_next.to_string(), "2028-02-29 12:00")
}

///|
test "impossible schedule returns None and next_n works" {
  let impossible = parse("0 0 30 2 *").unwrap()
  assert_true(
    impossible.next_after({
      year: 2026,
      month: 1,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    })
    is None,
  )
  let hourly = parse("@hourly").unwrap()
  let runs = hourly.next_n(
    { year: 2026, month: 12, day: 24, hour: 23, minute: 30, second: 0, },
    3,
  )
  assert_eq(runs.length(), 3)
  assert_eq(runs[0].to_string(), "2026-12-25 00:00")
  assert_eq(runs[2].to_string(), "2026-12-25 02:00")
}

///|
test "six-field expressions with seconds" {
  let cron = parse("*/20 * * * * *").unwrap()
  assert_true(cron.has_seconds)
  assert_eq(cron.seconds, [0, 20, 40])
  let five = parse("* * * * *").unwrap()
  assert_false(five.has_seconds)
  assert_eq(five.seconds, [0])
  assert_true(parse("60 * * * * *") is Err(_))
  assert_true(parse("* * * * * * *") is Err(_))
}

///|
test "next_after with seconds resolution" {
  let cron = parse("30 0 9 * * *").unwrap()
  let a = cron
    .next_after({
      year: 2026,
      month: 12,
      day: 24,
      hour: 9,
      minute: 0,
      second: 29,
    })
    .unwrap()
  assert_eq(a.to_string_seconds(), "2026-12-24 09:00:30")
  // Strictly after rolls to the next day.
  let b = cron.next_after(a).unwrap()
  assert_eq(b.to_string_seconds(), "2026-12-25 09:00:30")
  let every20 = parse("*/20 * * * * *").unwrap()
  let runs = every20.next_n(
    { year: 2026, month: 12, day: 24, hour: 23, minute: 59, second: 50, },
    3,
  )
  assert_eq(runs[0].to_string_seconds(), "2026-12-25 00:00:00")
  assert_eq(runs[1].to_string_seconds(), "2026-12-25 00:00:20")
  assert_eq(runs[2].to_string_seconds(), "2026-12-25 00:00:40")
}

///|
test "matches checks the second" {
  let cron = parse("15 30 8 * * *").unwrap()
  assert_true(
    cron.matches({
      year: 2026,
      month: 12,
      day: 24,
      hour: 8,
      minute: 30,
      second: 15,
    }),
  )
  assert_false(
    cron.matches({
      year: 2026,
      month: 12,
      day: 24,
      hour: 8,
      minute: 30,
      second: 16,
    }),
  )
  // A 5-field schedule fires only at second 0.
  let five = parse("30 8 * * *").unwrap()
  assert_false(
    five.matches({
      year: 2026,
      month: 12,
      day: 24,
      hour: 8,
      minute: 30,
      second: 15,
    }),
  )
}

///|
test "add_minutes rolls over boundaries" {
  let dt : DateTime = {
    year: 2026,
    month: 12,
    day: 31,
    hour: 23,
    minute: 30,
    second: 0,
  }
  assert_eq(dt.add_minutes(60).to_string(), "2027-01-01 00:30")
  assert_eq(dt.add_minutes(-1440).to_string(), "2026-12-30 23:30")
  let leap : DateTime = {
    year: 2028,
    month: 2,
    day: 28,
    hour: 23,
    minute: 0,
    second: 0,
  }
  assert_eq(leap.add_minutes(120).to_string(), "2028-02-29 01:00")
  assert_eq(dt.add_seconds(90).to_string_seconds(), "2026-12-31 23:31:30")
  assert_eq(dt.add_seconds(-3600).to_string(), "2026-12-31 22:30")
}

///|
test "fixed UTC offset schedules" {
  // 09:00 in UTC+08:00 (China) is 01:00 UTC.
  let cron = parse("0 9 * * MON-FRI").unwrap()
  let next = cron
    .next_after_in_offset(
      { year: 2026, month: 12, day: 24, hour: 0, minute: 0, second: 0, },
      480,
    )
    .unwrap()
  assert_eq(next.to_string(), "2026-12-24 01:00")
  assert_true(
    cron.matches_in_offset(
      { year: 2026, month: 12, day: 24, hour: 1, minute: 0, second: 0, },
      480,
    ),
  )
  assert_false(
    cron.matches_in_offset(
      { year: 2026, month: 12, day: 24, hour: 9, minute: 0, second: 0, },
      480,
    ),
  )
  // Negative offset: 09:00 at UTC-05:00 is 14:00 UTC, and the local
  // date may lag the UTC date.
  let runs = cron.next_n_in_offset(
    { year: 2026, month: 12, day: 25, hour: 15, minute: 0, second: 0, },
    2,
    -300,
  )
  assert_eq(runs[0].to_string(), "2026-12-28 14:00")
  assert_eq(runs[1].to_string(), "2026-12-29 14:00")
}

///|
test "describe in English" {
  assert_eq(
    parse("0 9 * * MON-FRI").unwrap().describe(),
    "Every weekday at 09:00",
  )
  assert_eq(parse("*/15 * * * *").unwrap().describe(), "Every 15 minutes")
  assert_eq(parse("* * * * *").unwrap().describe(), "Every minute")
  assert_eq(parse("@hourly").unwrap().describe(), "Every hour")
  assert_eq(parse("0 0 * * 0").unwrap().describe(), "Every Sunday at 00:00")
  assert_eq(parse("30 8 * * *").unwrap().describe(), "Every day at 08:30")
  assert_eq(
    parse("30 8 1,15 * *").unwrap().describe(),
    "On day 1 and 15 of the month at 08:30",
  )
  assert_eq(parse("0 0 1 1 *").unwrap().describe(), "On January 1 at 00:00")
  assert_eq(parse("0 12 29 2 *").unwrap().describe(), "On February 29 at 12:00")
  assert_eq(parse("*/30 * * * * *").unwrap().describe(), "Every 30 seconds")
  assert_eq(parse("15 30 8 * * *").unwrap().describe(), "Every day at 08:30:15")
  assert_eq(
    parse("0 9-17 * * MON-FRI").unwrap().describe(),
    "At minute 0 past hour 9, 10, 11, 12, 13, 14, 15, 16, and 17 on weekdays",
  )
}

///|
test "describe in Chinese" {
  assert_eq(parse("0 9 * * MON-FRI").unwrap().describe_zh(), "工作日 09:00")
  assert_eq(parse("*/15 * * * *").unwrap().describe_zh(), "每15分钟")
  assert_eq(parse("30 8 * * *").unwrap().describe_zh(), "每天 08:30")
  assert_eq(parse("0 0 * * 0").unwrap().describe_zh(), "每周日 00:00")
  assert_eq(parse("0 0 1 1 *").unwrap().describe_zh(), "每年1月1日 00:00")
  assert_eq(
    parse("30 8 1,15 * *").unwrap().describe_zh(),
    "每月1日、15日 08:30",
  )
}

///|
test "between enumerates a window with a limit" {
  let cron = parse("0 9 * * MON-FRI").unwrap()
  let runs = cron.between(
    { year: 2026, month: 12, day: 24, hour: 0, minute: 0, second: 0, },
    { year: 2026, month: 12, day: 29, hour: 9, minute: 0, second: 0, },
    100,
  )
  assert_eq(runs.length(), 4)
  assert_eq(runs[0].to_string(), "2026-12-24 09:00")
  assert_eq(runs[3].to_string(), "2026-12-29 09:00")
  // The limit caps dense schedules.
  let dense = parse("* * * * * *").unwrap()
  let capped = dense.between(
    { year: 2026, month: 12, day: 24, hour: 0, minute: 0, second: 0, },
    { year: 2026, month: 12, day: 25, hour: 0, minute: 0, second: 0, },
    5,
  )
  assert_eq(capped.length(), 5)
}

///|
test "conflict detection between schedules" {
  let start : DateTime = {
    year: 2026,
    month: 12,
    day: 24,
    hour: 0,
    minute: 0,
    second: 0,
  }
  let weekdays = parse("0 9 * * MON-FRI").unwrap()
  let daily = parse("0 9 * * *").unwrap()
  let weekends = parse("0 9 * * SAT,SUN").unwrap()
  let half_hourly = parse("30 9 * * *").unwrap()
  assert_true(weekdays.conflicts_with(daily, start, 7))
  let first = weekdays.first_conflict(daily, start, 7).unwrap()
  assert_eq(first.to_string(), "2026-12-24 09:00")
  // Weekday and weekend 09:00 schedules never collide.
  assert_false(weekdays.conflicts_with(weekends, start, 366))
  // Same hour, different minute: no collision.
  assert_false(daily.conflicts_with(half_hourly, start, 30))
  let hits = weekdays.conflicts_between(
    daily,
    start,
    { year: 2026, month: 12, day: 29, hour: 0, minute: 0, second: 0, },
    100,
  )
  assert_eq(hits.length(), 3)
  assert_eq(hits[2].to_string(), "2026-12-28 09:00")
}

///|
test "L last day of month" {
  let cron = parse("0 9 L * *").unwrap()
  let runs = cron.next_n(
    { year: 2026, month: 12, day: 1, hour: 0, minute: 0, second: 0, },
    3,
  )
  assert_eq(runs[0].to_string(), "2026-12-31 09:00")
  assert_eq(runs[1].to_string(), "2027-01-31 09:00")
  assert_eq(runs[2].to_string(), "2027-02-28 09:00")
  // L-1 is the day before the last day; leap February included.
  let offset = parse("0 9 L-1 2 *").unwrap()
  let leap = offset
    .next_after({ year: 2027, month: 3, day: 1, hour: 0, minute: 0, second: 0, })
    .unwrap()
  assert_eq(leap.to_string(), "2028-02-28 09:00")
  assert_eq(cron.describe(), "On the last day of the month at 09:00")
  assert_eq(cron.describe_zh(), "每月最后一天 09:00")
}

///|
test "LW last weekday and nW nearest weekday" {
  // 2027-01-31 is a Sunday, so LW fires Friday 2027-01-29.
  let lw = parse("0 9 LW * *").unwrap()
  let next = lw
    .next_after({ year: 2027, month: 1, day: 1, hour: 0, minute: 0, second: 0, })
    .unwrap()
  assert_eq(next.to_string(), "2027-01-29 09:00")
  // 2026-08-15 is a Saturday -> Friday 14th; 2026-11-15 is a
  // Sunday -> Monday 16th.
  let w = parse("0 9 15W * *").unwrap()
  let aug = w
    .next_after({ year: 2026, month: 8, day: 1, hour: 0, minute: 0, second: 0, })
    .unwrap()
  assert_eq(aug.to_string(), "2026-08-14 09:00")
  let nov = w
    .next_after({
      year: 2026,
      month: 11,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    })
    .unwrap()
  assert_eq(nov.to_string(), "2026-11-16 09:00")
  // 2026-08-01 is a Saturday: 1W must not cross into July, so it
  // fires Monday 2026-08-03.
  let first = parse("0 9 1W 8 *").unwrap()
  let aug_first = first
    .next_after({ year: 2026, month: 1, day: 1, hour: 0, minute: 0, second: 0, })
    .unwrap()
  assert_eq(aug_first.to_string(), "2026-08-03 09:00")
}

///|
test "nth and last weekday of month (# and dL)" {
  // First Monday of January 2027 is Jan 4.
  let first_mon = parse("0 9 * * MON#1").unwrap()
  let next = first_mon
    .next_after({ year: 2027, month: 1, day: 1, hour: 0, minute: 0, second: 0, })
    .unwrap()
  assert_eq(next.to_string(), "2027-01-04 09:00")
  assert_eq(first_mon.describe(), "On the first Monday of the month at 09:00")
  assert_eq(first_mon.describe_zh(), "每月第1个周一 09:00")
  // Last Friday of December 2026 is Dec 25.
  let last_fri = parse("0 9 * * FRIL").unwrap()
  let dec = last_fri
    .next_after({
      year: 2026,
      month: 12,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    })
    .unwrap()
  assert_eq(dec.to_string(), "2026-12-25 09:00")
  // Months without a fifth Friday are skipped.
  let fifth_fri = parse("0 9 * * 5#5").unwrap()
  let runs = fifth_fri.next_n(
    { year: 2027, month: 1, day: 1, hour: 0, minute: 0, second: 0, },
    2,
  )
  assert_eq(runs[0].to_string(), "2027-01-29 09:00")
  assert_eq(runs[1].to_string(), "2027-04-30 09:00")
  // Bare L in day-of-week means Saturday (Quartz).
  assert_eq(parse("0 9 * * L").unwrap().days_of_week, [6])
}

///|
test "invalid L/W/# expressions are rejected" {
  assert_true(parse("0 9 L-31 * *") is Err(_))
  assert_true(parse("0 9 0W * *") is Err(_))
  assert_true(parse("0 9 32W * *") is Err(_))
  assert_true(parse("0 9 * * MON#0") is Err(_))
  assert_true(parse("0 9 * * MON#6") is Err(_))
  assert_true(parse("0 9 * * 8#1") is Err(_))
  assert_true(parse("0 9 * * FOO#1") is Err(_))
}

///|
test "prev_before mirrors next_after" {
  let cron = parse("0 9 * * MON-FRI").unwrap()
  // Monday 2026-12-28 08:00 -> Friday 2026-12-25 09:00.
  let prev = cron
    .prev_before({
      year: 2026,
      month: 12,
      day: 28,
      hour: 8,
      minute: 0,
      second: 0,
    })
    .unwrap()
  assert_eq(prev.to_string(), "2026-12-25 09:00")
  // Strictly before: exactly at fire time rolls back a day.
  let at = cron
    .prev_before({
      year: 2026,
      month: 12,
      day: 28,
      hour: 9,
      minute: 0,
      second: 0,
    })
    .unwrap()
  assert_eq(at.to_string(), "2026-12-25 09:00")
  // Round trip: next_after(prev) is the original fire time.
  let back = cron.next_after(prev).unwrap()
  assert_eq(back.to_string(), "2026-12-28 09:00")
  // Month/year boundary and leap day backwards.
  let monthly = parse("0 0 1 * *").unwrap()
  assert_eq(
    monthly
    .prev_before({
      year: 2027,
      month: 1,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    })
    .unwrap()
    .to_string(),
    "2026-12-01 00:00",
  )
  let leap = parse("0 12 29 2 *").unwrap()
  assert_eq(
    leap
    .prev_before({
      year: 2030,
      month: 1,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    })
    .unwrap()
    .to_string(),
    "2028-02-29 12:00",
  )
  // L special backwards: before 2027-01-15, last day was 2026-12-31.
  let last = parse("0 9 L * *").unwrap()
  assert_eq(
    last
    .prev_before({
      year: 2027,
      month: 1,
      day: 15,
      hour: 0,
      minute: 0,
      second: 0,
    })
    .unwrap()
    .to_string(),
    "2026-12-31 09:00",
  )
  // Impossible schedule.
  assert_true(
    parse("0 0 30 2 *")
    .unwrap()
    .prev_before({
      year: 2026,
      month: 1,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    })
    is None,
  )
}

///|
test "prev_n and count_between" {
  let cron = parse("0 9 * * MON-FRI").unwrap()
  let runs = cron.prev_n(
    { year: 2026, month: 12, day: 29, hour: 10, minute: 0, second: 0, },
    3,
  )
  assert_eq(runs.length(), 3)
  assert_eq(runs[0].to_string(), "2026-12-29 09:00")
  assert_eq(runs[1].to_string(), "2026-12-28 09:00")
  assert_eq(runs[2].to_string(), "2026-12-25 09:00")
  // Weekday 09:00 fires 4 times in (Dec 24 00:00, Dec 29 09:00].
  assert_eq(
    cron.count_between(
      { year: 2026, month: 12, day: 24, hour: 0, minute: 0, second: 0, },
      { year: 2026, month: 12, day: 29, hour: 9, minute: 0, second: 0, },
      100,
    ),
    4,
  )
  // Seconds resolution backwards.
  let every20 = parse("*/20 * * * * *").unwrap()
  assert_eq(
    every20
    .prev_before({
      year: 2026,
      month: 12,
      day: 25,
      hour: 0,
      minute: 0,
      second: 5,
    })
    .unwrap()
    .to_string_seconds(),
    "2026-12-25 00:00:00",
  )
}

///|
test "canonical expression output" {
  assert_eq(parse("@daily").unwrap().to_expression(), "0 0 * * *")
  assert_eq(parse("0 9 * * MON-FRI").unwrap().to_expression(), "0 9 * * 1-5")
  assert_eq(
    parse("*/15 9-17 * * *").unwrap().to_expression(),
    "*/15 9-17 * * *",
  )
  assert_eq(parse("0 0 * * 7").unwrap().to_expression(), "0 0 * * 0")
  assert_eq(parse("30 0 9 L * *").unwrap().to_expression(), "30 0 9 L * *")
  assert_eq(parse("0 9 * * MON#1").unwrap().to_expression(), "0 9 * * 1#1")
  assert_eq(parse("0 9 15W * FRIL").unwrap().to_expression(), "0 9 15W * 5L")
  assert_eq(
    parse("0,30 8 1,15 JAN,MAR *").unwrap().to_expression(),
    "*/30 8 1,15 1,3 *",
  )
  // Round trip: parsing the canonical form is equivalent.
  let exprs = [
    "0 9 * * MON-FRI", "*/20 * * * * *", "0 9 L-2 * *", "0 9 * * 5#5",
  ]
  for expr in exprs {
    let cron = parse(expr).unwrap()
    let again = parse(cron.to_expression()).unwrap()
    assert_true(cron.is_equivalent(again))
  }
}

///|
test "schedule equivalence" {
  assert_true(
    parse("0 9 * * MON-FRI")
    .unwrap()
    .is_equivalent(parse("0 9 * * 1-5").unwrap()),
  )
  assert_true(
    parse("@daily").unwrap().is_equivalent(parse("0 0 * * *").unwrap()),
  )
  assert_true(
    parse("0 0 * * 7").unwrap().is_equivalent(parse("0 0 * * SUN").unwrap()),
  )
  // 5-field vs 6-field with second 0.
  assert_true(
    parse("0 9 * * *").unwrap().is_equivalent(parse("0 0 9 * * *").unwrap()),
  )
  assert_false(
    parse("0 9 * * *").unwrap().is_equivalent(parse("0 10 * * *").unwrap()),
  )
  assert_false(
    parse("0 9 * * MON#1")
    .unwrap()
    .is_equivalent(parse("0 9 * * MON#2").unwrap()),
  )
}

///|
test "deterministic jitter spreads start times" {
  // Same seed, same offset; offset always inside the window.
  assert_eq(jitter_offset("host-a", 300), jitter_offset("host-a", 300))
  let seeds = ["host-a", "host-b", "host-c", "job-1", "job-2", "worker-7"]
  let offsets : Array[Int32] = []
  for seed in seeds {
    let offset = jitter_offset(seed, 300)
    assert_true(offset >= 0 && offset <= 300)
    offsets.push(offset)
  }
  // Different seeds spread out (not all identical).
  let mut distinct = 0
  for offset in offsets {
    if offset != offsets[0] {
      distinct = distinct + 1
    }
  }
  assert_true(distinct > 0)
  assert_eq(jitter_offset("host-a", 0), 0)
  // Jittered next run is the plain next run plus the offset.
  let cron = parse("0 9 * * *").unwrap()
  let start : DateTime = {
    year: 2026,
    month: 12,
    day: 24,
    hour: 0,
    minute: 0,
    second: 0,
  }
  let plain = cron.next_after(start).unwrap()
  let jittered = cron.next_after_jittered(start, "host-a", 300).unwrap()
  assert_eq(
    jittered.epoch_seconds() - plain.epoch_seconds(),
    jitter_offset("host-a", 300).to_int64(),
  )
}

///|
test "regression: overflow, alias whitespace, leap gap, canonical OR" {
  assert_true(parse("4294967301 * * * *") is Err(_))
  assert_true(parse("99999999999999999999 * * * *") is Err(_))
  assert_true(parse("  @daily  ") is Ok(_))
  let leap = parse("0 0 29 2 *").unwrap()
  // 2100 is not a leap year: 2096 -> 2104 is an 8-year gap.
  assert_eq(
    leap
    .next_after({ year: 2097, month: 1, day: 1, hour: 0, minute: 0, second: 0, })
    .unwrap()
    .to_string(),
    "2104-02-29 00:00",
  )
  assert_eq(
    leap
    .prev_before({
      year: 2103,
      month: 1,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    })
    .unwrap()
    .to_string(),
    "2096-02-29 00:00",
  )
  // Restricted-but-full dom keeps OR semantics in canonical form.
  let full_dom = parse("0 0 */1 * MON").unwrap()
  assert_eq(full_dom.to_expression(), "0 0 */1 * 1")
  assert_false(full_dom.is_equivalent(parse("0 0 * * MON").unwrap()))
  assert_true(full_dom.is_equivalent(parse(full_dom.to_expression()).unwrap()))
}

///|
test "regression: describe specials and invalid dates" {
  assert_eq(
    parse("0 0 L * MON").unwrap().describe(),
    "On the last day of the month and every Monday (either condition) at 00:00",
  )
  assert_eq(
    parse("0,30 9 L * *").unwrap().describe(),
    "At minute 0 and 30 past hour 9 on the last day of the month",
  )
  let cron = parse("* * * * *").unwrap()
  assert_false(
    cron.matches({
      year: 2026,
      month: 2,
      day: 30,
      hour: 0,
      minute: 0,
      second: 0,
    }),
  )
  assert_false(
    cron.matches({
      year: 2026,
      month: 13,
      day: 1,
      hour: 0,
      minute: 0,
      second: 0,
    }),
  )
  assert_eq(weekday(2026, 13, 1), -1)
  assert_true(
    { year: 2028, month: 2, day: 29, hour: 0, minute: 0, second: 0, }.is_valid(),
  )
}

///|
test "time zones with DST" {
  let ny = zone("America/New_York").unwrap()
  // Winter: EST = UTC-5; summer: EDT = UTC-4.
  assert_eq(
    ny.offset_at_utc({
      year: 2026,
      month: 1,
      day: 15,
      hour: 12,
      minute: 0,
      second: 0,
    }),
    -300,
  )
  assert_eq(
    ny.offset_at_utc({
      year: 2026,
      month: 7,
      day: 15,
      hour: 12,
      minute: 0,
      second: 0,
    }),
    -240,
  )
  // Weekday 09:00 New York = 14:00 UTC in winter, 13:00 UTC in summer.
  let work = parse("0 9 * * MON-FRI").unwrap()
  assert_eq(
    work
    .next_after_in_zone(
      { year: 2026, month: 1, day: 15, hour: 0, minute: 0, second: 0, },
      ny,
    )
    .unwrap()
    .to_string(),
    "2026-01-15 14:00",
  )
  assert_eq(
    work
    .next_after_in_zone(
      { year: 2026, month: 7, day: 15, hour: 0, minute: 0, second: 0, },
      ny,
    )
    .unwrap()
    .to_string(),
    "2026-07-15 13:00",
  )
  // EU: Berlin switches at 01:00 UTC last Sunday of March 2026-03-29.
  let berlin = zone("Europe/Berlin").unwrap()
  assert_eq(
    berlin.offset_at_utc({
      year: 2026,
      month: 3,
      day: 29,
      hour: 0,
      minute: 59,
      second: 0,
    }),
    60,
  )
  assert_eq(
    berlin.offset_at_utc({
      year: 2026,
      month: 3,
      day: 29,
      hour: 1,
      minute: 0,
      second: 0,
    }),
    120,
  )
  // Sydney DST wraps the year: January is DST (+11), July is not (+10).
  let sydney = zone("Australia/Sydney").unwrap()
  assert_eq(
    sydney.offset_at_utc({
      year: 2026,
      month: 1,
      day: 15,
      hour: 0,
      minute: 0,
      second: 0,
    }),
    660,
  )
  assert_eq(
    sydney.offset_at_utc({
      year: 2026,
      month: 7,
      day: 15,
      hour: 0,
      minute: 0,
      second: 0,
    }),
    600,
  )
  assert_eq(
    zone("Asia/Shanghai")
    .unwrap()
    .offset_at_utc({
      year: 2026,
      month: 7,
      day: 15,
      hour: 0,
      minute: 0,
      second: 0,
    }),
    480,
  )
  assert_true(zone("Mars/Olympus") is None)
}

///|
test "iterator, validate, @every" {
  let cron = parse("0 9 * * MON-FRI").unwrap()
  let it = cron.iter_from({
    year: 2026,
    month: 12,
    day: 24,
    hour: 12,
    minute: 0,
    second: 0,
  })
  assert_eq(it.next().unwrap().to_string(), "2026-12-25 09:00")
  assert_eq(it.take(2).length(), 2)
  assert_eq(validate("0 9 * * MON-FRI").unwrap(), "0 9 * * 1-5")
  match validate("0 24 * * *") {
    Err(e) => assert_eq(e, "field 2 (hour): value out of range 0-23: 24")
    Ok(_) => assert_true(false)
  }
  assert_eq(parse_duration("1h30m").unwrap(), 5400)
  assert_eq(parse_duration("2d").unwrap(), 172800)
  assert_true(parse_duration("10") is Err(_))
  assert_true(parse_duration("0s") is Err(_))
  let every = parse_every("@every 90m").unwrap()
  let anchor : DateTime = {
    year: 2026,
    month: 12,
    day: 24,
    hour: 0,
    minute: 0,
    second: 0,
  }
  assert_eq(
    every
    .next_after(anchor, {
      year: 2026,
      month: 12,
      day: 24,
      hour: 1,
      minute: 0,
      second: 0,
    })
    .to_string(),
    "2026-12-24 01:30",
  )
  assert_eq(
    every
    .next_after(anchor, {
      year: 2026,
      month: 12,
      day: 24,
      hour: 1,
      minute: 30,
      second: 0,
    })
    .to_string(),
    "2026-12-24 03:00",
  )
}

///|
test "properties: next/prev inverse and matches consistency" {
  let exprs = [
    "*/15 9-17 * * MON-FRI", "0 9 L * *", "30 4 1,15 * *", "0 0 29 2 *", "*/20 * * * * *",
    "0 9 * * MON#1", "0 12 15W * *", "0 0 * * FRIL", "0 9 1 * MON",
  ]
  let base : DateTime = {
    year: 2026,
    month: 12,
    day: 24,
    hour: 12,
    minute: 34,
    second: 56,
  }
  for expr in exprs {
    let cron = parse(expr).unwrap()
    let mut cur = base
    for _ in 0..<12 {
      let next = cron.next_after(cur).unwrap()
      assert_true(cron.matches(next))
      assert_true(next.epoch_seconds() > cur.epoch_seconds())
      // prev_before(next) is the fire time at or before cur, and
      // next_after of that returns next again.
      let prev = cron.prev_before(next).unwrap()
      assert_true(prev.epoch_seconds() <= cur.epoch_seconds())
      assert_eq(cron.next_after(prev).unwrap(), next)
      // Canonical form round-trips to an equivalent schedule.
      assert_true(cron.is_equivalent(parse(cron.to_expression()).unwrap()))
      cur = next
    }
  }
}

///|
test "properties: between/count/iterator agree" {
  let cron = parse("*/15 * * * *").unwrap()
  let start : DateTime = {
    year: 2026,
    month: 12,
    day: 24,
    hour: 0,
    minute: 0,
    second: 0,
  }
  let end : DateTime = {
    year: 2026,
    month: 12,
    day: 25,
    hour: 0,
    minute: 0,
    second: 0,
  }
  assert_eq(cron.between(start, end, 1000).length(), 96)
  assert_eq(cron.count_between(start, end, 1000), 96)
  assert_eq(cron.iter_from(start).take(96)[95], end)
  assert_eq(cron.next_n(start, 96)[95], end)
  assert_eq(cron.prev_n(end, 96)[95].to_string(), "2026-12-24 00:00")
}
