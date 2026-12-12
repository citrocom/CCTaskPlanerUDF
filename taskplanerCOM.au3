#include-once

; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
; Additional term under GPL-3.0 section 7(b): attribution of the author/project is required.

; ============================================================================================
; Title .........: taskplanerCOM (compatibility layer)
; Description ...: Drop-in replacement for the old taskplanerCOM UDF. Provides the known
;                  _Task* functions with identical signatures and return values and
;                  forwards internally to the new CCTaskPlanerUDF.
;                  Existing scripts that #include this file do NOT need to be changed.
; Author ........: Markus Debus (CITRO Computer)
; History .......: replaces the author's own original taskplanerCOM UDF (AutoIt forum
;                  user allow2010), which built on prior work by Veronesi
; Remarks .......: The previously required comerrorhandler.au3 is NO longer included -
;                  the new UDF has its own local COM error handling.
;                  NEW scripts should use the _CCTask* functions directly.
; ============================================================================================

#include "CCTaskPlanerUDF.au3"

; --------------------------------------------------------------------------------------------
; Keep the old global variables (for existing scripts that use them)
; --------------------------------------------------------------------------------------------
Global $taskplanerudfcom_version = "6.0" ; compatibility layer on top of CCTaskPlanerUDF
Global $wbemFlagReturnImmediately = 0x10
Global $wbemFlagForwardOnly = 0x20
Global Const $VT_EMPTY = 0
Global Const $VT_NULL = 1

; --------------------------------------------------------------------------------------------
; Internal helper: map @error of the new UDF to the old 1/0 convention
;   success        -> return 1, @error = 0
;   unsupported OS -> return 0, @error = 2 (like the old _TaskIsValidPlatfrom logic)
;   other errors   -> return 0, @error = 1
; --------------------------------------------------------------------------------------------
Func __TaskCompat_Ret10($iErr)
	If $iErr = $CCTASK_ERR_UNSUPPORTED Then Return SetError(2, 2, 0)
	If $iErr Then Return SetError(1, 0, 0)
	Return SetError(0, 0, 1)
EndFunc   ;==>__TaskCompat_Ret10

; ############################################################################################
; Folder functions
; ############################################################################################

Func _TaskFolderCreate($folder)
	_CCTaskFolderCreate($folder, False) ; non-recursive = old behaviour
	Local $iRet = __TaskCompat_Ret10(@error)
	Return SetError(@error, @extended, $iRet) ; "Return Function()" would lose @error
EndFunc   ;==>_TaskFolderCreate

Func _TaskFolderDelete($folder)
	_CCTaskFolderDelete($folder, False)
	Local $iRet = __TaskCompat_Ret10(@error)
	Return SetError(@error, @extended, $iRet) ; "Return Function()" would lose @error
EndFunc   ;==>_TaskFolderDelete

