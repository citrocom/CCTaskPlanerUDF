# Changelog

All notable changes to this project are documented in this file. The format
is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the
project follows [Semantic Versioning](https://semver.org/).

## [1.0.1] – 2026-12-12

### Added
- `examples/` folder with eight commented example scripts (basic usage, trigger
  types, listing/inspecting tasks, start/stop/monitor, XML backup/restore, a
  self-scheduling script, error handling, old API via the compatibility layer)
  and a small shared helper `_ExampleCommon.au3`.

### Fixed
- `_CCTaskCreate` / `_CCTaskCreateEx`: `$iMonthOfYear` is now also applied to
  trigger type 5 (monthly by day of week, e.g. "first Monday"); previously the
  months were only used for trigger type 4.

## [1.0.0] – 2026-12-02

First release. Modern rewrite of the author's own earlier `taskplanerCOM` UDF
for the Windows Task Scheduler 2.0 COM interface.

### Added
- `CCTaskPlanerUDF.au3` – standalone, self-contained UDF.
- Local COM error handling per call – no external `comerrorhandler.au3` and
  no permanently active global error handler any more.
- Consistent return convention: success = `True`/value, errors via `@error`
  with meaningful constants (`$CCTASK_ERR_*`), COM HRESULT in `@extended`.
- Named constants for trigger types, states, logon types, run levels etc.
- Additional functions: `_CCTaskCreateEx` (folder as a separate parameter,
  creates the folder recursively if necessary), `_CCTaskSchedulerIsRunning`
  (actual service state via WMI), `_CCTaskGetInfo`, `_CCTaskListInfo`,
  `_CCTaskListNames` (array), `_CCTaskExportXml`, `_CCTaskImportXml`,
  `_CCTaskLastError` (text/HRESULT of the last COM error, for diagnostics).
- Optional recursive creation/deletion of task folders.
- Configurable timeout for `_CCTaskStop`.
- `taskplanerCOM.au3` – compatibility layer: identical signatures and return
  values of the old `_Task*` functions, internally based on `CCTaskPlanerUDF`.
- For `DISP_E_EXCEPTION` (0x80020009), `@extended` returns the actual error
  code of the COM server (e.g. 0x80070005 "access denied"); the error text
  contains the server's detailed description and plain-text hints.
- Times in `_CCTaskGetInfo`/`_CCTaskListInfo` formatted as
  `YYYY-MM-DD hh:mm:ss` (empty if there is no date, e.g. never run).
- Both test scripts with detailed console output (SciTE) instead of dialog
  boxes and self-elevation if rights are missing; the compatibility test
  additionally contains negative tests of the old return conventions.

### Fixed (compared to the old UDF)
- Platform check (`_TaskIsValidPlatfrom`): faulty AutoIt version/operator
  logic replaced by a clear OS check (`_CCTaskIsSupported`).
- `_TaskDelete` wrongly reported success if the target folder was missing;
  the new `_CCTaskDelete` correctly returns an error in this case.
