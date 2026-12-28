# Changelog

## Unreleased

### Added
- Benchmarks (`cron_bench_wbtest.mbt`, run with
  `moon bench --release`) covering high-frequency `next_n`,
  far-future Feb-29 search across the non-leap century year,
  the impossible-schedule full-horizon scan, and conflict
  detection (never-colliding and dense). All measured cases
  finish in under a millisecond locally; see the README
  Benchmarks section. Test/documentation only — no library
  behavior change, so the published v0.4.2 is unaffected.

## 0.4.2 — 2026-12-27

Final audit round: seeded fuzz tests (44,000 random expressions,
legal and illegal mixed) plus timezone verification against the
IANA database (100,320 offset samples, 0 mismatches) found and
fixed:

### Fixed
- `validate()` crashed with an index-out-of-bounds panic on
  expressions with 7+ fields; it now returns the parse error.
- Combined `L` offsets overwrote each other (`L,L-3` silently
  dropped the month-end day). `Cron.dom_last_offset : Int32` is
  now `Cron.dom_last_offsets : Array[Int32]` (breaking struct
  field change) and all offsets apply.
- `weekday()` returned negative values for year 0 and earlier;
  it now always returns 0-6 for valid months.
- Canonical form keeps a full-but-restricted day field as `*/1`
  only when OR semantics require it, so `0 0 */1 * *` is
  equivalent to `0 0 * * *`.
- `describe()` / `describe_zh()` listed all 31 days for a full
  day-of-month under OR semantics; they now say "every day".
- Degenerate directly-constructed values (`Every` with a
  non-positive interval, `Cron` with empty time fields) no
  longer crash.

### Added
- `fuzz_wbtest.mbt`: deterministic seeded fuzz suite (parser
  round-trip, raw-string robustness, next/prev/matches
  consistency). 69 tests total.
- `examples/` with three runnable programs: basic scheduling,
  named time zones across a DST transition, conflict detection.

## 0.4.1 — 2026-12-27

Exhaustive test audit (64 tests, up from 35) found and fixed:

### Fixed
- `next_after_in_zone` returned `None` for a daily schedule whose
  next wall time fell in the spring-forward DST gap when queried
  more than ~8 hours ahead; it now jumps past the gap and resumes
  the next matching day.
- Fall-back overlap wall times fired twice (both occurrences);
  they now fire only at the first (DST) occurrence, as documented.
- `Every::next_after` returned `dt` itself when `dt` was exactly a
  fire time before the anchor; the result is always strictly after.
- `parse_duration` overflowed 32-bit arithmetic (`100000d` parsed
  as ~50 million seconds); oversized durations now error.
- `add_minutes` / `Every::next_after` overflowed for large spans;
  both now use 64-bit arithmetic.
- `first_conflict` overflowed its deadline for windows over
  ~24,855 days, wrongly reporting no conflict.
- `next_after` / `prev_before` accepted impossible input dates
  (e.g. Feb 30) and could return them; they now return `None`.
- `describe()` omitted the day-of-week condition when both day
  fields were restricted (general fallback) or when `#` specials
  were present; `describe_zh()` now notes the OR condition, and
  full day fields describe as "every day" instead of listing all
  31 days.
- Canonical form de-duplicates repeated `#`/`L` specials.

## 0.4.0 — 2026-12-27

### Added
- Named time zones with daylight-saving rules (`zone`,
  `Zone::offset_at_utc`, `Cron::next_after_in_zone`,
  `Cron::matches_in_zone`): US, EU and southern-hemisphere rules,
  built-in names for common zones.
- Lazy fire-time iterator (`Cron::iter_from`, `CronIter::next/take`).
- `validate(expr)` with field-positioned errors; returns the
  canonical expression on success.
- Go-style interval schedules: `parse_every("@every 1h30m")`,
  `parse_duration`, `Every::next_after`.
- `DateTime::is_valid`.

### Fixed
- Integer overflow in number parsing wrapped silently
  (`4294967301` parsed as minute 5); oversized numbers now error.
- Canonical form lost dom/dow OR semantics for restricted-but-full
  fields (`0 0 */1 * MON` became Mondays-only); it now stays `*/1`.
- `describe()` rendered an empty day list for L/W/# schedules when
  both day fields were restricted or in the general fallback.
- `next_after`/`prev_before` search horizon raised from ~5 to ~10
  years so Feb 29 across a non-leap century year (2096 → 2104)
  is found.
- `parse` trims surrounding whitespace (`"  @daily  "` works).
- `matches()` rejects impossible dates; `weekday()` returns -1
  for an invalid month instead of crashing.

## 0.3.0 — 2026-12-27

- Quartz-style L/W/# day specials, reverse lookup
  (`prev_before`/`prev_n`), `count_between`, canonical form and
  equivalence, deterministic jitter.

## 0.2.0 — 2026-12-24

- Seconds field, fixed UTC offsets, English/Chinese descriptions,
  conflict detection, window enumeration.

## 0.1.0 — 2026-12-24

- Initial release: 5-field parsing, `matches`, `next_after`/`next_n`.
