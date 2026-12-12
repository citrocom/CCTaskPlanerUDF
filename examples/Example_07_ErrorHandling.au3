; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Example 7 - error handling
; --------------------------
; Provokes typical errors and shows how to evaluate them:
;   - @error holds one of the $CCTASK_ERR_* constants
;   - @extended holds the COM error code (HRESULT) for COM errors
;   - _CCTaskLastError() returns the error text incl. plain-text hints
;   - "does not exist" is NOT an error for _CCTaskExists / _CCTaskFolderExists
;
; IMPORTANT AutoIt rule: every function call resets @error/@extended - save both in local
; variables RIGHT after the UDF call, before calling anything else (even StringFormat).
;
; This example deliberately runs WITHOUT elevation. On systems where creating tasks requires
; admin rights (e.g. Windows 11) you will see the "access denied" case (0x80070005);
; started from an elevated SciTE the task is created and removed again instead.
; Run in SciTE with F5 - all output goes to the console.

#include "..\CCTaskPlanerUDF.au3"
#include "_ExampleCommon.au3"

_Out("> Example 7 - error handling (CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")   admin: " & IsAdmin())
Local $vRet, $iErr, $iExt

; 1) A task that does not exist: _CCTaskExists returns False WITHOUT setting @error
$vRet = _CCTaskExists("DoesNotExist", "\")
$iErr = @error
_Out("   _CCTaskExists('DoesNotExist')         -> " & $vRet & ", @error = " & $iErr & "  (not an error)")

; 2) ... but functions that need the task report $CCTASK_ERR_TASK
$vRet = _CCTaskGetInfo("DoesNotExist", "\")
$iErr = @error
$iExt = @extended
_Out("   _CCTaskGetInfo('DoesNotExist')        -> @error = " & $iErr & " (" & _ErrName($iErr) & ")")

; 3) A folder that does not exist -> $CCTASK_ERR_FOLDER
_CCTaskStart("AnyTask", "\FolderDoesNotExist")
$iErr = @error
_Out("   _CCTaskStart(..., '\FolderDoesNotExist') -> @error = " & $iErr & " (" & _ErrName($iErr) & ")")

; 4) Invalid parameter -> $CCTASK_ERR_PARAM (checked before any COM call)
_CCTaskCreateEx("CCTaskPlanerExamples", "", "no name", $CCTASK_TRIGGER_DAILY, "2027-01-01T08:00:00", "", _
		0, 0, 0, 0, 1, "", False, $CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", "notepad.exe")
$iErr = @error
_Out("   _CCTaskCreateEx with empty task name  -> @error = " & $iErr & " (" & _ErrName($iErr) & ")")

; 5) Import from a file that does not exist -> $CCTASK_ERR_PARAM
_CCTaskImportXml("Imported", @ScriptDir & "\missing.xml")
$iErr = @error
_Out("   _CCTaskImportXml(missing file)        -> @error = " & $iErr & " (" & _ErrName($iErr) & ")")

; 6) COM error: deleting a task that does not exist in an existing folder
;    -> @error = $CCTASK_ERR_TASK, @extended = HRESULT 0x80070002 (file/task not found)
_CCTaskDelete("DoesNotExist", "\")
$iErr = @error
$iExt = @extended
_Out("   _CCTaskDelete('DoesNotExist')         -> @error = " & $iErr & " (" & _ErrName($iErr) & ")" & _
		", @extended = 0x" & Hex($iExt, 8))
_Out("        _CCTaskLastError(): " & _CCTaskLastError())

; 7) Creating a task - without admin rights Windows may refuse with 0x80070005
_Out("")
_CCTaskCreateEx("CCTaskPlanerExamples", "Example07_Test", "Example 7", $CCTASK_TRIGGER_DAILY, "2027-01-01T08:00:00", "", _
		0, 0, 0, 0, 1, "", False, $CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", '"' & @SystemDir & '\notepad.exe"')
$iErr = @error
$iExt = @extended
Switch True
	Case $iErr = 0
		_Out("+  Task created (this process has sufficient rights) - removing it again")
		_CCTaskFolderDelete("CCTaskPlanerExamples", True)
	Case $iErr = $CCTASK_ERR_COM And $iExt = -2147024891 ; 0x80070005 E_ACCESSDENIED
		_Out("-  Access denied (0x80070005) - typical when not running elevated:")
		_Out("-    " & _CCTaskLastError())
		_Out("-  Remedy: #RequireAdmin / requireAdministrator, or see _Example_RequireAdmin() in _ExampleCommon.au3")
		_CCTaskFolderDelete("CCTaskPlanerExamples", True) ; the folder itself may have been created
	Case Else
		_Out("!  Creating failed: @error = " & $iErr & " (" & _ErrName($iErr) & "), HRESULT 0x" & Hex($iExt, 8))
		_Out("!    " & _CCTaskLastError())
EndSwitch
_Out("+ Example 7 finished")

; @error code -> constant name
Func _ErrName($iErr)
	Switch $iErr
		Case $CCTASK_ERR_SUCCESS
			Return "SUCCESS"
		Case $CCTASK_ERR_PARAM
			Return "$CCTASK_ERR_PARAM"
		Case $CCTASK_ERR_UNSUPPORTED
			Return "$CCTASK_ERR_UNSUPPORTED"
		Case $CCTASK_ERR_CONNECT
			Return "$CCTASK_ERR_CONNECT"
		Case $CCTASK_ERR_FOLDER
			Return "$CCTASK_ERR_FOLDER"
		Case $CCTASK_ERR_TASK
			Return "$CCTASK_ERR_TASK"
		Case $CCTASK_ERR_COM
			Return "$CCTASK_ERR_COM"
		Case $CCTASK_ERR_TIMEOUT
			Return "$CCTASK_ERR_TIMEOUT"
		Case $CCTASK_ERR_REGISTRY
			Return "$CCTASK_ERR_REGISTRY"
	EndSwitch
	Return "unknown"
EndFunc   ;==>_ErrName
