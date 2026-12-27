///|
/// Deterministic seeded fuzz tests: random expressions (legal and
/// illegal mixed) and random date/times must never crash, hang, or
/// break the round-trip / next-prev / matches invariants.

///|
struct FuzzRng {
  mut state : Int64
}

///|
fn FuzzRng::next(self : FuzzRng) -> Int64 {
  // SplitMix64
  self.state = self.state + 0x9E3779B97F4A7C15L
  let mut z = self.state
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9L
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBL
  z ^ (z >> 31)
}

///|
fn FuzzRng::below(self : FuzzRng, n : Int32) -> Int32 {
  let v = self.next() % n.to_int64()
  (if v < 0L { -v } else { v }).to_int()
}

///|
fn FuzzRng::pick(self : FuzzRng, xs : Array[String]) -> String {
  xs[self.below(xs.length())]
}

///|
fn fuzz_field(rng : FuzzRng, kind : Int32) -> String {
  // kind: 0 second/minute, 1 hour, 2 dom, 3 month, 4 dow
  let common = [
    "*", "?", "0", "1", "5", "*/2", "*/15", "1-5", "0-59", "2/7", "1,15,30", "59",
    "60", "99", "*/0", "5-1", "", "x", "1-", "-3", "1/2/3", "999999999", "*/999999",
    "0-0", "5,5,5",
  ]
  let dom = [
    "L", "L-0", "L-3", "L-30", "L-31", "LW", "1W", "15W", "31W", "32W", "0W", "L,L-3",
    "L-3,L-5", "15,L", "1W,15W", "W", "WL", "L/2",
  ]
  let dow = [
    "MON", "MON-FRI", "SUN", "0", "7", "8", "MON#1", "5#3", "MON#5", "MON#0", "MON#6",
    "FRIL", "5L", "7L", "L", "MON#1,MON#1", "MON#1,FRIL", "#1", "MON#",
  ]
  let month = ["JAN", "DEC", "JAN-JUN", "FEB", "13", "0", "JAN/3"]
  let hour = ["0", "9", "23", "24", "9-17", "*/6"]
  let roll = rng.below(10)
  if roll < 5 {
    rng.pick(common)
  } else if kind == 2 {
    rng.pick(dom)
  } else if kind == 4 {
    rng.pick(dow)
  } else if kind == 3 {
    rng.pick(month)
  } else if kind == 1 {
    rng.pick(hour)
  } else {
    rng.pick(common)
  }
}

///|
fn fuzz_expr(rng : FuzzRng) -> String {
  let roll = rng.below(20)
  if roll == 0 {
    return rng.pick([
      "@daily", "@hourly", "@weekly", "@monthly", "@yearly", "@midnight", "@reboot",
      "@every", "@every 1h", " @daily ",
    ])
  }
  let fields : Array[String] = []
  let count = if rng.below(4) == 0 { 6 } else { 5 }
  let mut i = 0
  while i < count {
    let kind = if count == 6 { if i == 0 { 0 } else { i - 1 } } else { i }
    // map position to kind: sec/min=0 hour=1 dom=2 month=3 dow=4
    let k = if kind == 0 {
      0
    } else if kind == 1 {
      1
    } else if kind == 2 {
      2
    } else if kind == 3 {
      3
    } else {
      4
    }
    fields.push(fuzz_field(rng, k))
    i = i + 1
  }
  // Occasionally corrupt the field count.
  let corrupt = rng.below(12)
  if corrupt == 0 {
    fields.push("*")
  } else if corrupt == 1 {
    fields.push("*")
    fields.push("*")
  } else if corrupt == 2 && fields.length() > 1 {
    fields.pop() |> ignore
  }
  join_strs(fields, " ")
}

///|
fn fuzz_dt(rng : FuzzRng) -> DateTime {
  {
    year: 1999 + rng.below(130),
    month: 1 + rng.below(12),
    day: 1 + rng.below(28),
    hour: rng.below(24),
    minute: rng.below(60),
    second: rng.below(60),
  }
}

///|
test "fuzz: random expressions never crash and round-trip" {
  let rng : FuzzRng = { state: 0x12345678L, }
  let mut parsed_ok = 0
  let mut i = 0
  while i < 20000 {
    let expr = fuzz_expr(rng)
    // validate must agree with parse and never crash.
    let v = validate(expr)
    match parse(expr) {
      Ok(cron) => {
        parsed_ok = parsed_ok + 1
        assert_eq(v, Ok(cron.to_expression()))
        // Canonical form reparses to an equivalent schedule.
        let reparsed = parse(cron.to_expression()).unwrap()
        assert_true(cron.is_equivalent(reparsed))
        assert_true(reparsed.is_equivalent(cron))
        // Canonicalization must not lose semantics: both schedules
        // agree on matches() across sampled instants.
        let mut s = 0
        while s < 24 {
          let probe = fuzz_dt(rng)
          assert_eq(cron.matches(probe), reparsed.matches(probe))
          s = s + 1
        }
        // Descriptions are never empty.
        assert_true(cron.describe().length() > 0)
        assert_true(cron.describe_zh().length() > 0)
      }
      Err(_) => assert_true(v is Err(_))
    }
    i = i + 1
  }
  // The generator must actually produce a healthy share of legal
  // expressions, otherwise this test proves little.
  assert_true(parsed_ok > 500)
}

