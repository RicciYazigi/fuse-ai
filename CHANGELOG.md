# Changelog

All notable changes to this project are documented here.
Format loosely follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

### Added
- `docs/RELATED_WORK.md` — honest positioning against 2026 literature on temporal
  risk accumulation, with known limits and the corrected EU AI Act timeline.
- `docs/EVIDENCE.md` and `docs/ANEXO_DEGENERACION_LLAMAGUARD.md` — the empirical
  evidence now lives **inside** the repository. Previously the README linked to
  files outside it, so every evidence link 404'd for anyone who visited.
- CI (GitHub Actions) on Python 3.10 / 3.11 / 3.12: tests, a **seal
  reproducibility gate** (two runs of the same stream must produce the same
  SHA-256, otherwise the flight recorder's core promise is false), and a
  line-ending gate.
- `.gitattributes` enforcing LF. A CRLF changes the SHA-256 of a sealed artefact
  without changing its content — for a library that emits hashes, line endings are
  part of the contract.
- `.gitignore` — `__pycache__/` and `*.egg-info/` were being tracked.

### Fixed
- **README claimed the package was on PyPI. It is not.** Corrected to state the
  actual install path. (Verified 2026-07-30: no `fuse-ai` project on PyPI.)
- Two broken evidence links in the README.

## [0.1.0] — 2026-07-29

### Added
- Initial Apache-2.0 release: `statistics` (I²t / CUSUM / EWMA, strictly online),
  `calibration` (`QuantileNormalizer`, `calibrate_threshold`,
  `select_best_statistic`), `fuse` (multi-path manager), `recorder` (SHA-256
  sealed flight recorder).
