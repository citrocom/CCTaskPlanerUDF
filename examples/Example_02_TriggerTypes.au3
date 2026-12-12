; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Example 2 - trigger types
; -------------------------
; Creates one task per trigger type in "\CCTaskPlanerExamples\Triggers", lists them with
; their next run time and removes the whole folder again.
;
; Shows how the scheduling parameters of _CCTaskCreateEx are used:
;   - one-time, daily, every n days, weekly (several days), monthly (incl. last day),
;     monthly by day of week ("first Monday"), repetition within a day, logon trigger
;   - the bit masks for days of week / days of month / months / weeks of month
; Run in SciTE with F5 - all output goes to the console.

#include "..\CCTaskPlanerUDF.au3"
#include "_ExampleCommon.au3"

_Example_RequireAdmin()

Global Const $sFolder = "CCTaskPlanerExamples\Triggers"
Global Const $sProgram = '"' & @SystemDir & '\notepad.exe"'
Global $bCleanup = True ; set to False to keep the tasks and inspect them in taskschd.msc

; Bit masks (can be combined by adding them)
Global Const $DOW_SUN = 1, $DOW_MON = 2, $DOW_TUE = 4, $DOW_WED = 8, $DOW_THU = 16, $DOW_FRI = 32, $DOW_SAT = 64
Global Const $DOM_1ST = 1, $DOM_15TH = 16384, $DOM_LAST = 2147483648 ; day n = 2^(n-1), "last day" = bit 31
Global Const $MONTHS_ALL = 4095                                       ; Jan=1, Feb=2, Mar=4 ... Dec=2048
Global Const $MONTHS_QUARTER = 1 + 8 + 64 + 512                        ; Jan, Apr, Jul, Oct
Global Const $WEEK_FIRST = 1, $WEEK_LAST = 32                           ; 1st=1, 2nd=2, 3rd=4, 4th=8, 5th=16, last=32

_Out("> Example 2 - trigger types (CCTaskPlanerUDF " & $CCTASKPLANER_UDF_VERSION & ")")

; ----------------------------------------------------------------------------------------
; Parameter order of _CCTaskCreateEx (scheduling part):
;   $iTriggerEvent, $sStartTrigger, $sEndTrigger,
;   $iDaysOfWeek, $iDaysOfMonth, $iMonthOfYear, $iWeeksOfMonth, $iDaysInterval,
;   $sInterval, $bRepetitionEnabled
; Values that do not apply to a trigger type are ignored (pass 0 / "").
; ----------------------------------------------------------------------------------------

; once, at a fixed point in time (with an end date after which the trigger expires)
_Create("01_Once", "once on 2027-03-01 at 09:30", _
		$CCTASK_TRIGGER_TIME, "2027-03-01T09:30:00", "2027-03-02T00:00:00", 0, 0, 0, 0, 0, "", False)

; daily at 07:00
_Create("02_Daily", "every day at 07:00", _
		$CCTASK_TRIGGER_DAILY, "2027-01-01T07:00:00", "", 0, 0, 0, 0, 1, "", False)

; every 3 days at 22:00 ($iDaysInterval = 3)
_Create("03_Every3Days", "every 3 days at 22:00", _
		$CCTASK_TRIGGER_DAILY, "2027-01-01T22:00:00", "", 0, 0, 0, 0, 3, "", False)

; weekly on Monday and Friday at 06:30
_Create("04_WeeklyMonFri", "Monday + Friday at 06:30", _
		$CCTASK_TRIGGER_WEEKLY, "2027-01-04T06:30:00", "", $DOW_MON + $DOW_FRI, 0, 0, 0, 0, "", False)

; monthly on the 1st, the 15th and the last day of every month at 18:00
_Create("05_Monthly", "1st, 15th and last day of every month at 18:00", _
		$CCTASK_TRIGGER_MONTHLY, "2027-01-01T18:00:00", "", 0, $DOM_1ST + $DOM_15TH + $DOM_LAST, $MONTHS_ALL, 0, 0, "", False)

; monthly by day of week: first Monday of January, April, July and October at 08:00
_Create("06_FirstMondayQuarter", "first Monday of each quarter at 08:00", _
		$CCTASK_TRIGGER_MONTHLYDOW, "2027-01-04T08:00:00", "", $DOW_MON, 0, $MONTHS_QUARTER, $WEEK_FIRST, 0, "", False)

; daily at 08:00, then repeated every 15 minutes for 10 hours (until 18:00)
; $sInterval / $sDuration use the ISO 8601 duration format: PT15M = 15 minutes, PT10H = 10 hours
_Create("07_Every15MinOfficeHours", "daily 08:00-18:00, every 15 minutes", _
		$CCTASK_TRIGGER_DAILY, "2027-01-01T08:00:00", "", 0, 0, 0, 0, 1, "PT15M", True, "PT10H")

; at logon (of any user) - logon/boot triggers always require admin rights
_Create("08_AtLogon", "at user logon", _
		$CCTASK_TRIGGER_LOGON, "", "", 0, 0, 0, 0, 0, "", False)

; ----------------------------------------------------------------------------------------
; Show the result: all tasks of the folder with their next run time
; ----------------------------------------------------------------------------------------
_Out("")
_Out("> Tasks in \" & $sFolder & ":")
Local $aList = _CCTaskListInfo($sFolder)
If @error Then
	_Out("! listing failed: " & _Example_Result(@error, @extended))
Else
	For $i = 1 To $aList[0][0]
		_Out("   " & StringFormat("%-26s", $aList[$i][$CCTASK_COL_NAME]) & " next run: " & _
				($aList[$i][$CCTASK_COL_NEXTRUN] = "" ? "(event based / none)" : $aList[$i][$CCTASK_COL_NEXTRUN]))
	Next
EndIf
_Out("")
If Not $bCleanup Then _Out("-  Tasks kept - inspect them in taskschd.msc, then delete \CCTaskPlanerExamples.")

; ----------------------------------------------------------------------------------------
; Cleanup: delete the folder including all tasks in one call (recursive)
; ----------------------------------------------------------------------------------------
If $bCleanup Then
	_CCTaskFolderDelete("CCTaskPlanerExamples", True)
	_Out("   Delete \CCTaskPlanerExamples recursively: " & _Example_Result(@error, @extended))
EndIf
_Out("+ Example 2 finished")

; Creates one example task and prints the result.
Func _Create($sName, $sText, $iTrigger, $sStart, $sEnd, $iDow, $iDom, $iMonths, $iWeeks, $iDaysInterval, $sInterval, $bRepeat, $sDuration = "")
	_CCTaskCreateEx($sFolder, $sName, "CCTaskPlanerUDF example 2 - " & $sText, _
			$iTrigger, $sStart, $sEnd, $iDow, $iDom, $iMonths, $iWeeks, $iDaysInterval, $sInterval, $bRepeat, _
			$CCTASK_LOGON_INTERACTIVE_TOKEN, $CCTASK_RUNLEVEL_LUA, "", "", $sProgram, _
			"", "", True, True, 0, False, False, False, False, False, "P1D", 5, $sDuration)
	Local $iErr = @error, $iExt = @extended ; save first - StringFormat() below would reset @error
	_Out("   " & StringFormat("%-26s", $sName) & StringFormat("%-48s", $sText) & _Example_Result($iErr, $iExt))
EndFunc   ;==>_Create
