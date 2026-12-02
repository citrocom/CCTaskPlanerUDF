#AutoIt3Wrapper_Res_requestedExecutionLevel=asInvoker

; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Test script for CCTaskPlanerUDF.au3 - output to the console only (SciTE: F5).
; Runs ALL tests (does not stop on errors) and logs every step with parameters, result,
; duration and - on failure - @error, @extended, HRESULT and COM error text.
; At the end: summary + cleanup. Exit code 0 = all OK, 1 = at least one failure.
;
; Colors in SciTE:  "+" green = OK   "!" red = error   "-" orange = warning/info   ">" blue = step
; Note: AutoIt resets @error/@extended when entering a function - therefore both are saved
;       in the caller right after each UDF call and passed on.

#include "CCTaskPlanerUDF.au3"

Global $g_sTop     = "CCTaskTest"
Global $g_sFolder  = "CCTaskTest\sub1"
Global $g_sTaskA   = "CCTaskA"
Global $g_sTaskB   = "CCTaskB"
Global $g_sProgram = '"' & @SystemDir & '\notepad.exe"'
Global $g_sXmlFile = @ScriptDir & "\CCTaskB_export.xml"

; counters / timing
Global $g_iStep = 0, $g_iPass = 0, $g_iFail = 0, $g_iWarn = 0
Global $g_hStep = 0, $g_hTotal = 0

; return/error buffer (filled in the caller right after each UDF call)
Global $g_v, $g_e, $g_x

; Self-elevation: creating tasks requires administrator rights (depending on the system).
; #RequireAdmin would lose the console output in SciTE (new, elevated process).
; Therefore: start an elevated child process that writes to a temp log; the parent
; process then prints the log to the SciTE console.
Global $g_bChild = ($CmdLine[0] >= 1 And $CmdLine[1] = "/elevated")
Global $g_sLog = @TempDir & "\CCTaskPlanerUDF_test_elevated.log"

_Main()

