; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Example 6 - a script that schedules itself (install / uninstall)
; ----------------------------------------------------------------
; A common real-world pattern: a program registers itself as a scheduled task, e.g. to run
; at every logon (instead of the Run key / startup folder - a task can run with highest
; rights without a UAC prompt). The task starts THIS script with the argument /fromtask.
;
; Usage (in SciTE: Tools -> "Go" with parameters, or compile and use from a console):
;   Example_06_SelfScheduling.au3 /install     register the logon task
;   Example_06_SelfScheduling.au3 /runnow      start the registered task immediately
;   Example_06_SelfScheduling.au3 /status      show whether it is registered + its state
;   Example_06_SelfScheduling.au3 /uninstall   remove the task (and the folder if empty)
;   without arguments: runs /install, /runnow, /status, /uninstall one after another
;
; When started by the task (/fromtask) the script only appends a line to
; Example06_Autostart.log next to the script - that is the "real work" in this demo.
;
; Shows: building the action for compiled and uncompiled scripts (@AutoItExe / @ScriptFullPath),
;        working directory + arguments, logon trigger, run level, _CCTaskExists, _CCTaskStart
; Run in SciTE with F5 - all output goes to the console.

#include "..\CCTaskPlanerUDF.au3"
#include "_ExampleCommon.au3"

Global Const $sFolder = "CCTaskPlanerExamples"
Global Const $sTask = "Example06_Autostart"
Global Const $sLog = @ScriptDir & "\Example06_Autostart.log"

; ---------------------------------------------------------------------------------------
; 1) Started by the task? Then do the "real work" and exit - no console, no elevation.
; ---------------------------------------------------------------------------------------
Global $aArgs = _Example_Args()
If UBound($aArgs) > 0 And $aArgs[0] = "/fromtask" Then
	FileWriteLine($sLog, @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC & _
			"  started by the task as " & @UserName & " (admin: " & IsAdmin() & ")")
	Exit 0
EndIf

; ---------------------------------------------------------------------------------------
; 2) Interactive use: install / uninstall / status
; ---------------------------------------------------------------------------------------
_Example_RequireAdmin() ; logon triggers always need admin rights

_Out("> Example 6 - self-scheduling script (CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")")
If UBound($aArgs) = 0 Then
	_Out("-  no argument given -> demo run: /install, /runnow, /status, /uninstall")
	_Install()
	_RunNow()
	_Status()
	_Uninstall()
Else
	Switch $aArgs[0]
		Case "/install"
			_Install()
		Case "/runnow"
			_RunNow()
		Case "/status"
			_Status()
		Case "/uninstall"
			_Uninstall()
		Case Else
			_Out("!  unknown argument '" & $aArgs[0] & "' - use /install, /runnow, /status or /uninstall")
			Exit 1
	EndSwitch
EndIf
_Out("+ Example 6 finished")

; Registers the task: run this script with /fromtask at logon.
Func _Install()
	; Program + arguments for the action:
	; - compiled:    the EXE itself
	; - uncompiled:  AutoIt3.exe with the script path as first argument
	Local $sProgram, $sArguments
	If @Compiled Then
		$sProgram = @ScriptFullPath
		$sArguments = "/fromtask"
	Else
		$sProgram = @AutoItExe
		$sArguments = '"' & @ScriptFullPath & '" /fromtask'
	EndIf

	_CCTaskCreateEx($sFolder, $sTask, "CCTaskPlanerUDF example 6 - runs the script at logon", _
			$CCTASK_TRIGGER_LOGON, "", "", 0, 0, 0, 0, 0, "", False, _
			$CCTASK_LOGON_INTERACTIVE_TOKEN, _
			$CCTASK_RUNLEVEL_LUA, _       ; $CCTASK_RUNLEVEL_HIGHEST = run elevated without UAC prompt
			"", "", _                     ; user/password: "" = current user
			'"' & $sProgram & '"', _      ; program (quoted, paths may contain spaces)
			@ScriptDir, _                 ; working directory
			$sArguments, _                ; arguments
			False, _                      ; $bRunOnlyIfNetworkAvailable
			True, _                       ; $bActive
			2, _                          ; $iMultiInst: 2 = do not start a new instance if one is running
			False, False, _               ; do not care about battery power
			False, False, False, _        ; not hidden, not only when idle, do not wake the computer
			"PT10M")                      ; stop the task if it runs longer than 10 minutes
	Local $iErr = @error, $iExt = @extended
	_Out("   /install    register '\" & $sFolder & "\" & $sTask & "': " & _Example_Result($iErr, $iExt))
	_Out("               action: " & $sProgram & " " & $sArguments)
EndFunc   ;==>_Install

; Starts the registered task now and shows the log written by the /fromtask run.
Func _RunNow()
	_CCTaskStart($sTask, $sFolder)
	_Out("   /runnow     start the task: " & _Example_Result(@error, @extended))
	Sleep(3000) ; give the task time to run
	If FileExists($sLog) Then
		Local $aLines = StringSplit(StringStripWS(FileRead($sLog), 2), @CRLF, 1)
		_Out("               last log line: " & $aLines[$aLines[0]])
	Else
		_Out("-              no log yet (" & $sLog & ")")
	EndIf
EndFunc   ;==>_RunNow

; Shows whether the task is registered and its state.
Func _Status()
	If Not _CCTaskExists($sTask, $sFolder) Then
		_Out("   /status     task is NOT registered")
		Return
	EndIf
	Local $aInfo = _CCTaskGetInfo($sTask, $sFolder)
	_Out("   /status     registered, enabled = " & $aInfo[$CCTASK_INFO_ENABLED] & _
			", last run = " & ($aInfo[$CCTASK_INFO_LASTRUNTIME] = "" ? "(never)" : $aInfo[$CCTASK_INFO_LASTRUNTIME]) & _
			", last result = 0x" & Hex($aInfo[$CCTASK_INFO_LASTRESULT], 8))
EndFunc   ;==>_Status

; Removes the task and the example folder (only if it is empty now).
Func _Uninstall()
	_CCTaskDelete($sTask, $sFolder)
	_Out("   /uninstall  delete the task: " & _Example_Result(@error, @extended))
	Local $aRest = _CCTaskListNames($sFolder)
	If Not @error And $aRest[0] = 0 Then _CCTaskFolderDelete($sFolder) ; non-recursive: only if empty
	FileDelete($sLog)
EndFunc   ;==>_Uninstall
