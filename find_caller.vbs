' Ultra-fast caller lookup - Works on Windows 7-11
' Save as: find_caller.vbs in same folder as your MicroSIP config
' MicroSIP config: wscript.exe "find_caller.vbs" "{CALLER}"

If WScript.Arguments.Count = 0 Then
    MsgBox "Error: Caller number required", vbCritical, "Caller Lookup"
    WScript.Quit
End If

caller = WScript.Arguments(0)

' Get script directory for relative paths
scriptPath = Replace(WScript.ScriptFullName, WScript.ScriptName, "")
htaPath = scriptPath & "caller_ui.hta"

Set fso = CreateObject("Scripting.FileSystemObject")
If Not fso.FileExists(htaPath) Then
    MsgBox "Missing caller_ui.hta in: " & scriptPath, vbCritical, "Caller Lookup"
    WScript.Quit 1
End If

Set shell = CreateObject("WScript.Shell")
queryCaller = EncodeMinimal(caller)
cmd = "mshta.exe " & Quote(htaPath & "?caller=" & queryCaller)
shell.Run cmd, 1, False

Function Quote(s)
    Quote = """" & s & """"
End Function

Function EncodeMinimal(s)
    ' Minimal encoding for common characters that could break query parsing
    Dim r
    r = s
    r = Replace(r, "%", "%25")
    r = Replace(r, " ", "%20")
    r = Replace(r, "+", "%2B")
    r = Replace(r, "#", "%23")
    r = Replace(r, "&", "%26")
    EncodeMinimal = r
End Function