///|
test "fuzz: raw random strings never crash the parser" {
  let rng : FuzzRng = { state: 0x0BAD5EEDL, }
  let alphabet = "@*/,-#LW?0123456789ABCEMNOSTU "
  let chars = alphabet.to_array()
  let mut i = 0
  while i < 20000 {
    let len = rng.below(32)
    let buf : Array[Char] = []
    let mut j = 0
    while j < len {
      buf.push(chars[rng.below(chars.length())])
      j = j + 1
    }
    let expr = String::from_array(buf)
    let _ = validate(expr)
    match parse(expr) {
      Ok(cron) => {
        let reparsed = parse(cron.to_expression()).unwrap()
        assert_true(cron.is_equivalent(reparsed))
      }
      Err(_) => ()
    }
    i = i + 1
  }
}

///|
test "fuzz: next/prev/matches consistency on random schedules" {
  let rng : FuzzRng = { state: 0xFEEDFACEL, }
  let mut checked = 0
  let mut i = 0
  while i < 4000 {
    let expr = fuzz_expr(rng)
    match parse(expr) {
      Ok(cron) => {
        let dt = fuzz_dt(rng)
        match cron.next_after(dt) {
          Some(next) => {
            assert_true(next.epoch_seconds() > dt.epoch_seconds())
            assert_true(cron.matches(next))
            // prev_before(next) is a fire time before next, and
            // next_after of that lands back on next.
            match cron.prev_before(next) {
              Some(prev) => {
                assert_true(prev.epoch_seconds() < next.epoch_seconds())
                assert_true(cron.matches(prev))
                assert_eq(cron.next_after(prev), Some(next))
              }
              None => ()
            }
          }
          None => ()
        }
        match cron.prev_before(dt) {
          Some(prev) => {
            assert_true(prev.epoch_seconds() < dt.epoch_seconds())
            assert_true(cron.matches(prev))
          }
          None => ()
        }
        // between/count/iter agree on a 40-day window.
        let end = dt.add_minutes(40 * 24 * 60)
        let window = cron.between(dt, end, 500)
        assert_eq(cron.count_between(dt, end, 500), window.length())
        for fire in window {
          assert_true(cron.matches(fire))
          assert_true(fire.epoch_seconds() > dt.epoch_seconds())
          assert_true(fire.epoch_seconds() <= end.epoch_seconds())
        }
        checked = checked + 1
      }
      Err(_) => ()
    }
    i = i + 1
  }
  assert_true(checked > 100)
}

///|
test "regression: final audit fixes" {
  // validate must not crash on wrong field counts (fuzz-found).
  assert_true(validate("* * * * * * *") is Err(_))
  assert_true(validate("* * * * * * * * *") is Err(_))
  assert_true(validate("* *") is Err(_))
  // Several L offsets combine instead of overwriting (fuzz-found).
  let both = parse("0 0 L,L-3 * *").unwrap()
  assert_eq(both.to_expression(), "0 0 L,L-3 * *")
  assert_true(
    both.matches({
      year: 2026,
      month: 1,
      day: 31,
      hour: 0,
      minute: 0,
      second: 0,
    }),
  )
  assert_true(
    both.matches({
      year: 2026,
      month: 1,
      day: 28,
      hour: 0,
      minute: 0,
      second: 0,
    }),
  )
  assert_eq(parse("0 0 L-3,L * *").unwrap().to_expression(), "0 0 L,L-3 * *")
  assert_eq(parse("0 0 L,L * *").unwrap().to_expression(), "0 0 L * *")
  // Full-but-restricted field canonicalizes to * when the other
  // day field is unrestricted, and stays */1 under OR semantics.
  assert_true(
    parse("0 0 */1 * *").unwrap().is_equivalent(parse("0 0 * * *").unwrap()),
  )
  assert_eq(parse("0 0 */1 * MON").unwrap().to_expression(), "0 0 */1 * 1")
  // weekday stays in 0-6 before the epoch and for negative years.
  assert_eq(weekday(1970, 1, 1), 4)
  assert_eq(weekday(1, 1, 1), 1)
  assert_eq(weekday(0, 1, 1), 6)
  let neg = weekday(-100, 3, 1)
  assert_true(neg >= 0 && neg <= 6)
  // Directly constructed degenerate values must not crash.
  let zero_every : Every = { interval_seconds: 0, }
  let dt0 : DateTime = {
    year: 2026,
    month: 1,
    day: 1,
    hour: 0,
    minute: 0,
    second: 0,
  }
  assert_eq(zero_every.next_after(dt0, dt0), dt0.add_seconds(1))
}

///|
test "regression: describe full day field under OR semantics" {
  assert_eq(parse("0 0 */1 * MON").unwrap().describe(), "Every day at 00:00")
  assert_eq(parse("0 0 */1 * MON").unwrap().describe_zh(), "每天 00:00")
  assert_eq(parse("0 0 1 * */1").unwrap().describe(), "Every day at 00:00")
}
