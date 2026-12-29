# Changelog

All notable changes to Passive Dogs are documented in this file.

Passive Dogs was created by **Whracing**.

> **AI disclosure:** Passive Dogs is AI-made. Its code and
> documentation were generated with AI assistance, under human
> direction by Whracing.

## [0.1.2-beta] - 2026-12-29

Passed its offline tests. Confirmed in the game with a guard dog
and gang dogs: they can't be killed and don't attack. The walk for
calm dogs is not confirmed in the game yet.

### Added

- Calm dogs that stay put now walk around their own spot, except
  dogs the game marks as mission dogs. Switch it off with `roam = 0`,
  or use `roam = 2` for all dogs.

### Changed

- **F12** shows one small message from the game itself instead of
  stacked bars.
- Attacks are cancelled at most once every 2 seconds per dog.

### Fixed

- The short stutter when **F12** switches the mod on is gone.

## [0.1.1] - 2026-12-29

Not released. Tried in the game with one guard dog: it could not be
killed and never attacked.

### Fixed

- `config.ini` is now read.
- Switching the mod off puts the dog's old behaviour back.
- A failed check no longer counts as an attack, and errors are
  written to the log.

## [0.1.0] - 2026-12-29

First version. Not released.
