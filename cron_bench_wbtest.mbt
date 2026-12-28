///|
/// Performance benchmarks for the hot and pathological paths of the
/// library. Run with `moon bench`. These are regression checks, not
/// part of the public API: each case first asserts the expected
/// result once, then measures the same call so a future change that
/// makes a search path dramatically slower shows up in the numbers.
///
/// Cases covered:
/// - parsing a complex expression,
/// - `next_n` on high-frequency schedules (every second / weekday),
/// - far-future search: Feb 29 across the non-leap century year
///   2100 (2096 -> 2104, an ~8-year scan),
/// - impossible schedule `0 0 30 2 *`, which scans the full
///   ~10-year horizon before returning `None`,
/// - conflict detection that never collides (Monday vs Tuesday
///   over 10 years) and dense conflicts enumerated with a limit.
fn bench_dt(year : Int32, month : Int32, day : Int32) -> DateTime {
  { year, month, day, hour: 0, minute: 0, second: 0, }
}

///|
test "bench parse complex expression" (it : @bench.T) {
  let expr = "*/15 9-17 1,L,LW,15W JAN-MAR MON-FRI,FRIL"
  assert_true(parse(expr) is Ok(_))
  it.bench(fn() { it.keep(parse(expr)) })
}

///|
test "bench next_n every second, n=1000" (it : @bench.T) {
  let cron = parse("* * * * * *").unwrap()
  let start = bench_dt(2026, 12, 28)
  assert_eq(cron.next_n(start, 1000).length(), 1000)
  it.bench(fn() { it.keep(cron.next_n(start, 1000).length()) })
}

///|
test "bench next_n weekday 09:00, n=1000" (it : @bench.T) {
  let cron = parse("0 9 * * MON-FRI").unwrap()
  let start = bench_dt(2026, 12, 28)
  assert_eq(cron.next_n(start, 1000).length(), 1000)
  it.bench(fn() { it.keep(cron.next_n(start, 1000).length()) })
}

///|
test "bench next_after Feb 29 across century gap 2096->2104" (it : @bench.T) {
  let cron = parse("0 0 29 2 *").unwrap()
  let start = bench_dt(2096, 3, 1)
  assert_eq(cron.next_after(start).unwrap().to_string(), "2104-02-29 00:00")
  it.bench(fn() { it.keep(cron.next_after(start)) })
}

///|
test "bench next_after impossible Feb 30 scans full horizon" (it : @bench.T) {
  let cron = parse("0 0 30 2 *").unwrap()
  let start = bench_dt(2026, 1, 1)
  assert_true(cron.next_after(start) is None)
  it.bench(fn() { it.keep(cron.next_after(start)) })
}

///|
test "bench prev_before Feb 29 across century gap 2104->2096" (it : @bench.T) {
  let cron = parse("0 0 29 2 *").unwrap()
  let start = bench_dt(2104, 2, 28)
  assert_eq(cron.prev_before(start).unwrap().to_string(), "2096-02-29 00:00")
  it.bench(fn() { it.keep(cron.prev_before(start)) })
}

///|
test "bench first_conflict never collides, Mon vs Tue, 3650 days" (
  it : @bench.T,
) {
  let mon = parse("0 9 * * MON").unwrap()
  let tue = parse("0 9 * * TUE").unwrap()
  let start = bench_dt(2026, 12, 28)
  assert_true(mon.first_conflict(tue, start, 3650) is None)
  it.bench(fn() { it.keep(mon.first_conflict(tue, start, 3650)) })
}

///|
test "bench conflicts_between dense every-2-minutes, 1 day" (it : @bench.T) {
  let every_minute = parse("* * * * *").unwrap()
  let every_two = parse("*/2 * * * *").unwrap()
  let start = bench_dt(2026, 12, 28)
  let end = bench_dt(2026, 12, 29)
  assert_eq(
    every_minute.conflicts_between(every_two, start, end, 1000).length(),
    720,
  )
  it.bench(fn() {
    it.keep(
      every_minute.conflicts_between(every_two, start, end, 1000).length(),
    )
  })
}