Func _TaskFolderExists($folder = "\")
	Local $bExists = _CCTaskFolderExists($folder)
	If @error Then Return SetError(1, 0, 0)
	Return ($bExists ? 1 : 0)
EndFunc   ;==>_TaskFolderExists

; ############################################################################################
; Task functions
; ############################################################################################

; old: @error = 0 if the task exists, otherwise @error = 1 (scripts check @error)
Func _TaskExists($taskname, $folder = "\")
	Local $bExists = _CCTaskExists($taskname, $folder)
	If @error Then Return SetError(1, 0, 0)
	If $bExists Then Return SetError(0, 0, 1)
	Return SetError(1, 0, 0)
EndFunc   ;==>_TaskExists

Func _TaskStop($taskname, $folder = "\")
	_CCTaskStop($taskname, $folder)
	Local $iRet = __TaskCompat_Ret10(@error)
	Return SetError(@error, @extended, $iRet) ; "Return Function()" would lose @error
EndFunc   ;==>_TaskStop

Func _TaskEnable($taskname, $folder = "")
	_CCTaskEnable($taskname, $folder)
	Local $iRet = __TaskCompat_Ret10(@error)
	Return SetError(@error, @extended, $iRet) ; "Return Function()" would lose @error
EndFunc   ;==>_TaskEnable

Func _TaskDisable($taskname, $folder = "")
	_CCTaskDisable($taskname, $folder)
	Local $iRet = __TaskCompat_Ret10(@error)
	Return SetError(@error, @extended, $iRet) ; "Return Function()" would lose @error
EndFunc   ;==>_TaskDisable

; old: return = enabled state (True/False), @error = 0 on success
Func _TaskIsEnabled($taskname, $folder = "")
	Local $bEnabled = _CCTaskIsEnabled($taskname, $folder)
	If @error Then Return SetError(1, 0, 0)
	Return $bEnabled
EndFunc   ;==>_TaskIsEnabled

Func _TaskStart($taskname, $folder = "\")
	_CCTaskStart($taskname, $folder)
	Local $iRet = __TaskCompat_Ret10(@error)
	Return SetError(@error, @extended, $iRet) ; "Return Function()" would lose @error
EndFunc   ;==>_TaskStart

; old: 1 = running, 2 = not running, 0 = error
Func _TaskIsRunning($taskname, $folder = "\")
	Local $bRunning = _CCTaskIsRunning($taskname, $folder)
	If @error Then Return 0
	Return ($bRunning ? 1 : 2)
EndFunc   ;==>_TaskIsRunning

Func _TaskDelete($taskname, $folder = "\")
	_CCTaskDelete($taskname, $folder)
	Local $iRet = __TaskCompat_Ret10(@error)
	Return SetError(@error, @extended, $iRet) ; "Return Function()" would lose @error
EndFunc   ;==>_TaskDelete

; old: return = "name|name|..."; on failure "Error found" + @error = 1
Func _TaskListAll($folder = "\", $hidden = 1)
	Local $aNames = _CCTaskListNames($folder, ($hidden <> 0))
	If @error Then Return SetError(1, 0, "Error found")
	Local $sOut = "", $i
	For $i = 1 To $aNames[0]
		$sOut &= $aNames[$i] & "|"
	Next
	If $sOut <> "" Then $sOut = StringTrimRight($sOut, 1)
	Return SetError(0, 0, $sOut)
EndFunc   ;==>_TaskListAll

; full pass-through to _CCTaskCreate (same parameter order as before)
Func _TaskCreate($taskname, $TaskDescription, $TriggerEvent, $StartTrigger, $EndTrigger, _
		$DaysOfWeek, $DaysOfMonth, $MonthOfYear, $WeeksOfMonth, $DaysInterval, $Interval, _
		$RepetitionEnabled, $LogonType, $RunLevel, $username, $password, $program, _
		$WorkingDirectory = "", $Arguments = "", $RunOnlyIfNetworkAvailable = True, $active = True, _
		$multiinst = 0, $nobatstart = False, $stoponBat = False, $hidden = False, $idle = False, _
		$WakeToRun = False, $timelimit = "P1D", $priority = 5, $Duration = "", $StartWhenAvailable = True)
	_CCTaskCreate($taskname, $TaskDescription, $TriggerEvent, $StartTrigger, $EndTrigger, _
			$DaysOfWeek, $DaysOfMonth, $MonthOfYear, $WeeksOfMonth, $DaysInterval, $Interval, _
			$RepetitionEnabled, $LogonType, $RunLevel, $username, $password, $program, _
			$WorkingDirectory, $Arguments, $RunOnlyIfNetworkAvailable, $active, $multiinst, _
			$nobatstart, $stoponBat, $hidden, $idle, $WakeToRun, $timelimit, $priority, _
			$Duration, $StartWhenAvailable)
	Local $iRet = __TaskCompat_Ret10(@error)
	Return SetError(@error, @extended, $iRet) ; "Return Function()" would lose @error
EndFunc   ;==>_TaskCreate

; ############################################################################################
; Service / platform functions
; ############################################################################################

; old: return 1 if start type > 0 (behaviour deliberately kept 1:1)
Func _TaskSchedulerAutostart()
	If RegRead("HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\Schedule", "Start") > 0 Then Return 1
	Return 0
EndFunc   ;==>_TaskSchedulerAutostart

; keep the old (misspelled) function name -> 1 = valid, 0 = not valid
Func _TaskIsValidPlatfrom()
	Return (_CCTaskIsSupported() ? 1 : 0)
EndFunc   ;==>_TaskIsValidPlatfrom
