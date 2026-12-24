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
