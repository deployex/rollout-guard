# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Unreleased

### Changed

- The token is no longer an argument of the scripts or of `curl`, where every process of the runner could read it. The scripts read it from the environment, and `curl` gets the header on its standard input.
- `timeout-seconds` defaults to `900`, not `600`. DeployEx ghosts a version after `deploy_rollback_timeout_ms`, 600 seconds by default, so the two ran out together and a bad version was reported as `timed-out`.
- `timeout-seconds`, `poll-interval-seconds` and `max-unreachable-polls` that are not a non-negative integer fail at once with a clear error.

### Added

- `max-unreachable-polls` input, and the `unreachable` result: a host that gives no HTTP response that many polls in a row fails the job without waiting for the timeout. `0`, the default, keeps waiting as before.

## 1.0.0

### Added

- Composite action that polls every host of `hosts` until a version is running everywhere, one of them ghosts it, or `timeout-seconds` runs out.
- Fail-fast classification distinct from "still rolling out": a ghosted version, an unauthorized token, and an app not monitored on a host each fail immediately rather than waiting out the full timeout.
- `host-statuses` output with the last known status of every host, and a job summary table via `$GITHUB_STEP_SUMMARY`.
- `timeout-seconds` and `poll-interval-seconds` inputs.
- Self-test suite (`.github/workflows/ci.yml`) against a fake Agent API fixture, covering the happy path, a ghosted host, a wrong token, an unmonitored app, a version that becomes running mid-poll, and a timeout.
