; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Example 1 - the basics
; ----------------------
; Creates a task folder and a daily task that starts Notepad at 08:00, reads the task
; details back and removes everything again.
;
; Shows: _CCTaskFolderCreate, _CCTaskCreateEx, _CCTaskExists, _CCTaskGetInfo,
;        _CCTaskDelete, _CCTaskFolderDelete and the typical error check.
; Run in SciTE with F5 - all output goes to the console.

#include "..\CCTaskPlanerUDF.au3"
#include "_ExampleCommon.au3"

_Example_RequireAdmin() ; creating tasks may require admin rights (see README)

Global Const $sFolder = "CCTaskPlanerExamples"
Global Const $sTask = "Example01_Notepad"

_Out("> Example 1 - basic task handling (CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")")

; Always check the platform first - Task Scheduler 2.0 requires Vista / Server 2008 or newer.
If Not _CCTaskIsSupported() Then
	_Out("! Task Scheduler 2.0 is not available on this system")
	Exit 1
EndIf

; 1) Create the folder. Recursive by default, so "A\B\C" would create all levels at once;
;    an existing folder is not an error.
_CCTaskFolderCreate($sFolder)
_Out("   Create folder '\" & $sFolder & "': " & _Example_Result(@error, @extended))

; 2) Create the task. _CCTaskCreateEx takes the folder as a separate parameter and creates
;    it if necessary. Parameters in order (see the function header in the UDF):
;    folder, name, description, trigger type, start, end,
;    days of week, days of month, months, weeks of month, days interval,
;    repetition interval, repetition enabled, logon type, run level, user, password, program
_CCTaskCreateEx($sFolder, $sTask, "CCTaskPlanerUDF example 1 - starts Notepad daily", _
		$CCTASK_TRIGGER_DAILY, "2027-01-01T08:00:00", "", _
		0, 0, 0, 0, 1, _
		"", False, _
		$CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", _
		'"' & @SystemDir & '\notepad.exe"')
Local $iErr = @error, $iExt = @extended ; save both at once - the next call resets them
_Out("   Create task '" & $sTask & "':   " & _Example_Result($iErr, $iExt))
If $iErr Then
	_Out("! Creating the task failed - see the error above. Without admin rights Windows")
	_Out("!   returns 0x80070005 (access denied).")
	Exit 1
EndIf

; 3) Does it exist? "Does not exist" is NOT an error: False with @error = 0.
_Out("   _CCTaskExists:  " & _CCTaskExists($sTask, $sFolder))

; 4) Read the details. The array indices are the $CCTASK_INFO_* constants.
Local $aInfo = _CCTaskGetInfo($sTask, $sFolder)
If Not @error Then
	_Out("   Path:           " & $aInfo[$CCTASK_INFO_PATH])
	_Out("   Enabled:        " & $aInfo[$CCTASK_INFO_ENABLED])
	_Out("   State:          " & $aInfo[$CCTASK_INFO_STATE] & "  (3 = ready, see $CCTASK_STATE_*)")
	_Out("   Next run:       " & $aInfo[$CCTASK_INFO_NEXTRUNTIME])
	_Out("   Last run:       " & ($aInfo[$CCTASK_INFO_LASTRUNTIME] = "" ? "(never)" : $aInfo[$CCTASK_INFO_LASTRUNTIME]))
	_Out("   Last result:    0x" & Hex($aInfo[$CCTASK_INFO_LASTRESULT], 8) & "  (0x00041303 = has not run yet)")
EndIf

; 5) Clean up: delete the task, then the (now empty) folder.
_CCTaskDelete($sTask, $sFolder)
_Out("   Delete task:    " & _Example_Result(@error, @extended))
_CCTaskFolderDelete($sFolder)
_Out("   Delete folder:  " & _Example_Result(@error, @extended))

_Out("+ Example 1 finished")
