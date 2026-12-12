; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Example 8 - existing scripts with the old taskplanerCOM API
; -----------------------------------------------------------
; Scripts written for the old taskplanerCOM UDF keep working unchanged: they include
; taskplanerCOM.au3 (the compatibility layer), which uses CCTaskPlanerUDF internally.
; The old functions keep their old return conventions (1/0, 1/2/0, "Error found" ...).
;
; Because the compatibility layer includes CCTaskPlanerUDF.au3, old and new functions can
; be mixed - handy for migrating a script step by step (see the end of this example).
; Run in SciTE with F5 - all output goes to the console.

#include "..\taskplanerCOM.au3" ; old include - provides _Task* AND _CCTask* functions
#include "_ExampleCommon.au3"

_Example_RequireAdmin()

Global Const $sFolder = "CCTaskPlanerExamples"
Global Const $sTask = "Example08_OldApi"

_Out("> Example 8 - old API via the compatibility layer (taskplanerCOM " & $taskplanerudfcom_version & _
		", CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")")

; old style: functions return 1 on success, 0 on failure
_Out("   _TaskFolderCreate:  " & _TaskFolderCreate($sFolder))

; old _TaskCreate: path as part of the name, positional parameters like before
_Out("   _TaskCreate:        " & _TaskCreate($sFolder & "\" & $sTask, "Example 8 - old API", 2, "2027-01-01T08:00:00", "", _
		0, 0, 0, 0, 1, "", False, 3, 0, "", "", '"' & @SystemDir & '\notepad.exe"'))

; old _TaskExists signals "exists" via @error = 0
_TaskExists($sTask, $sFolder)
_Out("   _TaskExists:        @error = " & @error & "  (0 = exists)")

; old _TaskListAll returns "name|name|..."
_Out("   _TaskListAll:       '" & _TaskListAll($sFolder) & "'")

; old _TaskIsRunning: 1 = running, 2 = not running, 0 = error
_Out("   _TaskIsRunning:     " & _TaskIsRunning($sTask, $sFolder) & "  (2 = not running)")

; ---- migrating step by step: new functions are available in the same script ----------
Local $aInfo = _CCTaskGetInfo($sTask, $sFolder)
If Not @error Then _Out("   _CCTaskGetInfo:     next run " & $aInfo[$CCTASK_INFO_NEXTRUNTIME] & " (new API in an old script)")

; old cleanup
_Out("   _TaskDelete:        " & _TaskDelete($sTask, $sFolder))
_Out("   _TaskFolderDelete:  " & _TaskFolderDelete($sFolder))
_Out("+ Example 8 finished")
