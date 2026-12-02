# CCTaskPlanerUDF

An AutoIt UDF for controlling the **Windows Task Scheduler** via the
Task Scheduler 2.0 COM interface (`Schedule.Service`). It lets you create,
delete, start, stop, enable/disable, query and list tasks and task folders,
and export/import task definitions as XML.

It is a modern rewrite of the original `taskplanerCOM` UDF. A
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

Modern rewrite by Markus Debus (CITRO Computer), based on the `taskplanerCOM`
UDF by allow2010 and prior work by Veronesi
([AutoIt forum thread](https://www.autoitscript.com/forum/topic/135994-taskplanner-udf/)).
