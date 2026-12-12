; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Example 4 - run a task on demand, monitor it and stop it
; --------------------------------------------------------
; Creates a task that does not run on its own (its only trigger lies far in the future),
; starts it on demand, waits until it runs, stops it again and evaluates the last run
; result. Finally it disables and re-enables the task and removes it.
;
; Typical use: a task as a "launcher" for something that must run in another context
; (e.g. with highest rights) and is triggered by a script when needed.
;
; Shows: _CCTaskStart, _CCTaskIsRunning, _CCTaskStop (with timeout), _CCTaskGetInfo,
;        _CCTaskDisable / _CCTaskEnable, _CCTaskIsEnabled
; Run in SciTE with F5 - all output goes to the console.

#include "..\CCTaskPlanerUDF.au3"
#include "_ExampleCommon.au3"

_Example_RequireAdmin()

Global Const $sFolder = "CCTaskPlanerExamples"
Global Const $sTask = "Example04_OnDemand"

_Out("> Example 4 - start / monitor / stop (CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")")

; one-time trigger in the far future -> the task only runs when we start it
_CCTaskCreateEx($sFolder, $sTask, "CCTaskPlanerUDF example 4 - started on demand", _
		$CCTASK_TRIGGER_TIME, "2099-01-01T00:00:00", "", 0, 0, 0, 0, 0, "", False, _
		$CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", '"' & @SystemDir & '\notepad.exe"')
Local $iErr = @error, $iExt = @extended
_Out("   Create task:        " & _Example_Result($iErr, $iExt))
If $iErr Then Exit 1

; --- start on demand -----------------------------------------------------------------
_CCTaskStart($sTask, $sFolder)
_Out("   Start task:         " & _Example_Result(@error, @extended))

; wait (max. 10 s) until the task is reported as running
Local $hTimer = TimerInit()
While Not _CCTaskIsRunning($sTask, $sFolder) And TimerDiff($hTimer) < 10000
	Sleep(250)
WEnd
_Out("   Running:            " & _CCTaskIsRunning($sTask, $sFolder) & "  (after " & Round(TimerDiff($hTimer)) & " ms) - Notepad should be open now")

; let it run for a moment
Sleep(2000)

; --- stop ----------------------------------------------------------------------------
; _CCTaskStop waits until no instance is running any more (here: max. 15 s, poll 200 ms)
_CCTaskStop($sTask, $sFolder, 15000, 200)
$iErr = @error
_Out("   Stop task:          " & ($iErr = $CCTASK_ERR_TIMEOUT ? "TIMEOUT - still running after 15 s" : _Example_Result($iErr, @extended)))
_Out("   Running:            " & _CCTaskIsRunning($sTask, $sFolder))

; --- evaluate the last run -----------------------------------------------------------
Local $aInfo = _CCTaskGetInfo($sTask, $sFolder)
If Not @error Then
	Local $iRes = $aInfo[$CCTASK_INFO_LASTRESULT]
	_Out("   Last run time:      " & $aInfo[$CCTASK_INFO_LASTRUNTIME])
	_Out("   Last result:        0x" & Hex($iRes, 8) & "  " & _ResultText($iRes))
EndIf

; --- disable / enable: a disabled task is not started by its triggers ------------------
_CCTaskDisable($sTask, $sFolder)
_Out("   Disable:            " & _Example_Result(@error, @extended) & "  -> enabled = " & _CCTaskIsEnabled($sTask, $sFolder))
_CCTaskEnable($sTask, $sFolder)
_Out("   Enable:             " & _Example_Result(@error, @extended) & "  -> enabled = " & _CCTaskIsEnabled($sTask, $sFolder))

; --- cleanup -------------------------------------------------------------------------
_CCTaskFolderDelete($sFolder, True)
_Out("   Delete folder:      " & _Example_Result(@error, @extended))
_Out("+ Example 4 finished")

; Known LastTaskResult values (others are usually the exit code of the program or an HRESULT)
Func _ResultText($iRes)
	Switch $iRes
		Case 0
			Return "(success / exit code 0)"
		Case 0x41300
			Return "(ready to run)"
		Case 0x41301
			Return "(currently running)"
		Case 0x41303
			Return "(has not run yet)"
		Case 0x41306
			Return "(terminated by user / _CCTaskStop)"
		Case 0x8004131F
			Return "(an instance is already running)"
	EndSwitch
	Return ""
EndFunc   ;==>_ResultText
