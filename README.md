# moonbit-cron

[![CI](https://github.com/47-tang/moonbit-cron/actions/workflows/ci.yml/badge.svg)](https://github.com/47-tang/moonbit-cron/actions/workflows/ci.yml)
[![MoonCakes](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fmooncakes.io%2Fapi%2Fv0%2Fmanifest%2F47-tang%2Fmoonbit-cron&query=%24.latest_version&label=mooncakes&color=blue)](https://mooncakes.io/docs/47-tang/moonbit-cron)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![MoonBit](https://img.shields.io/badge/MoonBit-moonc%20%3E%3D%201.0.0--rc3-orange.svg)](https://www.moonbitlang.com)

A cron expression parser and next-run calculator written in MoonBit.

Parse a standard 5-field (or extended 6-field, with seconds) cron
expression, test whether a schedule fires at a given time, compute
upcoming fire times, describe the schedule in plain English or Chinese,
and detect collisions between two schedules — with correct handling of
month lengths, leap years, and the standard day-of-month / day-of-week
"OR" rule.

## Features

- 5 fields: `minute hour day-of-month month day-of-week`
- 6 fields with seconds: `second minute hour day-of-month month
  day-of-week` (a 5-field schedule fires at second 0)
- `*` and `?` wildcards, lists (`1,15`), ranges (`9-17`), steps (`*/15`,
  `1-30/2`, `2/20`)
- Month and weekday names (`JAN`–`DEC`, `SUN`–`SAT`), case-insensitive
- Sunday as both `0` and `7`
- Aliases: `@yearly`, `@annually`, `@monthly`, `@weekly`, `@daily`,
  `@midnight`, `@hourly`
- Validation with descriptive errors (out-of-range values, bad steps, …)
- `next_after` / `next_n` search up to ~10 years (covers the 8-year
  Feb-29 gap across non-leap century years); impossible schedules such
  as `0 0 30 2 *` return `None` instead of looping forever
- `between(start, end, limit)` enumerates fire times in a window
- Fixed UTC offset support: `matches_in_offset`, `next_after_in_offset`,
  `next_n_in_offset` (for example offset `480` = UTC+08:00)
- Named time zones with daylight saving: `zone("America/New_York")`,
  `zone("Europe/Berlin")`, `zone("Australia/Sydney")`,
  `zone("Asia/Shanghai")` and more, with `next_after_in_zone` /
  `matches_in_zone`. US, EU and southern-hemisphere DST rules are
  built in (no full tz database; historical rule changes are not
  modelled). Spring-forward gap times never fire that day;
  fall-back overlap times fire at their first occurrence
- Human-readable descriptions: `describe()` in English
  (`"Every weekday at 09:00"`) and `describe_zh()` in Chinese
  (`"工作日 09:00"`)
- Conflict detection: `first_conflict`, `conflicts_with` and
  `conflicts_between` find times at which two schedules fire together
- Quartz-style day specials: `L` (last day of month), `L-3`, `LW`
  (last weekday), `15W` (nearest weekday to the 15th), `MON#1`
  (first Monday), `FRIL` (last Friday)
- Reverse lookup: `prev_before` / `prev_n` find previous fire
  times ("when did this job last run?"), and `count_between`
  counts fires in a window
- Canonical form: `to_expression()` normalizes aliases and names
  (`@daily` -> `0 0 * * *`), and `is_equivalent` compares two
  schedules by canonical form
- Deterministic jitter: `next_after_jittered(dt, seed, seconds)`
  spreads start times across a fleet without coordination
- Lazy iterator: `cron.iter_from(dt)` yields fire times one at a
  time (`next()` / `take(n)`) without materializing a list
- `validate(expr)` reports the offending field and position and
  returns the canonical expression on success
- Go-style interval schedules: `parse_every("@every 1h30m")` with
  `parse_duration` (`90s`, `15m`, `2d`)

## Usage

```moonbit
let cron = @moonbit-cron.parse("0 9 * * MON-FRI").unwrap()
println(cron.describe())    // Every weekday at 09:00
println(cron.describe_zh()) // 工作日 09:00

let start : @moonbit-cron.DateTime = {
  year: 2026, month: 12, day: 24, hour: 12, minute: 0, second: 0,
}

for run in cron.next_n(start, 5) {
  println(run.to_string()) // 2026-12-25 09:00, 2026-12-28 09:00, ...
}

// With seconds:
let every20 = @moonbit-cron.parse("*/20 * * * * *").unwrap()
println(every20.describe()) // Every 20 seconds

// A 09:00 schedule in UTC+08:00 fires at 01:00 UTC:
let next_utc = cron.next_after_in_offset(start, 480)

// Do two schedules ever collide?
let daily = @moonbit-cron.parse("0 9 * * *").unwrap()
let collides = cron.conflicts_with(daily, start, 7) // true

// Quartz-style specials: last day of the month, first Monday.
let payday = @moonbit-cron.parse("0 9 L * *").unwrap()
println(payday.describe_zh()) // 每月最后一天 09:00
let standup = @moonbit-cron.parse("0 9 * * MON#1").unwrap()

// When did it last run? Canonical form and equivalence.
let last = cron.prev_before(start)
println(cron.to_expression()) // 0 9 * * 1-5
let same = cron.is_equivalent(@moonbit-cron.parse("0 9 * * 1-5").unwrap())

// Spread a fleet's start times over 5 minutes, deterministically.
let jittered = cron.next_after_jittered(start, "host-a", 300)

// Named time zone with DST: weekday 09:00 in New York, in UTC.
let ny = @moonbit-cron.zone("America/New_York").unwrap()
let next_ny = cron.next_after_in_zone(start, ny)

// Lazy iteration and validation.
let iter = cron.iter_from(start)
let upcoming = iter.take(3)
let canonical = @moonbit-cron.validate("0 9 * * MON-FRI") // Ok("0 9 * * 1-5")

// Interval schedule: every 90 minutes from an anchor.
let every = @moonbit-cron.parse_every("@every 90m").unwrap()
let next_tick = every.next_after(start, start)
```

## Install

Requires the MoonBit toolchain with moonc >= 1.0.0-rc3.

Published on [mooncakes.io](https://mooncakes.io/docs/47-tang/moonbit-cron).
Add it to your project with:

```sh
moon add 47-tang/moonbit-cron
```

and import the package in your `moon.pkg`:

```
import {
  "47-tang/moonbit-cron",
}
```

## API overview

| Area | Functions |
| --- | --- |
| Parse / validate | `parse`, `validate`, `parse_every`, `parse_duration` |
| Fire times | `Cron::matches`, `next_after`, `next_n`, `prev_before`, `prev_n`, `between`, `count_between`, `iter_from` |
| Time zones | `zone`, `fixed_zone`, `Zone::offset_at_utc`, `Zone::to_local`, `Cron::matches_in_zone`, `next_after_in_zone`, `next_n_in_zone`, `matches_in_offset`, `next_after_in_offset`, `next_n_in_offset` |
| Describe | `Cron::describe`, `Cron::describe_zh` |
| Conflicts | `Cron::first_conflict`, `conflicts_with`, `conflicts_between` |
| Canonical form | `Cron::to_expression`, `Cron::is_equivalent` |
| Jitter | `jitter_offset`, `Cron::next_after_jittered` |
| Date/time | `DateTime::is_valid`, `epoch_seconds`, `add_seconds`, `add_minutes`, `to_string`, `to_string_seconds`, `weekday`, `days_in_month`, `is_leap_year` |

Built-in zones: `UTC`, `Asia/Shanghai`, `Asia/Tokyo`,
`Asia/Kolkata`, `America/New_York`, `America/Chicago`,
`America/Denver`, `America/Los_Angeles`, `Europe/London`,
`Europe/Berlin`, `Europe/Paris`, `Australia/Sydney`.

## Examples

Runnable programs live in `examples/`:

```sh
moon run examples/basic      # parse, describe, next/previous runs
moon run examples/timezone   # weekday 09:00 in New York across DST
moon run examples/conflicts  # collision detection, canonical form
moon run cmd/main            # full demo
```

## Semantics

When both day-of-month and day-of-week are restricted, standard cron
semantics apply: a day matches if **either** field matches. For example
`0 9 1 * MON` fires at 09:00 on the 1st of every month **and** on every
Monday.

Plain `matches` / `next_after` are timezone-naive: the caller decides
which timezone the `DateTime` values represent. The `*_in_offset`
variants take UTC times plus a fixed offset in minutes and handle the
conversion (including date rollover) for you.

## Test

```sh
moon check
moon build
moon test
```

69 tests cover parsing, boundaries (leap and century years, DST
gaps and overlaps), invalid input, consistency properties and a
deterministic seeded fuzz suite (44,000 random expressions).

## Benchmarks

```sh
moon bench --release
```

`cron_bench_wbtest.mbt` measures the hot and pathological paths as
a performance-regression check; each case asserts its expected
result once before timing. Mean times measured locally on
2026-12-28 (absolute numbers are machine-dependent):

| Case | Mean |
| --- | --- |
| Parse a complex expression (`*/15 9-17 1,L,LW,15W JAN-MAR MON-FRI,FRIL`) | 42 µs |
| `next_n` every second, n=1000 | 251 µs |
| `next_n` weekday 09:00, n=1000 | 385 µs |
| `next_after` Feb 29 across the 2096→2104 century gap | 185 µs |
| `next_after` impossible `0 0 30 2 *` (full ~10-year horizon) | 156 µs |
| `prev_before` Feb 29 across the 2104→2096 century gap | 165 µs |
| `first_conflict` never collides (Mon vs Tue, 3650 days) | 827 µs |
| `conflicts_between` dense every-2-minutes, 1 day (720 hits) | 711 µs |

Even the worst cases — an impossible schedule scanning the whole
search horizon, and a decade of conflict checks that never
collide — finish in under a millisecond.

## Continuous integration

GitHub Actions runs on every push to `main` and on pull
requests (`.github/workflows/ci.yml`): it installs the MoonBit
toolchain, then runs `moon check`, `moon build`, `moon test`
and the demo (`moon run cmd/main`).

## License

MIT
