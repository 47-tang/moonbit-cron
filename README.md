# moonbit-cron

A cron expression parser and next-run calculator written in MoonBit.

Parse a standard 5-field cron expression, test whether a schedule fires at a
given minute, and compute upcoming fire times — with correct handling of
month lengths, leap years, and the standard day-of-month / day-of-week
"OR" rule.

## Features

- 5 fields: `minute hour day-of-month month day-of-week`
- `*` and `?` wildcards, lists (`1,15`), ranges (`9-17`), steps (`*/15`,
  `1-30/2`, `2/20`)
- Month and weekday names (`JAN`–`DEC`, `SUN`–`SAT`), case-insensitive
- Sunday as both `0` and `7`
- Aliases: `@yearly`, `@annually`, `@monthly`, `@weekly`, `@daily`,
  `@midnight`, `@hourly`
- Validation with descriptive errors (out-of-range values, bad steps, …)
- `next_after` / `next_n` search up to ~5 years; impossible schedules such
  as `0 0 30 2 *` return `None` instead of looping forever

## Usage

```moonbit
let cron = @moonbit-cron.parse("0 9 * * MON-FRI").unwrap()

let start : @moonbit-cron.DateTime = {
  year: 2026, month: 12, day: 24, hour: 12, minute: 0,
}

for run in cron.next_n(start, 5) {
  println(run.to_string()) // 2026-12-25 09:00, 2026-12-28 09:00, ...
}

let fires = cron.matches({
  year: 2026, month: 12, day: 28, hour: 9, minute: 0,
}) // true (Monday)
```

## Semantics

When both day-of-month and day-of-week are restricted, standard cron
semantics apply: a day matches if **either** field matches. For example
`0 9 1 * MON` fires at 09:00 on the 1st of every month **and** on every
Monday.

Times are minute-resolution and timezone-naive; the caller decides which
timezone the `DateTime` values represent.

## Run the demo

```sh
moon run cmd/main
```

## Test

```sh
moon test
```

## License

MIT
