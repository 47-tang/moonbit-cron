# Changelog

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