Func _Main()
	If Not IsAdmin() And Not $g_bChild Then
		_W(@CRLF & "-        Process runs without administrator rights - creating tasks may require them" & @CRLF)
		_W("-        -> restarting the test elevated (UAC), output follows here ..." & @CRLF)
		FileDelete($g_sLog)
		Local $iRc = ShellExecuteWait(@AutoItExe, (@Compiled ? "/elevated" : '"' & @ScriptFullPath & '" /elevated'), @ScriptDir, "runas")
		If @error Then
			_W("!        Elevated start failed (UAC declined?) - test continues WITHOUT admin rights" & @CRLF)
		Else
			Local $sLog = FileRead($g_sLog)
			If @error Then
				_W("!        No log found from the elevated test run: " & $g_sLog & @CRLF)
			Else
				_W($sLog)
			EndIf
			FileDelete($g_sLog)
			Exit $iRc
		EndIf
	EndIf

	$g_hTotal = TimerInit()
	_Head("CCTaskPlanerUDF - Test (UDF version " & $CCTASKPLANER_UDF_VERSION & ")")
	_Info("Start:       " & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
	_Info("AutoIt:      " & @AutoItVersion & (@AutoItX64 ? " (x64)" : " (x86)"))
	_Info("System:      " & @OSVersion & " Build " & @OSBuild & " " & @OSArch)
	_Info("User:        " & @LogonDomain & "\" & @UserName & "   Admin: " & (IsAdmin() ? "yes" : "no"))
	_Info("Test folder: \" & $g_sFolder & "   Program: " & $g_sProgram)

	; ------------------------------------------------------------------------------------
	_Section("0. Platform / service")
	_Begin("_CCTaskIsSupported()")
	$g_v = _CCTaskIsSupported()
	_End($g_v, 0, 0, "Return: " & $g_v)
	If Not $g_v Then
		_Fail("Operating system does not support Task Scheduler 2.0 - aborting")
		_Summary()
		Exit 1
	EndIf

	_Begin("_CCTaskSchedulerAutostart()")
	$g_v = _CCTaskSchedulerAutostart()
	$g_e = @error
	$g_x = @extended
	_EndWarn(($g_e = 0), $g_e, $g_x, "Start type automatic: " & $g_v)

	_Begin("_CCTaskSchedulerIsRunning()  (WMI)")
	$g_v = _CCTaskSchedulerIsRunning()
	$g_e = @error
	$g_x = @extended
	_EndWarn(($g_e = 0 And $g_v), $g_e, $g_x, "Service running: " & $g_v)

	; remove leftovers of earlier (aborted) runs
	_Section("Preparation: leftovers of earlier test runs")
	$g_v = _CCTaskFolderExists($g_sTop)
	If $g_v Then
		_Begin("_CCTaskFolderDelete('" & $g_sTop & "', True)", "folder still exists from an earlier run - removing it recursively")
		$g_v = _CCTaskFolderDelete($g_sTop, True)
		$g_e = @error
		$g_x = @extended
		_EndWarn($g_v, $g_e, $g_x, "old test folder removed")
	Else
		_Info("no leftovers found")
	EndIf

	; ------------------------------------------------------------------------------------
	_Section("1. Folders")
	_Begin("_CCTaskFolderCreate('" & $g_sFolder & "')", "recursive (default) - creates " & $g_sTop & " and sub1 in one call")
	$g_v = _CCTaskFolderCreate($g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskFolderExists('" & $g_sTop & "')")
	$g_v = _CCTaskFolderExists($g_sTop)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "exists: " & $g_v)

	_Begin("_CCTaskFolderExists('" & $g_sFolder & "')")
	$g_v = _CCTaskFolderExists($g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "exists: " & $g_v)

	_Begin("_CCTaskFolderExists('CCTaskDoesNotExist')", "negative test: expects False without @error")
	$g_v = _CCTaskFolderExists("CCTaskDoesNotExist")
	$g_e = @error
	$g_x = @extended
	_End((Not $g_v And $g_e = 0), $g_e, $g_x, "exists: " & $g_v)

	; ------------------------------------------------------------------------------------
	_Section("2. Create tasks")
	_Begin("_CCTaskCreate('" & $g_sFolder & "\" & $g_sTaskA & "', ...)", _
			"Trigger=WEEKLY(3)  Start=2027-01-04T08:00:00  DaysOfWeek=2 (Mon)  Logon=INTERACTIVE_TOKEN(3)  RunLevel=LUA(0)")
	$g_v = _CCTaskCreate($g_sFolder & "\" & $g_sTaskA, "Test task A (weekly)", _
			$CCTASK_TRIGGER_WEEKLY, "2027-01-04T08:00:00", "", _
			2, 0, 0, 0, 1, "", False, _
			$CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", $g_sProgram)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskCreateEx('" & $g_sFolder & "', '" & $g_sTaskB & "', ...)", _
			"Trigger=DAILY(2)  Start=2027-01-01T08:00:00  DaysInterval=1  Logon=INTERACTIVE_TOKEN(3)  RunLevel=LUA(0)")
	$g_v = _CCTaskCreateEx($g_sFolder, $g_sTaskB, "Test task B (daily)", _
			$CCTASK_TRIGGER_DAILY, "2027-01-01T08:00:00", "", _
			0, 0, 0, 0, 1, "", False, _
			$CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", $g_sProgram)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskExists('" & $g_sTaskA & "', '" & $g_sFolder & "')")
	$g_v = _CCTaskExists($g_sTaskA, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "exists: " & $g_v)

	_Begin("_CCTaskExists('" & $g_sTaskB & "', '" & $g_sFolder & "')")
	$g_v = _CCTaskExists($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "exists: " & $g_v)

	; ------------------------------------------------------------------------------------
	_Section("3. List / info")
	_Begin("_CCTaskListNames('" & $g_sFolder & "')")
	Local $aNames = _CCTaskListNames($g_sFolder)
	$g_e = @error
	$g_x = @extended
	If _End(($g_e = 0), $g_e, $g_x, $aNames[0] & " task(s)") Then
		For $i = 1 To $aNames[0]
			_Info("  [" & $i & "] " & $aNames[$i])
		Next
	EndIf

	_Begin("_CCTaskListInfo('" & $g_sFolder & "')")
	Local $aInfo = _CCTaskListInfo($g_sFolder)
	$g_e = @error
	$g_x = @extended
	If _End(($g_e = 0), $g_e, $g_x, $aInfo[0][0] & " row(s)") Then
		For $i = 1 To $aInfo[0][0]
			_Info("  " & StringFormat("%-10s", $aInfo[$i][$CCTASK_COL_NAME]) & _
					" Enabled=" & $aInfo[$i][$CCTASK_COL_ENABLED] & _
					"  State=" & _StateName($aInfo[$i][$CCTASK_COL_STATE]) & _
					"  NextRun=" & _Never($aInfo[$i][$CCTASK_COL_NEXTRUN]) & _
					"  LastResult=" & _ResultStr($aInfo[$i][$CCTASK_COL_LASTRESULT]))
		Next
	EndIf

	; ------------------------------------------------------------------------------------
	_Section("4. Start / status / stop")
	_Begin("_CCTaskStart('" & $g_sTaskB & "', '" & $g_sFolder & "')")
	$g_v = _CCTaskStart($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	Sleep(1500)
	_Begin("_CCTaskIsRunning('" & $g_sTaskB & "', '" & $g_sFolder & "')", "after waiting 1.5 s")
	$g_v = _CCTaskIsRunning($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_EndWarn(($g_e = 0), $g_e, $g_x, "running: " & $g_v)

	_Begin("_CCTaskStop('" & $g_sTaskB & "', '" & $g_sFolder & "', 10000)", "timeout 10 s - with interactive programs possibly only a warning")
	$g_v = _CCTaskStop($g_sTaskB, $g_sFolder, 10000)
	$g_e = @error
	$g_x = @extended
	_EndWarn($g_v, $g_e, $g_x, "stopped: " & $g_v)

	_Begin("_CCTaskGetInfo('" & $g_sTaskB & "', '" & $g_sFolder & "')")
	Local $aG = _CCTaskGetInfo($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	If _End(($g_e = 0), $g_e, $g_x) Then
		_Info("  Name:            " & $aG[$CCTASK_INFO_NAME])
		_Info("  Path:            " & $aG[$CCTASK_INFO_PATH])
		_Info("  Enabled:         " & $aG[$CCTASK_INFO_ENABLED])
		_Info("  State:           " & _StateName($aG[$CCTASK_INFO_STATE]))
		_Info("  LastRunTime:     " & _Never($aG[$CCTASK_INFO_LASTRUNTIME]))
		_Info("  LastTaskResult:  " & _ResultStr($aG[$CCTASK_INFO_LASTRESULT]))
		_Info("  NextRunTime:     " & _Never($aG[$CCTASK_INFO_NEXTRUNTIME]))
		_Info("  MissedRuns:      " & $aG[$CCTASK_INFO_NUMBEROFMISSEDRUNS])
	EndIf

	; ------------------------------------------------------------------------------------
	_Section("5. Disable / enable")
	_Begin("_CCTaskDisable('" & $g_sTaskB & "', '" & $g_sFolder & "')")
	$g_v = _CCTaskDisable($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskIsEnabled(...)", "expects False")
	$g_v = _CCTaskIsEnabled($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End(($g_e = 0 And Not $g_v), $g_e, $g_x, "enabled: " & $g_v)

	_Begin("_CCTaskEnable('" & $g_sTaskB & "', '" & $g_sFolder & "')")
	$g_v = _CCTaskEnable($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskIsEnabled(...)", "expects True")
	$g_v = _CCTaskIsEnabled($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End(($g_e = 0 And $g_v), $g_e, $g_x, "enabled: " & $g_v)

	; ------------------------------------------------------------------------------------
	_Section("6. XML export / delete / re-import")
	_Begin("_CCTaskExportXml('" & $g_sTaskB & "', '" & $g_sFolder & "', <file>)", "File: " & $g_sXmlFile)
	$g_v = _CCTaskExportXml($g_sTaskB, $g_sFolder, $g_sXmlFile)
	$g_e = @error
	$g_x = @extended
	_End(($g_e = 0 And StringLen($g_v) > 0), $g_e, $g_x, StringLen($g_v) & " characters of XML, file exists: " & (FileExists($g_sXmlFile) ? "yes" : "no"))

	_Begin("_CCTaskDelete('" & $g_sTaskB & "', '" & $g_sFolder & "')", "for the re-import")
	$g_v = _CCTaskDelete($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskImportXml('" & $g_sTaskB & "', <file>, '" & $g_sFolder & "')")
	$g_v = _CCTaskImportXml($g_sTaskB, $g_sXmlFile, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskExists('" & $g_sTaskB & "', '" & $g_sFolder & "')", "after re-import")
	$g_v = _CCTaskExists($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "exists: " & $g_v)
	FileDelete($g_sXmlFile)

	; ------------------------------------------------------------------------------------
	_Section("7. Cleanup")
	_Begin("_CCTaskDelete('" & $g_sTaskA & "', '" & $g_sFolder & "')")
	$g_v = _CCTaskDelete($g_sTaskA, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskDelete('" & $g_sTaskB & "', '" & $g_sFolder & "')")
	$g_v = _CCTaskDelete($g_sTaskB, $g_sFolder)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskFolderDelete('" & $g_sTop & "', True)", "recursive - removes sub1 and " & $g_sTop)
	$g_v = _CCTaskFolderDelete($g_sTop, True)
	$g_e = @error
	$g_x = @extended
	_End($g_v, $g_e, $g_x, "Return: " & $g_v)

	_Begin("_CCTaskFolderExists('" & $g_sTop & "')", "expects False")
	$g_v = _CCTaskFolderExists($g_sTop)
	$g_e = @error
	$g_x = @extended
	_End((Not $g_v And $g_e = 0), $g_e, $g_x, "exists: " & $g_v)

	_Summary()
	Exit ($g_iFail > 0 ? 1 : 0)
EndFunc   ;==>_Main

; ###########################################################################################
; Output helpers
; ###########################################################################################

; central output: console or (in the elevated child process) temp log
Func _W($s)
	If $g_bChild Then
		FileWrite($g_sLog, $s)
	Else
		ConsoleWrite($s)
	EndIf
EndFunc   ;==>_W

Func _Head($sText)
	_W(@CRLF & "> " & _Line("=") & @CRLF & "> " & $sText & @CRLF & "> " & _Line("=") & @CRLF)
EndFunc   ;==>_Head

Func _Section($sText)
	_W(@CRLF & "> --- " & $sText & " " & _Line("-", 80 - StringLen($sText)) & @CRLF)
EndFunc   ;==>_Section

Func _Info($sText)
	_W("         " & $sText & @CRLF)
EndFunc   ;==>_Info

Func _Fail($sText)
	_W("!        " & $sText & @CRLF)
EndFunc   ;==>_Fail

; begin a step: number + description (+ optional parameter line), start timing
Func _Begin($sStep, $sDetail = "")
	$g_iStep += 1
	_W(">  " & StringFormat("[%02d] ", $g_iStep) & $sStep & @CRLF)
	If $sDetail <> "" Then _W("         " & $sDetail & @CRLF)
	$g_hStep = TimerInit()
EndFunc   ;==>_Begin

; finish a step - failure counts as ERROR
Func _End($bOk, $iErr, $iExt, $sResult = "")
	Return __Finish($bOk, $iErr, $iExt, $sResult, False)
EndFunc   ;==>_End

; finish a step - failure only counts as WARNING
Func _EndWarn($bOk, $iErr, $iExt, $sResult = "")
	Return __Finish($bOk, $iErr, $iExt, $sResult, True)
EndFunc   ;==>_EndWarn

Func __Finish($bOk, $iErr, $iExt, $sResult, $bWarnOnly)
	Local $sTime = "(" & Round(TimerDiff($g_hStep)) & " ms)"
	If $bOk Then
		$g_iPass += 1
		_W("+        OK " & $sTime & ($sResult <> "" ? "  " & $sResult : "") & @CRLF)
		Return True
	EndIf
	Local $sPfx = ($bWarnOnly ? "-        " : "!        ")
	If $bWarnOnly Then
		$g_iWarn += 1
		_W($sPfx & "WARNING " & $sTime & ($sResult <> "" ? "  " & $sResult : "") & @CRLF)
	Else
		$g_iFail += 1
		_W($sPfx & "ERROR " & $sTime & ($sResult <> "" ? "  " & $sResult : "") & @CRLF)
	EndIf
	_W($sPfx & "  @error = " & $iErr & " (" & _ErrName($iErr) & ")   @extended = " & $iExt & @CRLF)
	If $iExt <> 0 Then _W($sPfx & "  COM-HRESULT: 0x" & Hex($iExt, 8) & "   COM text: " & _CCTaskLastError() & @CRLF)
	Return False
EndFunc   ;==>__Finish

Func _Summary()
	Local $iTotal = $g_iPass + $g_iFail + $g_iWarn
	_W(@CRLF & "> " & _Line("=") & @CRLF)
	_W("> SUMMARY: " & $iTotal & " checks in " & Round(TimerDiff($g_hTotal) / 1000, 1) & " s" & @CRLF)
	_W("+   OK:        " & $g_iPass & @CRLF)
	If $g_iWarn > 0 Then _W("-   Warnings:  " & $g_iWarn & @CRLF)
	If $g_iFail > 0 Then
		_W("!   Errors:    " & $g_iFail & @CRLF)
		_W("!   RESULT:    FAILED" & @CRLF)
	Else
		_W("+   RESULT:    ALL TESTS PASSED" & @CRLF)
	EndIf
	_W("> " & _Line("=") & @CRLF)
EndFunc   ;==>_Summary

Func _Line($sChar, $iLen = 90)
	If $iLen < 3 Then $iLen = 3
	Return StringReplace(StringFormat("%" & $iLen & "s", ""), " ", $sChar)
EndFunc   ;==>_Line

; UDF @error code as plain text
Func _ErrName($iErr)
	Switch $iErr
		Case $CCTASK_ERR_SUCCESS
			Return "no error"
		Case $CCTASK_ERR_PARAM
			Return "PARAM"
		Case $CCTASK_ERR_UNSUPPORTED
			Return "UNSUPPORTED"
		Case $CCTASK_ERR_CONNECT
			Return "CONNECT"
		Case $CCTASK_ERR_FOLDER
			Return "FOLDER"
		Case $CCTASK_ERR_TASK
			Return "TASK"
		Case $CCTASK_ERR_COM
			Return "COM"
		Case $CCTASK_ERR_TIMEOUT
			Return "TIMEOUT"
		Case $CCTASK_ERR_REGISTRY
			Return "REGISTRY"
	EndSwitch
	Return "unknown"
EndFunc   ;==>_ErrName

; task state as plain text
Func _StateName($iState)
	Switch $iState
		Case $CCTASK_STATE_DISABLED
			Return "1=Disabled"
		Case $CCTASK_STATE_QUEUED
			Return "2=Queued"
		Case $CCTASK_STATE_READY
			Return "3=Ready"
		Case $CCTASK_STATE_RUNNING
			Return "4=Running"
	EndSwitch
	Return $iState & "=Unknown"
EndFunc   ;==>_StateName

; LastTaskResult incl. hex and known codes
Func _ResultStr($iRes)
	If $iRes = "" Then Return "-"
	Local $s = $iRes & " (0x" & Hex($iRes, 8) & ")"
	Switch Hex($iRes, 8)
		Case "00000000"
			$s &= " = success"
		Case "00041303"
			$s &= " = has not run yet"
		Case "00041301"
			$s &= " = currently running"
		Case "00041306"
			$s &= " = terminated by user"
	EndSwitch
	Return $s
EndFunc   ;==>_ResultStr

; show an empty time value (no date) readably
Func _Never($v)
	Return ($v = "" ? "(never)" : $v)
EndFunc   ;==>_Never
