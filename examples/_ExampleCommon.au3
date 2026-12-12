#include-once

; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Small helper shared by the example scripts - NOT part of the UDF itself.
;
;   _Out($sText)              writes a line to the console (SciTE: F5)
;   _Example_RequireAdmin()   restarts the example elevated if it lacks admin rights
;   _Example_Args()           command line arguments (without the internal /elevated flag)
;
; Why not simply #RequireAdmin? Creating or changing tasks may require administrator rights
; (e.g. on Windows 11). With #RequireAdmin, AutoIt restarts the script as a new elevated
; process whose console output does not reach the SciTE console. This helper starts the
; elevated child itself, lets it write into a temp log and prints that log here afterwards.
;
; In SciTE, lines starting with "+" are green, "!" red, "-" orange and ">" blue.

#include "..\CCTaskPlanerUDF.au3"

Global $__g_bExampleChild = ($CmdLine[0] >= 1 And $CmdLine[$CmdLine[0]] = "/elevated")
Global $__g_sExampleLog = @TempDir & "\" & StringTrimRight(@ScriptName, 4) & "_elevated.log"

; Writes one line to the console (or to the temp log in the elevated child process).
Func _Out($sText = "")
	If $__g_bExampleChild Then
		FileWrite($__g_sExampleLog, $sText & @CRLF)
	Else
		ConsoleWrite($sText & @CRLF)
	EndIf
EndFunc   ;==>_Out

; Restarts the running example with administrator rights (UAC) if necessary, prints the
; output of the elevated run to the console and exits with its exit code.
; Returns immediately if the script already runs elevated.
Func _Example_RequireAdmin()
	If IsAdmin() Or $__g_bExampleChild Then Return
	ConsoleWrite("-  No administrator rights - restarting elevated (UAC), output follows ..." & @CRLF)
	FileDelete($__g_sExampleLog)
	Local $sArgs = ""
	For $i = 1 To $CmdLine[0]
		$sArgs &= ' "' & $CmdLine[$i] & '"'
	Next
	$sArgs &= " /elevated"
	If Not @Compiled Then $sArgs = '"' & @ScriptFullPath & '"' & $sArgs
	Local $iRc = ShellExecuteWait(@AutoItExe, $sArgs, @ScriptDir, "runas")
	If @error Then
		ConsoleWrite("!  Elevated start failed (UAC declined?) - continuing WITHOUT admin rights" & @CRLF)
		Return
	EndIf
	ConsoleWrite(FileRead($__g_sExampleLog))
	FileDelete($__g_sExampleLog)
	Exit $iRc
EndFunc   ;==>_Example_RequireAdmin

; Returns the command line arguments as a 0-based array, without the internal /elevated flag.
Func _Example_Args()
	Local $iCount = $CmdLine[0] - ($__g_bExampleChild ? 1 : 0)
	If $iCount < 1 Then
		Local $aNone[0]
		Return $aNone
	EndIf
	Local $aArgs[$iCount]
	For $i = 1 To $iCount
		$aArgs[$i - 1] = $CmdLine[$i]
	Next
	Return $aArgs
EndFunc   ;==>_Example_Args

; Formats the result of a UDF call: "OK" or the error details incl. the COM error text.
; Pass @error and @extended captured RIGHT after the call (AutoIt resets them on function entry).
Func _Example_Result($iErr, $iExt)
	If $iErr = 0 Then Return "OK"
	Local $s = "FAILED - @error = " & $iErr
	If $iExt <> 0 Then $s &= ", HRESULT 0x" & Hex($iExt, 8) & ": " & _CCTaskLastError()
	Return $s
EndFunc   ;==>_Example_Result
