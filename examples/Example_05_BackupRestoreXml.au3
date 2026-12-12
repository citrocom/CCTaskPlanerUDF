; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Example 5 - back up and restore tasks as XML
; --------------------------------------------
; 1. creates two demo tasks in "\CCTaskPlanerExamples\Source"
; 2. exports every task of that folder to an XML file (backup)
; 3. imports the XML files into "\CCTaskPlanerExamples\Restored" (restore / clone)
; 4. compares both folders and removes everything again
;
; The XML files are the same format as "Export..." in taskschd.msc and can also be
; imported there (or with schtasks /create /xml). Typical uses: backing up tasks before
; changes, copying tasks to other computers, keeping task definitions in version control.
;
; Shows: _CCTaskListNames, _CCTaskExportXml (to file), _CCTaskImportXml (from file),
;        _CCTaskFolderCreate, _CCTaskFolderDelete (recursive)
; Run in SciTE with F5 - all output goes to the console.

#include "..\CCTaskPlanerUDF.au3"
#include "_ExampleCommon.au3"

_Example_RequireAdmin()

Global Const $sSource = "CCTaskPlanerExamples\Source"
Global Const $sTarget = "CCTaskPlanerExamples\Restored"
Global Const $sBackupDir = @ScriptDir & "\Example05_Backup"
Global Const $sProgram = '"' & @SystemDir & '\notepad.exe"'

_Out("> Example 5 - backup / restore as XML (CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")")

; --- 1. demo tasks -------------------------------------------------------------------
_CCTaskCreateEx($sSource, "Backup_Daily", "Example 5 - daily", $CCTASK_TRIGGER_DAILY, "2027-01-01T02:00:00", "", _
		0, 0, 0, 0, 1, "", False, $CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", $sProgram)
_Out("   Create Source\Backup_Daily:   " & _Example_Result(@error, @extended))
_CCTaskCreateEx($sSource, "Backup_Weekly", "Example 5 - weekly", $CCTASK_TRIGGER_WEEKLY, "2027-01-03T03:00:00", "", _
		1, 0, 0, 0, 0, "", False, $CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", $sProgram)
_Out("   Create Source\Backup_Weekly:  " & _Example_Result(@error, @extended))

; --- 2. export every task of the folder ------------------------------------------------
DirCreate($sBackupDir)
Local $aNames = _CCTaskListNames($sSource)
If @error Then
	_Out("! listing the source folder failed - " & _Example_Result(@error, @extended))
	Exit 1
EndIf
_Out("")
_Out("> Export " & $aNames[0] & " task(s) to " & $sBackupDir)
For $i = 1 To $aNames[0]
	Local $sFile = $sBackupDir & "\" & $aNames[$i] & ".xml"
	Local $sXml = _CCTaskExportXml($aNames[$i], $sSource, $sFile) ; writes the file, returns the XML
	Local $iErr = @error, $iExt = @extended
	_Out("   " & StringFormat("%-16s", $aNames[$i]) & " -> " & $aNames[$i] & ".xml  " & _
			($iErr ? _Example_Result($iErr, $iExt) : "OK (" & StringLen($sXml) & " characters)"))
Next

; --- 3. import the XML files into another folder ---------------------------------------
; _CCTaskImportXml expects the target folder to exist -> create it first
_CCTaskFolderCreate($sTarget)
_Out("")
_Out("> Import from the XML files into \" & $sTarget)
Local $hSearch = FileFindFirstFile($sBackupDir & "\*.xml")
If $hSearch <> -1 Then
	While 1
		Local $sXmlFile = FileFindNextFile($hSearch)
		If @error Then ExitLoop
		Local $sName = StringTrimRight($sXmlFile, 4) ; task name = file name without ".xml"
		; parameters: name, XML string or file, folder [, user, password, logon type, flags]
		_CCTaskImportXml($sName, $sBackupDir & "\" & $sXmlFile, $sTarget)
		Local $iImpErr = @error, $iImpExt = @extended ; save first - StringFormat() resets @error
		_Out("   " & StringFormat("%-20s", $sXmlFile) & " -> " & _Example_Result($iImpErr, $iImpExt))
	WEnd
	FileClose($hSearch)
EndIf

; --- 4. compare both folders -----------------------------------------------------------
_Out("")
_Out("> Comparison")
Local $aSrc = _CCTaskListInfo($sSource), $aDst = _CCTaskListInfo($sTarget)
For $i = 1 To $aSrc[0][0]
	Local $sDstNext = "(missing)"
	For $j = 1 To $aDst[0][0]
		If $aDst[$j][$CCTASK_COL_NAME] = $aSrc[$i][$CCTASK_COL_NAME] Then $sDstNext = $aDst[$j][$CCTASK_COL_NEXTRUN]
	Next
	_Out("   " & StringFormat("%-16s next run: source %-19s  restored %s", $aSrc[$i][$CCTASK_COL_NAME], _
			$aSrc[$i][$CCTASK_COL_NEXTRUN], $sDstNext))
Next

; --- cleanup -------------------------------------------------------------------------
_CCTaskFolderDelete("CCTaskPlanerExamples", True)
_Out("")
_Out("   Delete \CCTaskPlanerExamples recursively: " & _Example_Result(@error, @extended))
DirRemove($sBackupDir, 1)
_Out("   Delete backup folder:                     " & (FileExists($sBackupDir) ? "FAILED" : "OK"))
_Out("+ Example 5 finished")
