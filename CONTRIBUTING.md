# Contributing

Thanks for your interest in moonbit-cron.

## Development

You need the MoonBit toolchain (moonc >= 1.0.0-rc3):

```sh
moon check   # type-check
moon build   # build
moon test    # run the test suite
moon run cmd/main   # run the demo
```

## Guidelines

- Every new feature or bug fix needs a test in `cron_wbtest.mbt`.
  Prefer property-style tests (next/prev inverse, canonical
  round-trip) over single examples where possible.
- Keep the public API documented with `///` comments; note edge
  cases (DST gaps, impossible schedules) explicitly.
- Run `moon fmt` before committing.
- Update `CHANGELOG.md` under an "Unreleased" heading.
- Cron semantics follow Vixie/Quartz conventions; if a change
  alters semantics, say so in the commit message and README.
