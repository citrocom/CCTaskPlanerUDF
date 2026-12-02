#AutoIt3Wrapper_Res_requestedExecutionLevel=asInvoker

; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Test script for the compatibility layer taskplanerCOM.au3 (old _Task* API).
; Output to the console only (SciTE: F5) - no dialog boxes.
; Sequence and calls match the original test of the old taskplanerCOM UDF; additional
; negative tests check the old return conventions in case of errors.
; Exit code 0 = all OK, 1 = at least one failure.
;
; Colors in SciTE:  "+" green = OK   "!" red = error   "-" orange = warning/info   ">" blue = step
; Rights: creating tasks requires administrator rights depending on the system. The script
;         then restarts itself elevated; the output still appears here.

#include "taskplanerCOM.au3"

Global $g_sName1 = "Testname1"
Global $g_sName2 = "Testname2"
Global $g_sFolder1 = "testfolder1"
Global $g_sFolder2 = "testfolder2"
Global $g_sFull = $g_sFolder1 & "\" & $g_sFolder2

Global $g_iStep = 0, $g_iPass = 0, $g_iFail = 0, $g_iWarn = 0
Global $g_hStep = 0, $g_hTotal = 0
Global $g_v, $g_e, $g_x

Global $g_bChild = ($CmdLine[0] >= 1 And $CmdLine[1] = "/elevated")
Global $g_sLog = @TempDir & "\taskplanerCOMtest_elevated.log"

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
	_Head("taskplanerCOM - compatibility test (version " & $taskplanerudfcom_version & ", internally CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")")
	_Info("Start:       " & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
	_Info("AutoIt:      " & @AutoItVersion & (@AutoItX64 ? " (x64)" : " (x86)"))
	_Info("System:      " & @OSVersion & " Build " & @OSBuild & " " & @OSArch)
	_Info("User:        " & @LogonDomain & "\" & @UserName & "   Admin: " & (IsAdmin() ? "yes" : "no"))
	_Info("Test folder: \" & $g_sFull)

	; ------------------------------------------------------------------------------------
	_Section("0. Platform / service")
	_Begin("_TaskIsValidPlatfrom()", "expects 1")
	$g_v = _TaskIsValidPlatfrom()
	_End(($g_v = 1), 0, 0, "Return: " & $g_v)

	_Begin("_TaskSchedulerAutostart()", "expects 1")
	$g_v = _TaskSchedulerAutostart()
	_End(($g_v = 1), 0, 0, "Return: " & $g_v)

	_Section("Preparation: leftovers of earlier test runs")
	If _CCTaskFolderExists($g_sFolder1) Then
		_Begin("_CCTaskFolderDelete('" & $g_sFolder1 & "', True)", "folder still exists from an earlier run - removing it recursively")
		$g_v = _CCTaskFolderDelete($g_sFolder1, True)
		$g_e = @error
		$g_x = @extended
		_EndWarn($g_v, $g_e, $g_x, "old test folder removed")
	Else
		_Info("no leftovers found")
	EndIf

	; ------------------------------------------------------------------------------------
	_Section("1. Folders (as in the original test)")
	_Begin("_TaskFolderCreate('" & $g_sFolder1 & "')", "expects 1")
	$g_v = _TaskFolderCreate($g_sFolder1)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskFolderCreate('" & $g_sFull & "')", "expects 1")
	$g_v = _TaskFolderCreate($g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskFolderExists('" & $g_sFull & "')", "expects 1")
	$g_v = _TaskFolderExists($g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	; ------------------------------------------------------------------------------------
	_Section("2. Create tasks (same parameters as in the original test)")
	_Begin("_TaskCreate('" & $g_sFull & "\" & $g_sName1 & "', ...)", "Trigger=3 (weekly)  Start=2011-03-30T08:00:00  DaysOfWeek=2  LogonType=3  expects 1")
	$g_v = _TaskCreate($g_sFull & "\" & $g_sName1, "Description of this Task", 3, "2011-03-30T08:00:00", "", 2, 1, 1, 1, 1, "PT1H", False, 3, 0, "", "", '"c:\windows\system32\notepad.exe"', "", "", False)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskCreate('" & $g_sFull & "\" & $g_sName2 & "', ...)", "expects 1")
	$g_v = _TaskCreate($g_sFull & "\" & $g_sName2, "Description of this Task", 3, "2011-03-30T08:00:00", "", 2, 1, 1, 1, 1, "PT1H", False, 3, 0, "", "", '"c:\windows\system32\notepad.exe"', "", "", False)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	; ------------------------------------------------------------------------------------
	_Section("3. Start / status / stop")
	_Begin("_TaskStart('" & $g_sName2 & "', '" & $g_sFull & "')", "expects 1")
	$g_v = _TaskStart($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	Sleep(1500)
	_Begin("_TaskIsRunning('" & $g_sName2 & "', '" & $g_sFull & "')", "1 = running, 2 = not running, 0 = error (after waiting 1.5 s)")
	$g_v = _TaskIsRunning($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1 Or $g_v = 2), $g_e, $g_x, "Return: " & $g_v & ($g_v = 1 ? " (running)" : ($g_v = 2 ? " (not running)" : " (error)")))

	_Begin("_TaskStop('" & $g_sName2 & "', '" & $g_sFull & "')", "expects 1 (waits up to 50 s for the end)")
	$g_v = _TaskStop($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_EndWarn(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	; ------------------------------------------------------------------------------------
	_Section("4. List / existence")
	_Begin("_TaskListAll('" & $g_sFull & "', 1)", "expects @error = 0 and both names")
	$g_v = _TaskListAll($g_sFull, 1)
	$g_e = @error
	$g_x = @extended
	_End(($g_e = 0 And StringInStr("|" & $g_v & "|", "|" & $g_sName1 & "|") And StringInStr("|" & $g_v & "|", "|" & $g_sName2 & "|")), $g_e, $g_x, "Return: '" & $g_v & "'")

	_Begin("_TaskExists('" & $g_sName2 & "', '" & $g_sFull & "')", "expects 1 and @error = 0")
	$g_v = _TaskExists($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1 And $g_e = 0), $g_e, $g_x, "Return: " & $g_v)

	; ------------------------------------------------------------------------------------
	_Section("5. Disable / enable")
	_Begin("_TaskDisable('" & $g_sName2 & "', '" & $g_sFull & "')", "expects 1 and @error = 0")
	$g_v = _TaskDisable($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1 And $g_e = 0), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskIsEnabled('" & $g_sName2 & "', '" & $g_sFull & "')", "expects False and @error = 0")
	$g_v = _TaskIsEnabled($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_e = 0 And Not $g_v), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskEnable('" & $g_sName2 & "', '" & $g_sFull & "')", "expects 1 and @error = 0")
	$g_v = _TaskEnable($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1 And $g_e = 0), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskIsEnabled('" & $g_sName2 & "', '" & $g_sFull & "')", "expects True and @error = 0")
	$g_v = _TaskIsEnabled($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_e = 0 And $g_v), $g_e, $g_x, "Return: " & $g_v)

	; ------------------------------------------------------------------------------------
	_Section("6. Negative tests (old return conventions in case of errors)")
	_Begin("_TaskExists('DoesNotExist', '" & $g_sFull & "')", "expects 0 and @error = 1")
	$g_v = _TaskExists("DoesNotExist", $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 0 And $g_e = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskDisable('DoesNotExist', '" & $g_sFull & "')", "expects 0 and @error = 1")
	$g_v = _TaskDisable("DoesNotExist", $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 0 And $g_e = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskIsRunning('DoesNotExist', '" & $g_sFull & "')", "expects 0")
	$g_v = _TaskIsRunning("DoesNotExist", $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 0), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskFolderExists('FolderDoesNotExist')", "expects 0")
	$g_v = _TaskFolderExists("FolderDoesNotExist")
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 0), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskFolderCreate('" & $g_sFolder1 & "')", "folder already exists -> expects 0 and @error = 1 (like the old UDF)")
	$g_v = _TaskFolderCreate($g_sFolder1)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 0 And $g_e = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskListAll('FolderDoesNotExist')", "expects 'Error found' and @error = 1")
	$g_v = _TaskListAll("FolderDoesNotExist")
	$g_e = @error
	$g_x = @extended
	_End(($g_v = "Error found" And $g_e = 1), $g_e, $g_x, "Return: '" & $g_v & "'")

	; ------------------------------------------------------------------------------------
	_Section("7. Cleanup (as in the original test)")
	_Begin("_TaskDelete('" & $g_sName1 & "', '" & $g_sFull & "')", "expects 1")
	$g_v = _TaskDelete($g_sName1, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskDelete('" & $g_sName2 & "', '" & $g_sFull & "')", "expects 1")
	$g_v = _TaskDelete($g_sName2, $g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskFolderDelete('" & $g_sFull & "')", "expects 1")
	$g_v = _TaskFolderDelete($g_sFull)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskFolderDelete('" & $g_sFolder1 & "')", "expects 1")
	$g_v = _TaskFolderDelete($g_sFolder1)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 1), $g_e, $g_x, "Return: " & $g_v)

	_Begin("_TaskFolderExists('" & $g_sFolder1 & "')", "expects 0 (completely cleaned up)")
	$g_v = _TaskFolderExists($g_sFolder1)
	$g_e = @error
	$g_x = @extended
	_End(($g_v = 0), $g_e, $g_x, "Return: " & $g_v)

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

Func _Begin($sStep, $sDetail = "")
	$g_iStep += 1
	_W(">  " & StringFormat("[%02d] ", $g_iStep) & $sStep & @CRLF)
	If $sDetail <> "" Then _W("         " & $sDetail & @CRLF)
	$g_hStep = TimerInit()
EndFunc   ;==>_Begin

Func _End($bOk, $iErr, $iExt, $sResult = "")
	Return __Finish($bOk, $iErr, $iExt, $sResult, False)
EndFunc   ;==>_End

Func _EndWarn($bOk, $iErr, $iExt, $sResult = "")
	Return __Finish($bOk, $iErr, $iExt, $sResult, True)
EndFunc   ;==>_EndWarn

Func __Finish($bOk, $iErr, $iExt, $sResult, $bWarnOnly)
	Local $sTime = "(" & Round(TimerDiff($g_hStep)) & " ms)"
	Local $sRes = ($sResult <> "" ? "  " & $sResult : "")
	If $bOk Then
		$g_iPass += 1
		_W("+        OK " & $sTime & $sRes & "   [@error=" & $iErr & "]" & @CRLF)
		Return True
	EndIf
	Local $sPfx = ($bWarnOnly ? "-        " : "!        ")
	If $bWarnOnly Then
		$g_iWarn += 1
		_W($sPfx & "WARNING " & $sTime & $sRes & @CRLF)
	Else
		$g_iFail += 1
		_W($sPfx & "ERROR " & $sTime & $sRes & @CRLF)
	EndIf
	_W($sPfx & "  @error = " & $iErr & "   @extended = " & $iExt & @CRLF)
	; details of the last COM error from the underlying CCTaskPlanerUDF
	Local $sCom = _CCTaskLastError()
	Local $iCom = @extended
	If $iCom <> 0 Then _W($sPfx & "  last COM error: 0x" & Hex($iCom, 8) & "   " & $sCom & @CRLF)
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
