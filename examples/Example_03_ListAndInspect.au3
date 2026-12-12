; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Example 3 - list and inspect existing tasks (read only)
; -------------------------------------------------------
; Lists the tasks of some task folders as a table (state, next/last run, last result)
; and shows the details and the XML definition of one task. Nothing is changed, so no
; administrator rights are needed (some system tasks may only be visible to admins).
;
; Usage: Example_03_ListAndInspect.au3 [folder]   e.g.  "\Microsoft\Windows\Defrag"
; Shows: _CCTaskFolderExists, _CCTaskListNames, _CCTaskListInfo, _CCTaskGetInfo,
;        _CCTaskExportXml (without file -> returns the XML as a string)
; Run in SciTE with F5 - all output goes to the console.

#include "..\CCTaskPlanerUDF.au3"
#include "_ExampleCommon.au3"

_Out("> Example 3 - list and inspect tasks (CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")")
_Out("   Task Scheduler service running: " & _CCTaskSchedulerIsRunning())

; folders to list: the one from the command line, otherwise two common defaults
Global $aArgs = _Example_Args()
Global $aFolders[2] = ["\", "\Microsoft\Windows\Defrag"]
If UBound($aArgs) > 0 Then
	ReDim $aFolders[1]
	$aFolders[0] = $aArgs[0]
EndIf

Global $sFirstTask = "", $sFirstFolder = ""
For $sFolder In $aFolders
	_ListFolder($sFolder)
Next

; details + XML of the first task found
If $sFirstTask <> "" Then
	_Out("")
	_Out("> Details of '" & ($sFirstFolder = "\" ? "" : $sFirstFolder) & "\" & $sFirstTask & "' (_CCTaskGetInfo):")
	Local $aInfo = _CCTaskGetInfo($sFirstTask, $sFirstFolder)
	If @error Then
		_Out("!  " & _Example_Result(@error, @extended))
	Else
		_Out("   Name:            " & $aInfo[$CCTASK_INFO_NAME])
		_Out("   Path:            " & $aInfo[$CCTASK_INFO_PATH])
		_Out("   Enabled:         " & $aInfo[$CCTASK_INFO_ENABLED])
		_Out("   State:           " & _StateText($aInfo[$CCTASK_INFO_STATE]))
		_Out("   Last run:        " & _Never($aInfo[$CCTASK_INFO_LASTRUNTIME]))
		_Out("   Last result:     0x" & Hex($aInfo[$CCTASK_INFO_LASTRESULT], 8))
		_Out("   Next run:        " & _Never($aInfo[$CCTASK_INFO_NEXTRUNTIME]))
		_Out("   Missed runs:     " & $aInfo[$CCTASK_INFO_NUMBEROFMISSEDRUNS])
	EndIf

	; _CCTaskExportXml without a file name just returns the XML definition
	Local $sXml = _CCTaskExportXml($sFirstTask, $sFirstFolder)
	If Not @error Then
		_Out("")
		_Out("> XML definition (first 15 lines of " & StringLen($sXml) & " characters):")
		Local $aLines = StringSplit(StringStripCR($sXml), @LF)
		For $i = 1 To ($aLines[0] < 15 ? $aLines[0] : 15)
			_Out("   " & $aLines[$i])
		Next
	EndIf
EndIf
_Out("+ Example 3 finished")

; Lists the tasks of one folder as a table.
Func _ListFolder($sFolder)
	_Out("")
	If Not _CCTaskFolderExists($sFolder) Then
		_Out("-  Folder '" & $sFolder & "' does not exist (or is not accessible)")
		Return
	EndIf
	; include hidden tasks ($bHidden = True is the default)
	Local $aList = _CCTaskListInfo($sFolder, True)
	If @error Then
		_Out("!  Listing '" & $sFolder & "' failed: " & _Example_Result(@error, @extended))
		Return
	EndIf
	_Out("> Folder '" & $sFolder & "': " & $aList[0][0] & " task(s)")
	If $aList[0][0] = 0 Then Return
	_Out("   " & StringFormat("%-40s %-7s %-13s %-19s %s", "Name", "Enabled", "State", "Next run", "Last result"))
	For $i = 1 To $aList[0][0]
		_Out("   " & StringFormat("%-40s %-7s %-13s %-19s 0x%08X", StringLeft($aList[$i][$CCTASK_COL_NAME], 40), _
				$aList[$i][$CCTASK_COL_ENABLED], _StateText($aList[$i][$CCTASK_COL_STATE]), _
				_Never($aList[$i][$CCTASK_COL_NEXTRUN]), $aList[$i][$CCTASK_COL_LASTRESULT]))
	Next
	If $sFirstTask = "" Then
		$sFirstTask = $aList[1][$CCTASK_COL_NAME]
		$sFirstFolder = $sFolder
	EndIf
EndFunc   ;==>_ListFolder

; State number -> text (see $CCTASK_STATE_*)
Func _StateText($iState)
	Switch $iState
		Case $CCTASK_STATE_DISABLED
			Return "disabled"
		Case $CCTASK_STATE_QUEUED
			Return "queued"
		Case $CCTASK_STATE_READY
			Return "ready"
		Case $CCTASK_STATE_RUNNING
			Return "running"
	EndSwitch
	Return "unknown"
EndFunc   ;==>_StateText

Func _Never($sTime)
	Return ($sTime = "" ? "(never)" : $sTime)
EndFunc   ;==>_Never
