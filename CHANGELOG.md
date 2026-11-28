# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## 1.0.0

### Added

- Composite action that polls every host of `hosts` until a version is running everywhere, one of them ghosts it, or `timeout-seconds` runs out.
- Fail-fast classification distinct from "still rolling out": a ghosted version, an unauthorized token, and an app not monitored on a host each fail immediately rather than waiting out the full timeout.
- `host-statuses` output with the last known status of every host, and a job summary table via `$GITHUB_STEP_SUMMARY`.
- `timeout-seconds` and `poll-interval-seconds` inputs.
- Self-test suite (`.github/workflows/ci.yml`) against a fake Agent API fixture, covering the happy path, a ghosted host, a wrong token, an unmonitored app, a version that becomes running mid-poll, and a timeout.
