#include-once

; SPDX-FileCopyrightText: (c) 2026 Markus Debus, CITRO Computer
; SPDX-License-Identifier: GPL-3.0-or-later
; Additional term under GPL-3.0 section 7(b): attribution of the author/project is required.
; See LICENSE and NOTICE in the project.

; ============================================================================================
; Title .........: CCTaskPlanerUDF
; AutoIt Version : 3.3.14.5 or newer recommended
; Description ...: Modern UDF for the Windows Task Scheduler 2.0 COM interface
;                  (Schedule.Service). Manages tasks and task folders: create, delete,
;                  start, stop, enable/disable, query, list and XML export/import.
; Author ........: Markus Debus (CITRO Computer)
; History .......: successor of the author's own taskplanerCOM UDF (AutoIt forum user
;                  allow2010), which built on prior work by Veronesi
;                  http://www.autoitscript.com/forum/topic/135994-taskplanner-udf/
; Remarks .......: This is a UDF (#include-once) and is not compiled on its own.
;                  Version directives (Res_FileVersion/Res_ProductVersion etc.) belong in
;                  the compiled main program that includes this UDF - not here.
;                  Creating/changing tasks may require administrator rights depending on
;                  the system (e.g. Windows 11); RunLevel=1 and Boot/Logon triggers always
;                  do (#RequireAdmin or #AutoIt3Wrapper_Res_requestedExecutionLevel=requireAdministrator).
; COM errors ....: This UDF registers a LOCAL COM error handler per call and releases it
;                  when the function returns. No global handler stays active (unlike the
;                  old comerrorhandler.au3, which is no longer required).
; ============================================================================================

; -------------------------------------------------------------------------------------------
; UDF version constant (can be queried by the main program)
; -------------------------------------------------------------------------------------------
Global Const $CCTASKPLANER_UDF_VERSION = "1.0.1"

; -------------------------------------------------------------------------------------------
; Error codes (returned via @error)
; -------------------------------------------------------------------------------------------
Global Const $CCTASK_ERR_SUCCESS     = 0 ; no error
Global Const $CCTASK_ERR_PARAM       = 1 ; invalid parameter
Global Const $CCTASK_ERR_UNSUPPORTED = 2 ; operating system does not support Task Scheduler 2.0
Global Const $CCTASK_ERR_CONNECT     = 3 ; connecting to the Task Scheduler service failed
Global Const $CCTASK_ERR_FOLDER      = 4 ; task folder not found / not accessible
Global Const $CCTASK_ERR_TASK        = 5 ; task not found
Global Const $CCTASK_ERR_COM         = 6 ; other COM error (HRESULT in @extended)
Global Const $CCTASK_ERR_TIMEOUT     = 7 ; timeout (e.g. while stopping)
Global Const $CCTASK_ERR_REGISTRY    = 8 ; registry access failed

; -------------------------------------------------------------------------------------------
; Trigger types (TASK_TRIGGER_TYPE2) - see _CCTaskCreate
; -------------------------------------------------------------------------------------------
Global Const $CCTASK_TRIGGER_EVENT                = 0
Global Const $CCTASK_TRIGGER_TIME                 = 1
Global Const $CCTASK_TRIGGER_DAILY                = 2
Global Const $CCTASK_TRIGGER_WEEKLY               = 3
Global Const $CCTASK_TRIGGER_MONTHLY              = 4
Global Const $CCTASK_TRIGGER_MONTHLYDOW           = 5
Global Const $CCTASK_TRIGGER_IDLE                 = 6
Global Const $CCTASK_TRIGGER_REGISTRATION         = 7
Global Const $CCTASK_TRIGGER_BOOT                 = 8 ; requires admin rights
Global Const $CCTASK_TRIGGER_LOGON                = 9 ; requires admin rights
Global Const $CCTASK_TRIGGER_SESSION_STATE_CHANGE = 11 ; requires admin rights

; -------------------------------------------------------------------------------------------
; Task state (TASK_STATE)
; -------------------------------------------------------------------------------------------
Global Const $CCTASK_STATE_UNKNOWN  = 0
Global Const $CCTASK_STATE_DISABLED = 1
Global Const $CCTASK_STATE_QUEUED   = 2
Global Const $CCTASK_STATE_READY    = 3
Global Const $CCTASK_STATE_RUNNING  = 4

; -------------------------------------------------------------------------------------------
; Logon type (TASK_LOGON_TYPE)
; -------------------------------------------------------------------------------------------
Global Const $CCTASK_LOGON_NONE              = 0
Global Const $CCTASK_LOGON_PASSWORD          = 1 ; password is stored
Global Const $CCTASK_LOGON_S4U               = 2 ; local resources only, no password
Global Const $CCTASK_LOGON_INTERACTIVE_TOKEN = 3 ; user must be logged on
Global Const $CCTASK_LOGON_GROUP             = 4
Global Const $CCTASK_LOGON_SERVICE_ACCOUNT   = 5

; -------------------------------------------------------------------------------------------
; Run level (TASK_RUNLEVEL)
; -------------------------------------------------------------------------------------------
Global Const $CCTASK_RUNLEVEL_LUA     = 0 ; normal rights
Global Const $CCTASK_RUNLEVEL_HIGHEST = 1 ; highest rights (admin required)

; -------------------------------------------------------------------------------------------
; Creation flags (TASK_CREATION)
; -------------------------------------------------------------------------------------------
Global Const $CCTASK_CREATE           = 2
Global Const $CCTASK_UPDATE           = 4
Global Const $CCTASK_CREATE_OR_UPDATE = 6

; -------------------------------------------------------------------------------------------
; Field indices for _CCTaskGetInfo (1D array)
; -------------------------------------------------------------------------------------------
Global Enum $CCTASK_INFO_NAME, $CCTASK_INFO_PATH, $CCTASK_INFO_ENABLED, $CCTASK_INFO_STATE, _
		$CCTASK_INFO_LASTRUNTIME, $CCTASK_INFO_LASTRESULT, $CCTASK_INFO_NEXTRUNTIME, _
		$CCTASK_INFO_NUMBEROFMISSEDRUNS, $CCTASK_INFO_MAX

; -------------------------------------------------------------------------------------------
; Column indices for _CCTaskListInfo (2D array, [0][0] holds the row count)
; -------------------------------------------------------------------------------------------
Global Enum $CCTASK_COL_NAME, $CCTASK_COL_ENABLED, $CCTASK_COL_STATE, $CCTASK_COL_LASTRUN, _
		$CCTASK_COL_LASTRESULT, $CCTASK_COL_NEXTRUN, $CCTASK_COL_COUNT

; -------------------------------------------------------------------------------------------
; Internal state of the COM error handler (do not use from outside)
; -------------------------------------------------------------------------------------------
Global $__g_bCCTask_ComError     = False
Global $__g_iCCTask_ComErrNumber = 0
Global $__g_sCCTask_ComErrDesc   = ""

; ###########################################################################################
; Internal helpers
; ###########################################################################################

; COM error handler: only sets flags/info, does NOT abort the script
Func __CCTask_ComErrHandler($oError)
	$__g_bCCTask_ComError = True
	Local $iNum = Number($oError.number)
	Local $iRet = Number($oError.retcode)
	; With DISP_E_EXCEPTION (0x80020009) this is only a wrapper code - the actual
	; error code of the COM server is in .retcode, the text (if any) in .description.
	If $iNum = -2147352567 And $iRet <> 0 Then $iNum = $iRet
	$__g_iCCTask_ComErrNumber = $iNum
	Local $sDesc = StringStripWS($oError.description, 3)
	Local $sWin = StringStripWS($oError.windescription, 3)
	If $sDesc = "" Then
		$sDesc = $sWin
	ElseIf $sWin <> "" And $sWin <> $sDesc Then
		$sDesc &= " [" & $sWin & "]"
	EndIf
	; append plain text for common codes
	Switch $iNum
		Case -2147024891 ; 0x80070005 E_ACCESSDENIED
			$sDesc &= " - access denied"
			If Not IsAdmin() Then $sDesc &= " (process runs without administrator rights; creating/changing tasks may require elevation)"
		Case -2147024894, -2147024893 ; 0x80070002 / 0x80070003
			$sDesc &= " - not found"
		Case -2147024713 ; 0x800700B7
			$sDesc &= " - already exists"
	EndSwitch
	$__g_sCCTask_ComErrDesc = $sDesc
EndFunc   ;==>__CCTask_ComErrHandler

; Connect to the Task Scheduler service. Requires the error handler to be registered.
; Returns True on success and fills $oService (ByRef).
Func __CCTask_ServiceConnect(ByRef $oService)
	$__g_bCCTask_ComError = False
	$oService = ObjCreate("Schedule.Service")
	If Not IsObj($oService) Then Return False
	$oService.Connect()
	Return (Not $__g_bCCTask_ComError)
EndFunc   ;==>__CCTask_ServiceConnect

; Get a folder object. Returns True if the folder exists and is accessible.
Func __CCTask_GetFolder(ByRef $oService, $sFolder, ByRef $oFolder)
	If $sFolder = "" Then $sFolder = "\"
	$__g_bCCTask_ComError = False
	$oFolder = $oService.GetFolder($sFolder)
	Return ((Not $__g_bCCTask_ComError) And IsObj($oFolder))
EndFunc   ;==>__CCTask_GetFolder

; Get a task object. Returns True if the task exists.
Func __CCTask_GetTask(ByRef $oFolder, $sTaskName, ByRef $oTask)
	$__g_bCCTask_ComError = False
	$oTask = $oFolder.GetTask($sTaskName)
	Return ((Not $__g_bCCTask_ComError) And IsObj($oTask))
EndFunc   ;==>__CCTask_GetTask

; Format a COM date: AutoIt returns COM DATE values as "YYYYMMDDhhmmss".
; Returns "YYYY-MM-DD hh:mm:ss"; "" if there is no date (COM zero date 1899-12-30 = "never").
; Other values are returned unchanged.
Func __CCTask_FormatDate($vDate)
	Local $s = String($vDate)
	If $s = "" Or $s = "0" Then Return ""
	If Not StringRegExp($s, "^\d{14}$") Then Return $s
	If Number(StringLeft($s, 4)) < 1900 Then Return ""
	Return StringRegExpReplace($s, "^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})$", "$1-$2-$3 $4:$5:$6")
EndFunc   ;==>__CCTask_FormatDate

; Recursively remove folder contents (all tasks + subfolders) - for _CCTaskFolderDelete
Func __CCTask_PurgeFolder(ByRef $oService, $sFolder)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return
	Local $oTasks = $oFolder.GetTasks(1) ; including hidden tasks
	If IsObj($oTasks) Then
		Local $oT
		For $oT In $oTasks
			$oFolder.DeleteTask($oT.Name, 0)
		Next
	EndIf
	Local $oSub = $oFolder.GetFolders(0)
	If IsObj($oSub) Then
		Local $oF
		For $oF In $oSub
			__CCTask_PurgeFolder($oService, $sFolder & "\" & $oF.Name)
			$oFolder.DeleteFolder($oF.Name, 0)
		Next
	EndIf
EndFunc   ;==>__CCTask_PurgeFolder

; ###########################################################################################
; Platform / service functions
; ###########################################################################################

; ===========================================================================================
; _CCTaskIsSupported()
; Checks whether the OS provides the Task Scheduler 2.0 COM API (Vista/2008+).
; Return: True = supported, False = not supported (XP/2000/2003)
; ===========================================================================================
Func _CCTaskIsSupported()
	Switch @OSVersion
		Case "WIN_2000", "WIN_XP", "WIN_XPe", "WIN_2003"
			Return False
	EndSwitch
	Return True
EndFunc   ;==>_CCTaskIsSupported

; ===========================================================================================
; _CCTaskLastError()
; Returns the description of the last COM error that occurred in this UDF.
; Useful for diagnostics right after a failed call.
; Return: description (string); @extended = COM error number (HRESULT)
; ===========================================================================================
Func _CCTaskLastError()
	Return SetError(0, $__g_iCCTask_ComErrNumber, $__g_sCCTask_ComErrDesc)
EndFunc   ;==>_CCTaskLastError

; ===========================================================================================
; _CCTaskSchedulerAutostart()
; Checks whether the Task Scheduler service is set to start automatically.
; Return: True = start type "Automatic", False otherwise; @error = $CCTASK_ERR_REGISTRY
; ===========================================================================================
Func _CCTaskSchedulerAutostart()
	Local $iStart = RegRead("HKLM\SYSTEM\CurrentControlSet\Services\Schedule", "Start")
	If @error Then Return SetError($CCTASK_ERR_REGISTRY, 0, False)
	; 2 = Automatic, 3 = Manual, 4 = Disabled
	Return ($iStart = 2)
EndFunc   ;==>_CCTaskSchedulerAutostart

; ===========================================================================================
; _CCTaskSchedulerIsRunning()
; Checks via WMI whether the "Schedule" service is currently running.
; Return: True/False; @error = $CCTASK_ERR_COM on WMI error
; ===========================================================================================
Func _CCTaskSchedulerIsRunning()
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	$__g_bCCTask_ComError = False
	Local $oWMI = ObjGet("winmgmts:\\.\root\cimv2")
	If Not IsObj($oWMI) Or $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Local $oColl = $oWMI.ExecQuery("SELECT State FROM Win32_Service WHERE Name='Schedule'")
	If Not IsObj($oColl) Or $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Local $oSvc
	For $oSvc In $oColl
		Return (StringUpper($oSvc.State) = "RUNNING")
	Next
	Return False
EndFunc   ;==>_CCTaskSchedulerIsRunning

; ###########################################################################################
; Folder functions
; ###########################################################################################

; ===========================================================================================
; _CCTaskFolderExists($sFolder)
; Checks whether a task folder exists.
; Return: True/False. @error only on platform/connection errors (not for "does not exist").
; ===========================================================================================
Func _CCTaskFolderExists($sFolder)
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	Return __CCTask_GetFolder($oService, $sFolder, $oFolder)
EndFunc   ;==>_CCTaskFolderExists

; ===========================================================================================
; _CCTaskFolderCreate($sFolder [, $bRecursive = True])
; Creates a task folder. With $bRecursive, missing intermediate levels are created and
; existing levels are skipped (no error).
; Return: True; on failure False + @error
; ===========================================================================================
Func _CCTaskFolderCreate($sFolder, $bRecursive = True)
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sFolder = "" Or $sFolder = "\" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oRoot
	If Not __CCTask_GetFolder($oService, "\", $oRoot) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)

	If Not $bRecursive Then
		$__g_bCCTask_ComError = False
		$oRoot.CreateFolder($sFolder)
		If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
		Return True
	EndIf

	; recursive: create each level separately, skip existing ones
	Local $aParts = StringSplit(StringReplace($sFolder, "/", "\"), "\")
	Local $sPath = "", $oTest
	For $i = 1 To $aParts[0]
		If $aParts[$i] = "" Then ContinueLoop
		$sPath &= "\" & $aParts[$i]
		If __CCTask_GetFolder($oService, $sPath, $oTest) Then ContinueLoop ; already exists
		$__g_bCCTask_ComError = False
		$oRoot.CreateFolder(StringTrimLeft($sPath, 1))
		If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Next
	Return True
EndFunc   ;==>_CCTaskFolderCreate

; ===========================================================================================
; _CCTaskFolderDelete($sFolder [, $bRecursive = False])
; Deletes a task folder. By default only empty folders (like the native API).
; With $bRecursive = True all tasks and subfolders are removed first.
; Return: True; on failure False + @error
; ===========================================================================================
Func _CCTaskFolderDelete($sFolder, $bRecursive = False)
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sFolder = "" Or $sFolder = "\" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oRoot
	If Not __CCTask_GetFolder($oService, "\", $oRoot) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)

	If $bRecursive Then __CCTask_PurgeFolder($oService, $sFolder)

	$__g_bCCTask_ComError = False
	$oRoot.DeleteFolder($sFolder, 0)
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Return True
EndFunc   ;==>_CCTaskFolderDelete

; ###########################################################################################
; Task functions
; ###########################################################################################

; ===========================================================================================
; _CCTaskExists($sTaskName [, $sFolder = "\"])
; Checks whether a task exists in a folder.
; Return: True/False. @error only on platform/connection errors.
; ===========================================================================================
Func _CCTaskExists($sTaskName, $sFolder = "\")
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return False ; no folder -> no task
	Local $oTask
	Return __CCTask_GetTask($oFolder, $sTaskName, $oTask)
EndFunc   ;==>_CCTaskExists

; ===========================================================================================
; _CCTaskDelete($sTaskName [, $sFolder = "\"])
; Deletes an existing task.
; Return: True; on failure False + @error ($CCTASK_ERR_FOLDER/_TASK/_COM)
; ===========================================================================================
Func _CCTaskDelete($sTaskName, $sFolder = "\")
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)
	$__g_bCCTask_ComError = False
	$oFolder.DeleteTask($sTaskName, 0)
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_TASK, $__g_iCCTask_ComErrNumber, False)
	Return True
EndFunc   ;==>_CCTaskDelete

; ===========================================================================================
; _CCTaskStart($sTaskName [, $sFolder = "\" [, $vParams = ""]])
; Starts (runs) a task. $vParams: optional parameters passed to the action.
; Return: True; on failure False + @error
; ===========================================================================================
Func _CCTaskStart($sTaskName, $sFolder = "\", $vParams = "")
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)
	Local $oTask
	If Not __CCTask_GetTask($oFolder, $sTaskName, $oTask) Then Return SetError($CCTASK_ERR_TASK, 0, False)
	$__g_bCCTask_ComError = False
	If $vParams = "" Then
		$oTask.Run(Null)
	Else
		$oTask.Run($vParams)
	EndIf
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Return True
EndFunc   ;==>_CCTaskStart

; ===========================================================================================
; _CCTaskStop($sTaskName [, $sFolder = "\" [, $iTimeoutMs = 50000 [, $iPollMs = 100]]])
; Stops all running instances of a task and waits until none is running any more.
; Return: True; on timeout False + @error = $CCTASK_ERR_TIMEOUT
; ===========================================================================================
Func _CCTaskStop($sTaskName, $sFolder = "\", $iTimeoutMs = 50000, $iPollMs = 100)
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	If $iPollMs < 10 Then $iPollMs = 10
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)
	Local $oTask
	If Not __CCTask_GetTask($oFolder, $sTaskName, $oTask) Then Return SetError($CCTASK_ERR_TASK, 0, False)

	$__g_bCCTask_ComError = False
	$oTask.Stop(0)
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)

	Local $iElapsed = 0, $oInst
	While $iElapsed < $iTimeoutMs
		Sleep($iPollMs)
		$iElapsed += $iPollMs
		$__g_bCCTask_ComError = False
		$oInst = $oTask.GetInstances(0)
		If (Not $__g_bCCTask_ComError) And IsObj($oInst) Then
			If $oInst.Count = 0 Then Return True
		EndIf
	WEnd
	Return SetError($CCTASK_ERR_TIMEOUT, 0, False)
EndFunc   ;==>_CCTaskStop

; ===========================================================================================
; _CCTaskEnable($sTaskName [, $sFolder = "\"])  /  _CCTaskDisable(...)
; Enables or disables a task.
; Return: True; on failure False + @error
; ===========================================================================================
Func _CCTaskEnable($sTaskName, $sFolder = "\")
	; Note: "Return Function()" does NOT pass on @error/@extended -> forward explicitly
	Local $bRet = __CCTask_SetEnabled($sTaskName, $sFolder, True)
	Return SetError(@error, @extended, $bRet)
EndFunc   ;==>_CCTaskEnable

Func _CCTaskDisable($sTaskName, $sFolder = "\")
	Local $bRet = __CCTask_SetEnabled($sTaskName, $sFolder, False)
	Return SetError(@error, @extended, $bRet)
EndFunc   ;==>_CCTaskDisable

Func __CCTask_SetEnabled($sTaskName, $sFolder, $bEnabled)
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)
	Local $oTask
	If Not __CCTask_GetTask($oFolder, $sTaskName, $oTask) Then Return SetError($CCTASK_ERR_TASK, 0, False)
	$__g_bCCTask_ComError = False
	$oTask.Enabled = $bEnabled
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Return True
EndFunc   ;==>__CCTask_SetEnabled

; ===========================================================================================
; _CCTaskIsEnabled($sTaskName [, $sFolder = "\"])
; Return: True/False (enabled state); on failure False + @error
; ===========================================================================================
Func _CCTaskIsEnabled($sTaskName, $sFolder = "\")
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)
	Local $oTask
	If Not __CCTask_GetTask($oFolder, $sTaskName, $oTask) Then Return SetError($CCTASK_ERR_TASK, 0, False)
	$__g_bCCTask_ComError = False
	Local $bEnabled = $oTask.Enabled
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Return $bEnabled
EndFunc   ;==>_CCTaskIsEnabled

; ===========================================================================================
; _CCTaskIsRunning($sTaskName [, $sFolder = "\"])
; Return: True = running, False = not running; on failure False + @error
; ===========================================================================================
Func _CCTaskIsRunning($sTaskName, $sFolder = "\")
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)
	Local $oTask
	If Not __CCTask_GetTask($oFolder, $sTaskName, $oTask) Then Return SetError($CCTASK_ERR_TASK, 0, False)
	$__g_bCCTask_ComError = False
	Local $iState = $oTask.State
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Return ($iState = $CCTASK_STATE_RUNNING)
EndFunc   ;==>_CCTaskIsRunning

; ===========================================================================================
; _CCTaskListNames([$sFolder = "\" [, $bHidden = True]])
; Returns the names of all tasks in a folder as a 1D array ([0] = count).
; Return: array; on failure empty array + @error
; ===========================================================================================
Func _CCTaskListNames($sFolder = "\", $bHidden = True)
	Local $aEmpty[1] = [0]
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, $aEmpty)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, $aEmpty)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, $aEmpty)
	$__g_bCCTask_ComError = False
	Local $oTasks = $oFolder.GetTasks($bHidden ? 1 : 0)
	If $__g_bCCTask_ComError Or Not IsObj($oTasks) Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, $aEmpty)
	Local $iCount = $oTasks.Count
	Local $aNames[$iCount + 1]
	$aNames[0] = $iCount
	Local $i = 1, $oT
	For $oT In $oTasks
		$aNames[$i] = $oT.Name
		$i += 1
	Next
	Return $aNames
EndFunc   ;==>_CCTaskListNames

; ===========================================================================================
; _CCTaskListInfo([$sFolder = "\" [, $bHidden = True]])
; Returns a 2D array with details for all tasks in a folder.
; Columns: $CCTASK_COL_NAME / _ENABLED / _STATE / _LASTRUN / _LASTRESULT / _NEXTRUN
; [0][0] holds the number of data rows (data starts at row 1).
; Times are formatted as "YYYY-MM-DD hh:mm:ss" ("" = never).
; Return: 2D array; on failure minimal array + @error
; ===========================================================================================
Func _CCTaskListInfo($sFolder = "\", $bHidden = True)
	Local $aEmpty[1][$CCTASK_COL_COUNT]
	$aEmpty[0][0] = 0
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, $aEmpty)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, $aEmpty)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, $aEmpty)
	$__g_bCCTask_ComError = False
	Local $oTasks = $oFolder.GetTasks($bHidden ? 1 : 0)
	If $__g_bCCTask_ComError Or Not IsObj($oTasks) Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, $aEmpty)
	Local $iCount = $oTasks.Count
	Local $aInfo[$iCount + 1][$CCTASK_COL_COUNT]
	$aInfo[0][0] = $iCount
	Local $i = 1, $oT
	For $oT In $oTasks
		$__g_bCCTask_ComError = False
		$aInfo[$i][$CCTASK_COL_NAME] = $oT.Name
		$aInfo[$i][$CCTASK_COL_ENABLED] = $oT.Enabled
		$aInfo[$i][$CCTASK_COL_STATE] = $oT.State
		$aInfo[$i][$CCTASK_COL_LASTRUN] = __CCTask_FormatDate($oT.LastRunTime)
		$aInfo[$i][$CCTASK_COL_LASTRESULT] = $oT.LastTaskResult
		$aInfo[$i][$CCTASK_COL_NEXTRUN] = __CCTask_FormatDate($oT.NextRunTime)
		$i += 1
	Next
	Return $aInfo
EndFunc   ;==>_CCTaskListInfo

; ===========================================================================================
; _CCTaskGetInfo($sTaskName [, $sFolder = "\"])
; Returns details of a task as a 1D array (indices $CCTASK_INFO_*).
; Times are formatted as "YYYY-MM-DD hh:mm:ss" ("" = never).
; Return: array of size $CCTASK_INFO_MAX; on failure empty array + @error
; ===========================================================================================
Func _CCTaskGetInfo($sTaskName, $sFolder = "\")
	Local $aEmpty[$CCTASK_INFO_MAX]
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, $aEmpty)
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, $aEmpty)
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, $aEmpty)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, $aEmpty)
	Local $oTask
	If Not __CCTask_GetTask($oFolder, $sTaskName, $oTask) Then Return SetError($CCTASK_ERR_TASK, 0, $aEmpty)
	Local $aInfo[$CCTASK_INFO_MAX]
	$__g_bCCTask_ComError = False
	$aInfo[$CCTASK_INFO_NAME] = $oTask.Name
	$aInfo[$CCTASK_INFO_PATH] = $oTask.Path
	$aInfo[$CCTASK_INFO_ENABLED] = $oTask.Enabled
	$aInfo[$CCTASK_INFO_STATE] = $oTask.State
	$aInfo[$CCTASK_INFO_LASTRUNTIME] = __CCTask_FormatDate($oTask.LastRunTime)
	$aInfo[$CCTASK_INFO_LASTRESULT] = $oTask.LastTaskResult
	$aInfo[$CCTASK_INFO_NEXTRUNTIME] = __CCTask_FormatDate($oTask.NextRunTime)
	$aInfo[$CCTASK_INFO_NUMBEROFMISSEDRUNS] = $oTask.NumberOfMissedRuns
	; single fields (e.g. NextRunTime) may throw if not available -> not fatal
	Return $aInfo
EndFunc   ;==>_CCTaskGetInfo

; ===========================================================================================
; _CCTaskExportXml($sTaskName [, $sFolder = "\" [, $sFile = ""]])
; Returns the XML definition of a task; optionally writes it to $sFile.
; Return: XML string; on failure "" + @error
; ===========================================================================================
Func _CCTaskExportXml($sTaskName, $sFolder = "\", $sFile = "")
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, "")
	If $sTaskName = "" Then Return SetError($CCTASK_ERR_PARAM, 0, "")
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, "")
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, "")
	Local $oTask
	If Not __CCTask_GetTask($oFolder, $sTaskName, $oTask) Then Return SetError($CCTASK_ERR_TASK, 0, "")
	$__g_bCCTask_ComError = False
	Local $sXml = $oTask.Xml
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, "")
	If $sFile <> "" Then
		Local $hF = FileOpen($sFile, 2 + 8 + 128) ; overwrite, create directory, UTF-8 with BOM
		If $hF = -1 Then Return SetError($CCTASK_ERR_PARAM, 0, $sXml)
		FileWrite($hF, $sXml)
		FileClose($hF)
	EndIf
	Return $sXml
EndFunc   ;==>_CCTaskExportXml

; ===========================================================================================
; _CCTaskImportXml($sTaskName, $sXmlOrFile [, $sFolder = "\" [, $sUser = "" [, $sPass = ""
;                  [, $iLogon = $CCTASK_LOGON_INTERACTIVE_TOKEN [, $iFlags = $CCTASK_CREATE_OR_UPDATE]]]]])
; Registers a task from an XML definition (string or file path). The target folder must
; exist (create it with _CCTaskFolderCreate first if necessary).
; Return: True; on failure False + @error
; ===========================================================================================
Func _CCTaskImportXml($sTaskName, $sXmlOrFile, $sFolder = "\", $sUser = "", $sPass = "", $iLogon = $CCTASK_LOGON_INTERACTIVE_TOKEN, $iFlags = $CCTASK_CREATE_OR_UPDATE)
	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Or $sXmlOrFile = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	Local $sXml = $sXmlOrFile
	If FileExists($sXmlOrFile) Then
		$sXml = FileRead($sXmlOrFile)
		If @error Then Return SetError($CCTASK_ERR_PARAM, 0, False)
	ElseIf StringLeft(StringStripWS($sXmlOrFile, 1), 1) <> "<" Then
		; neither an existing file nor XML text -> most likely a file path that does not exist
		Return SetError($CCTASK_ERR_PARAM, 0, False)
	EndIf
	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, $sFolder, $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)
	$__g_bCCTask_ComError = False
	Local $oTaskDef = $oService.NewTask(0)
	If $__g_bCCTask_ComError Or Not IsObj($oTaskDef) Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	$oTaskDef.XmlText = $sXml
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	$oFolder.RegisterTaskDefinition($sTaskName, $oTaskDef, $iFlags, $sUser, $sPass, $iLogon, "")
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	Return True
EndFunc   ;==>_CCTaskImportXml

; ===========================================================================================
; _CCTaskCreate(...)
; Creates (or updates) a scheduled task. The signature deliberately matches the old
; _TaskCreate so that the compatibility layer can pass it through 1:1.
; The task is registered in the root folder "\" under $sTaskName (which may contain a
; path); folders contained in the name must already exist (see _CCTaskCreateEx).
; Return: True; on failure False + @error
;
; Parameters (quick reference):
;   $sTaskName      - name or path\name of the task (required)
;   $sDescription   - description
;   $iTriggerEvent  - trigger type ($CCTASK_TRIGGER_*): 1=time, 2=daily, 3=weekly,
;                     4=monthly, 5=monthly day-of-week, 6=idle, 7=registration,
;                     8=boot (admin), 9=logon (admin)
;   $sStartTrigger  - start time "YYYY-MM-DDThh:mm:ss", e.g. "2026-03-30T08:00:00"
;   $sEndTrigger    - optional end time (empty = none)
;   $iDaysOfWeek    - days of week (1=Sun,2=Mon,4=Tue,8=Wed,16=Thu,32=Fri,64=Sat; triggers 3/5 only)
;   $iDaysOfMonth   - days of month as bit mask (trigger 4 only); bit 2147483648 = last day
;   $iMonthOfYear   - months as bit mask (1=Jan,2=Feb,4=Mar,...,4095=all; triggers 4/5)
;   $iWeeksOfMonth  - weeks of month (1=1st,2=2nd,4=3rd,8=4th,16=5th,32=last; trigger 5 only)
;   $iDaysInterval  - interval in days (trigger 2 only)
;   $sInterval      - repetition interval, e.g. "PT1H" (1 hour), "PT5M" (5 minutes)
;   $bRepetitionEnabled - True = repetition enabled
;   $iLogonType     - logon type ($CCTASK_LOGON_*): 1=password, 2=S4U, 3=interactive
;   $iRunLevel      - 0=normal, 1=highest rights (admin)
;   $sUsername      - domain\user; "" = current user
;   $sPassword      - password (only required with $iLogonType = 1)
;   $sProgram       - full path of the program (required)
;   $sWorkingDirectory - optional working directory
;   $sArguments     - optional arguments
;   $bRunOnlyIfNetworkAvailable - start only if a network connection is available (default True)
;   $bActive        - create the task enabled (default True)
;   $iMultiInst     - 0=parallel, 1=queue, 2=do not start, 3=stop running instance
;   $bNoBatStart    - do not start on battery power (default False)
;   $bStopOnBat     - stop when switching to battery power (default False)
;   $bHidden        - hide the task (default False)
;   $bIdle          - run only when idle (default False)
;   $bWakeToRun     - wake the computer to run the task (default False)
;   $sTimeLimit     - max. run time, e.g. "P1D"; "" = unlimited (default "P1D")
;   $iPriority      - priority 0 (realtime) .. 10 (idle), default 5
;   $sDuration      - duration of the repetition (logically belongs to $sInterval)
;   $bStartWhenAvailable - run a missed task as soon as possible (default True)
; ===========================================================================================
Func _CCTaskCreate($sTaskName, $sDescription, $iTriggerEvent, $sStartTrigger, $sEndTrigger, _
		$iDaysOfWeek, $iDaysOfMonth, $iMonthOfYear, $iWeeksOfMonth, $iDaysInterval, _
		$sInterval, $bRepetitionEnabled, $iLogonType, $iRunLevel, $sUsername, $sPassword, _
		$sProgram, $sWorkingDirectory = "", $sArguments = "", $bRunOnlyIfNetworkAvailable = True, _
		$bActive = True, $iMultiInst = 0, $bNoBatStart = False, $bStopOnBat = False, _
		$bHidden = False, $bIdle = False, $bWakeToRun = False, $sTimeLimit = "P1D", _
		$iPriority = 5, $sDuration = "", $bStartWhenAvailable = True)

	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Or $sProgram = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)

	Local $oErr = ObjEvent("AutoIt.Error", "__CCTask_ComErrHandler")
	Local $oService
	If Not __CCTask_ServiceConnect($oService) Then Return SetError($CCTASK_ERR_CONNECT, $__g_iCCTask_ComErrNumber, False)
	Local $oFolder
	If Not __CCTask_GetFolder($oService, "\", $oFolder) Then Return SetError($CCTASK_ERR_FOLDER, 0, False)

	$__g_bCCTask_ComError = False
	Local $oTaskDef = $oService.NewTask(0)
	If $__g_bCCTask_ComError Or Not IsObj($oTaskDef) Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)

	; --- registration info ---
	Local $oReg = $oTaskDef.RegistrationInfo
	$oReg.Description = $sDescription
	$oReg.Author = @LogonDomain & "\" & @UserName

	; --- settings ---
	Local $oSettings = $oTaskDef.Settings
	$oSettings.MultipleInstances = $iMultiInst
	$oSettings.DisallowStartIfOnBatteries = $bNoBatStart
	$oSettings.StopIfGoingOnBatteries = $bStopOnBat
	$oSettings.AllowHardTerminate = True
	$oSettings.StartWhenAvailable = $bStartWhenAvailable
	$oSettings.RunOnlyIfNetworkAvailable = $bRunOnlyIfNetworkAvailable
	$oSettings.Enabled = $bActive
	$oSettings.Hidden = $bHidden
	$oSettings.RunOnlyIfIdle = $bIdle
	$oSettings.WakeToRun = $bWakeToRun
	If $sTimeLimit = "" Then $sTimeLimit = "PT0S" ; unlimited
	$oSettings.ExecutionTimeLimit = $sTimeLimit
	$oSettings.Priority = $iPriority

	; --- principal (user context) ---
	Local $oPrincipal = $oTaskDef.Principal
	$oPrincipal.Id = @UserName
	$oPrincipal.DisplayName = @UserName
	$oPrincipal.LogonType = $iLogonType
	$oPrincipal.RunLevel = $iRunLevel

	; --- Trigger ---
	Local $oTriggers = $oTaskDef.Triggers
	Local $oTrigger = $oTriggers.Create($iTriggerEvent)
	If $__g_bCCTask_ComError Or Not IsObj($oTrigger) Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)
	$oTrigger.Id = "CCTrigger1"
	$oTrigger.Enabled = True
	If $sStartTrigger <> "" Then $oTrigger.StartBoundary = $sStartTrigger
	If $sEndTrigger <> "" Then $oTrigger.EndBoundary = $sEndTrigger

	Switch $iTriggerEvent
		Case $CCTASK_TRIGGER_DAILY ; 2
			$oTrigger.DaysInterval = $iDaysInterval
		Case $CCTASK_TRIGGER_WEEKLY ; 3
			$oTrigger.DaysOfWeek = $iDaysOfWeek
		Case $CCTASK_TRIGGER_MONTHLY ; 4
			Local $iDom = $iDaysOfMonth
			; bit 2147483648 (0x80000000) = "last day of the month"
			; note: in AutoIt Mod is a function, not an operator -> Mod($a, $b)
			If Mod($iDom, 2147483648) <> $iDom Then
				$iDom = Mod($iDom, 2147483648)
				$oTrigger.RunOnLastDayOfMonth = True
			EndIf
			$oTrigger.DaysOfMonth = $iDom
			$oTrigger.MonthsOfYear = $iMonthOfYear
		Case $CCTASK_TRIGGER_MONTHLYDOW ; 5
			$oTrigger.DaysOfWeek = $iDaysOfWeek
			$oTrigger.WeeksOfMonth = $iWeeksOfMonth
			If $iMonthOfYear <> 0 Then $oTrigger.MonthsOfYear = $iMonthOfYear
	EndSwitch

	If $bRepetitionEnabled Then
		Local $oRep = $oTrigger.Repetition
		If $sInterval <> "" Then $oRep.Interval = $sInterval
		If $sDuration <> "" Then $oRep.Duration = $sDuration
	EndIf

	; --- action (start program) ---
	Local $oActions = $oTaskDef.Actions
	$oActions.Context = @UserName
	Local $oAction = $oActions.Create(0) ; 0 = TASK_ACTION_EXEC
	$oAction.Path = $sProgram
	$oAction.WorkingDirectory = $sWorkingDirectory
	$oAction.Arguments = $sArguments

	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)

	; --- register ---
	$__g_bCCTask_ComError = False
	$oFolder.RegisterTaskDefinition($sTaskName, $oTaskDef, $CCTASK_CREATE_OR_UPDATE, $sUsername, $sPassword, $iLogonType, "")
	If $__g_bCCTask_ComError Then Return SetError($CCTASK_ERR_COM, $__g_iCCTask_ComErrNumber, False)

	Return True
EndFunc   ;==>_CCTaskCreate

; ===========================================================================================
; _CCTaskCreateEx($sFolder, $sTaskName, ...) - like _CCTaskCreate, but with the folder as a
; separate parameter instead of being part of the name. The target folder is created
; automatically (recursively) if necessary. All other parameters are identical to
; _CCTaskCreate (see there).
; Return: True; on failure False + @error
; ===========================================================================================
Func _CCTaskCreateEx($sFolder, $sTaskName, $sDescription, $iTriggerEvent, $sStartTrigger, $sEndTrigger, _
		$iDaysOfWeek, $iDaysOfMonth, $iMonthOfYear, $iWeeksOfMonth, $iDaysInterval, _
		$sInterval, $bRepetitionEnabled, $iLogonType, $iRunLevel, $sUsername, $sPassword, _
		$sProgram, $sWorkingDirectory = "", $sArguments = "", $bRunOnlyIfNetworkAvailable = True, _
		$bActive = True, $iMultiInst = 0, $bNoBatStart = False, $bStopOnBat = False, _
		$bHidden = False, $bIdle = False, $bWakeToRun = False, $sTimeLimit = "P1D", _
		$iPriority = 5, $sDuration = "", $bStartWhenAvailable = True)

	If Not _CCTaskIsSupported() Then Return SetError($CCTASK_ERR_UNSUPPORTED, 0, False)
	If $sTaskName = "" Or $sProgram = "" Then Return SetError($CCTASK_ERR_PARAM, 0, False)

	; normalize the folder path (remove leading/trailing separators)
	$sFolder = StringRegExpReplace($sFolder, "^[\\/]+|[\\/]+$", "")

	; create the target folder recursively if necessary
	If $sFolder <> "" Then
		_CCTaskFolderCreate($sFolder, True)
		If @error Then Return SetError(@error, @extended, False)
	EndIf

	; build the full path and pass it to _CCTaskCreate (registers in the root folder)
	Local $sFull = ($sFolder = "") ? $sTaskName : $sFolder & "\" & $sTaskName
	_CCTaskCreate($sFull, $sDescription, $iTriggerEvent, $sStartTrigger, $sEndTrigger, _
			$iDaysOfWeek, $iDaysOfMonth, $iMonthOfYear, $iWeeksOfMonth, $iDaysInterval, _
			$sInterval, $bRepetitionEnabled, $iLogonType, $iRunLevel, $sUsername, $sPassword, _
			$sProgram, $sWorkingDirectory, $sArguments, $bRunOnlyIfNetworkAvailable, $bActive, _
			$iMultiInst, $bNoBatStart, $bStopOnBat, $bHidden, $bIdle, $bWakeToRun, $sTimeLimit, _
			$iPriority, $sDuration, $bStartWhenAvailable)
	Return SetError(@error, @extended, (@error = 0))
EndFunc   ;==>_CCTaskCreateEx
