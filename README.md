# CCTaskPlanerUDF

An AutoIt UDF for controlling the **Windows Task Scheduler** via the
Task Scheduler 2.0 COM interface (`Schedule.Service`). It lets you create,
delete, start, stop, enable/disable, query and list tasks and task folders,
and export/import task definitions as XML.

It is a modern rewrite of the author's own earlier `taskplanerCOM` UDF. A
**compatibility layer** (`taskplanerCOM.au3`) is included that provides the
old function names unchanged – existing scripts keep working without changes.

## Requirements

- Windows Vista / Server 2008 or newer (Task Scheduler 2.0).
- AutoIt 3.3.14.5 or newer recommended (tested with 3.3.18.0).
- No external dependencies – the UDF has its own COM error handling (the
  previously required `comerrorhandler.au3` is no longer needed).

## Files

| File | Purpose |
|------|---------|
| `CCTaskPlanerUDF.au3` | The actual, modern UDF. Use this for new code. |
| `taskplanerCOM.au3` | Compatibility layer with the old `_Task*` functions. |
| `CCTaskPlanerUDF_test.au3` | Test script for the new UDF (output in the SciTE console). |
| `taskplanerCOMtest.au3` | Test script for the compatibility layer (old API, output in the SciTE console). |
| `examples/` | Example scripts demonstrating the UDF (see [Examples](#examples)). |

## Including the UDF

New code:

```autoit
#include "CCTaskPlanerUDF.au3"
```

Existing code (unchanged) – the old include line is sufficient, it pulls in
the new UDF internally:

```autoit
#include "taskplanerCOM.au3"
```

## Quick start

```autoit
#RequireAdmin ; creating tasks may require administrator rights (see notes)
#include "CCTaskPlanerUDF.au3"

If Not _CCTaskIsSupported() Then Exit MsgBox(16, "Error", "Unsupported operating system")

; create a folder (recursively)
_CCTaskFolderCreate("CITRO\Maintenance")

; create a task with the folder as a separate parameter (convenience variant)
; -> daily (trigger 2) from 08:00, start Notepad
_CCTaskCreateEx("CITRO\Maintenance", "Demo", "Example task", _
        $CCTASK_TRIGGER_DAILY, "2027-01-01T08:00:00", "", _
        0, 0, 0, 0, 1, "", False, _
        $CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", _
        '"' & @SystemDir & '\notepad.exe"')

If @error Then
    MsgBox(16, "Error", "Creating the task failed, @error = " & @error & @CRLF & _CCTaskLastError())
Else
    MsgBox(64, "OK", "Task created")
EndIf
```

## Examples

The [`examples`](examples) folder contains commented example scripts. Open them in
SciTE and press F5 – all output goes to the console. Examples that create tasks clean
up after themselves and restart themselves elevated if necessary (see notes).

| Script | Shows |
|--------|-------|
| [`Example_01_BasicTask.au3`](examples/Example_01_BasicTask.au3) | The basics: create a folder and a daily task, read its details, delete everything |
| [`Example_02_TriggerTypes.au3`](examples/Example_02_TriggerTypes.au3) | All common trigger types incl. bit masks (days of week/month, months, weeks), "last day of month", "first Monday", repetition every 15 minutes, logon trigger |
| [`Example_03_ListAndInspect.au3`](examples/Example_03_ListAndInspect.au3) | List existing tasks of a folder as a table, task details and XML definition (read only, no admin rights) |
| [`Example_04_StartStopMonitor.au3`](examples/Example_04_StartStopMonitor.au3) | Start a task on demand, wait until it runs, stop it with a timeout, evaluate the last result, disable/enable |
| [`Example_05_BackupRestoreXml.au3`](examples/Example_05_BackupRestoreXml.au3) | Back up all tasks of a folder as XML files and restore them into another folder |
| [`Example_06_SelfScheduling.au3`](examples/Example_06_SelfScheduling.au3) | A script that registers itself as a logon task (`/install`, `/runnow`, `/status`, `/uninstall`) – compiled and uncompiled |
| [`Example_07_ErrorHandling.au3`](examples/Example_07_ErrorHandling.au3) | Error handling: `@error` constants, HRESULT in `@extended`, `_CCTaskLastError()`, "access denied" without elevation |
| [`Example_08_OldApiCompat.au3`](examples/Example_08_OldApiCompat.au3) | Using the old `_Task*` API via the compatibility layer and mixing it with the new functions |

`_ExampleCommon.au3` is a small helper used by the examples (console output and
self-elevation without losing the SciTE console output) – it is not part of the UDF.

## Function overview (new API)

| Function | Description |
|----------|-------------|
| `_CCTaskIsSupported()` | Checks whether the OS supports Task Scheduler 2.0 |
| `_CCTaskSchedulerAutostart()` | Is the service start type "Automatic"? |
| `_CCTaskSchedulerIsRunning()` | Is the service currently running? (WMI) |
| `_CCTaskFolderCreate($sFolder [, $bRecursive=True])` | Create a task folder |
| `_CCTaskFolderDelete($sFolder [, $bRecursive=False])` | Delete a task folder |
| `_CCTaskFolderExists($sFolder)` | Does the folder exist? |
| `_CCTaskCreate(...)` | Create a task (path as part of the name) |
| `_CCTaskCreateEx($sFolder, $sTaskName, ...)` | Create a task (separate folder, created if necessary) |
| `_CCTaskDelete($sTaskName [, $sFolder])` | Delete a task |
| `_CCTaskExists($sTaskName [, $sFolder])` | Does the task exist? |
| `_CCTaskStart($sTaskName [, $sFolder [, $vParams]])` | Start a task |
| `_CCTaskStop($sTaskName [, $sFolder [, $iTimeoutMs [, $iPollMs]]])` | Stop a task |
| `_CCTaskIsRunning($sTaskName [, $sFolder])` | Is the task running? |
| `_CCTaskEnable` / `_CCTaskDisable($sTaskName [, $sFolder])` | Enable / disable |
| `_CCTaskIsEnabled($sTaskName [, $sFolder])` | Enabled state |
| `_CCTaskListNames([$sFolder [, $bHidden]])` | Task names as an array |
| `_CCTaskListInfo([$sFolder [, $bHidden]])` | Tasks with state/details (2D array, times as `YYYY-MM-DD hh:mm:ss`) |
| `_CCTaskGetInfo($sTaskName [, $sFolder])` | Details of a task (times as `YYYY-MM-DD hh:mm:ss`, empty = never) |
| `_CCTaskExportXml($sTaskName [, $sFolder [, $sFile]])` | Export the XML definition |
| `_CCTaskImportXml($sTaskName, $sXmlOrFile [, $sFolder, ...])` | Register a task from XML |
| `_CCTaskLastError()` | Text/HRESULT of the last COM error (diagnostics) |

The parameters of `_CCTaskCreate` (trigger types, day/month bit masks, logon
types etc.) are documented in detail in the function header in
`CCTaskPlanerUDF.au3`.

## Return values / error handling

Functions of the new API return `True` or a meaningful value on success and
set `@error` to one of these constants on failure:

| Constant | Meaning |
|----------|---------|
| `$CCTASK_ERR_PARAM` (1) | Invalid parameter |
| `$CCTASK_ERR_UNSUPPORTED` (2) | Operating system not supported |
| `$CCTASK_ERR_CONNECT` (3) | Connecting to the service failed |
| `$CCTASK_ERR_FOLDER` (4) | Folder not found |
| `$CCTASK_ERR_TASK` (5) | Task not found |
| `$CCTASK_ERR_COM` (6) | Other COM error (HRESULT in `@extended`) |
| `$CCTASK_ERR_TIMEOUT` (7) | Timeout (e.g. while stopping) |
| `$CCTASK_ERR_REGISTRY` (8) | Registry access failed |

For pure "exists?" queries (`_CCTaskExists`, `_CCTaskFolderExists`),
"does not exist" is not an error – the return value is `False` with
`@error` = 0.

For COM errors, `@extended` contains the actual error code of the COM server
(e.g. `0x80070005` = access denied) and `_CCTaskLastError()` returns the
error text, including plain-text hints for common codes.

## Migrating from the old UDF

The compatibility layer `taskplanerCOM.au3` maps the old `_Task*` functions
with identical signatures and return values (1/0 or `@error`). Usually it is
enough to replace the old `taskplanerCOM.au3` with the two new files.

A few edge cases deliberately behave more correctly than before:

- `_TaskDelete` returns an error if the target folder does not exist
  (previously it wrongly reported success).

## Notes

- **Administrator rights:** Depending on the system, processes without an
  elevated token are not allowed to create or change tasks at all – not even
  Windows' own `schtasks.exe` (tested: Windows 11 build 26200). Creating,
  querying and deleting folders works without elevation. Such a failure
  returns `@error = $CCTASK_ERR_COM` and `@extended = 0x80070005`
  (E_ACCESSDENIED); `_CCTaskLastError()` contains a plain-text hint.
  Remedy: run the main program as administrator (`#RequireAdmin` or
  `#AutoIt3Wrapper_Res_requestedExecutionLevel=requireAdministrator`).
- Actions with elevated rights (`RunLevel = 1`, *boot*/*logon* triggers)
  always require administrator rights.
- Version directives (`Res_FileVersion` etc.) belong in the compiled main
  program, not in the UDF.
- Both test scripts write all results to the SciTE console (F5, no dialog
  boxes) and restart themselves elevated if rights are missing – the output
  of the elevated run still appears in the console. Exit code 0 = all tests
  passed.

## License

GPL-3.0-or-later with an additional term under section 7(b) (attribution of
the author). See [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE).

## Credits

Markus Debus (CITRO Computer). CCTaskPlanerUDF is the successor of the author's own
earlier `taskplanerCOM` UDF, published in the AutoIt forum under the user name allow2010
([AutoIt forum thread](https://www.autoitscript.com/forum/topic/135994-taskplanner-udf/)).
The original UDF in turn built on prior work by Veronesi.
