' Ultra-fast caller lookup - Works on Windows 7-11
' Save as: find_caller.vbs in same folder as your MicroSIP config
' MicroSIP config: wscript.exe "find_caller.vbs" "{CALLER}"

If WScript.Arguments.Count = 0 Then
    MsgBox "Error: Caller number required", vbCritical, "Caller Lookup"
    WScript.Quit
End If

caller = WScript.Arguments(0)

' Simple URL encoding
caller = Replace(caller, "%", "%25")
caller = Replace(caller, "&", "%26")
caller = Replace(caller, "+", "%2B")
caller = Replace(caller, " ", "%20")
caller = Replace(caller, "#", "%23")

whmcsURL = "https://account.alpha.net.bd/caller.php?cid=" & caller
chatwootURL = "https://cwt.mdriaz.com.bd/app/accounts/1/contacts?search=" & caller

' Get script directory for relative paths
scriptPath = Replace(WScript.ScriptFullName, WScript.ScriptName, "")
htaPath = scriptPath & "caller_ui.hta"

Set fso = CreateObject("Scripting.FileSystemObject")

If Not fso.FileExists(htaPath) Then
    Set f = fso.CreateTextFile(htaPath, True)

    htmlLines = Array( _
        "<html>", _
        "<head>", _
        "<meta http-equiv='X-UA-Compatible' content='IE=edge'>", _
        "<title>MicroSIP Caller Lookup</title>", _
        "<HTA:APPLICATION", _
        "  APPLICATIONNAME='CallerLookup'", _
        "  BORDER='dialog'", _
        "  BORDERSTYLE='normal'", _
        "  CAPTION='yes'", _
        "  MAXIMIZEBUTTON='no'", _
        "  MINIMIZEBUTTON='no'", _
        "  SHOWINTASKBAR='yes'", _
        "  SINGLEINSTANCE='no'", _
        "  SYSMENU='yes'", _
        "  WINDOWSTATE='normal'", _
        "  SCROLL='no'", _
        "  TOPMOST='yes'", _
        "/>", _
        "<style>", _
        "html, body { height: 100%; }", _
        "* { box-sizing: border-box !important; }", _
        "body { font-family: Segoe UI, Tahoma, Arial, sans-serif; padding: 25px; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); }", _
        "h3 { margin-bottom: 20px; color: white; text-align: center; font-size: 16px; text-shadow: 0 2px 4px rgba(0,0,0,0.2); }", _
        ".row { text-align: center; margin: 10px 0; }", _
        "button { width: 160px; height: 70px; margin: 8px; font-size: 15px; font-weight: bold; cursor: pointer; border: 2px solid #4a4a4a; background: #fff; border-radius: 12px; transition: all 0.2s; box-shadow: 0 2px 8px rgba(0,0,0,0.10); color: #222; outline: none; position: relative; overflow: hidden; }", _
        "button:focus { border-color: #005fcc; box-shadow: 0 0 0 3px #b3d4fc; z-index: 1; }", _
        "button:hover { background: #e6e6fa; color: #222; border-color: #764ba2; }", _
        "button:active { background: #d1c4e9; color: #222; }", _
        "#btnAll { width: 350px; height: 70px; background: #28a745; color: white; font-size: 16px; border: 2px solid #218838; }", _
        "#btnAll:hover, #btnAll:focus { background: #218838; color: #fff; border-color: #145c2c; }", _
        "#btnAll:active { background: #145c2c; }", _
        "</style>", _
        "</head>", _
        "<body>", _
        "<h3 id='titleText'>MicroSIP Caller Lookup</h3>", _
        "<div class='row'>", _
        "<button onclick='openWHMCS()'>WHMCS</button><button onclick='openChatwoot()'>Chatwoot</button>", _
        "</div>", _
        "<div class='row'>", _
        "<button id='btnAll' onclick='openBoth()'>Open Both</button>", _
        "</div>", _
        "<script type='text/javascript'>", _
        "(function() {", _
        "    window.resizeTo(500, 450);", _
        "    var x = (screen.width - 500) / 2;", _
        "    var y = (screen.height - 450) / 2;", _
        "    window.moveTo(x, y);", _
        "    var argsArray = [];", _
        "    try {", _
        "        argsArray = new VBArray(window.external.Arguments).toArray();", _
        "    } catch (e) {", _
        "        argsArray = [];", _
        "    }", _
        "    var callerArg = argsArray.length > 0 ? argsArray[0] : '';", _
        "    var whmcsArg = argsArray.length > 1 ? argsArray[1] : '';", _
        "    var chatwootArg = argsArray.length > 2 ? argsArray[2] : '';", _
        "    var baseTitle = 'MicroSIP Caller Lookup';", _
        "    var displayTitle = callerArg ? baseTitle + ' - ' + callerArg : baseTitle;", _
        "    document.title = displayTitle;", _
        "    var titleEl = document.getElementById('titleText');", _
        "    if (titleEl) {", _
        "        titleEl.innerText = displayTitle;", _
        "    }", _
        "    window.whmcsUrl = whmcsArg || 'https://account.alpha.net.bd/caller.php?cid=' + encodeURIComponent(callerArg);", _
        "    window.chatwootUrl = chatwootArg || 'https://cwt.mdriaz.com.bd/app/accounts/1/contacts?search=' + encodeURIComponent(callerArg);", _
        "})();", _
        "function openWHMCS() { openURL(window.whmcsUrl); }", _
        "function openChatwoot() { openURL(window.chatwootUrl); }", _
        "function openBoth() { openURL(window.whmcsUrl); setTimeout(function () { openURL(window.chatwootUrl); }, 100); }", _
        "function openURL(url) {", _
        "    try {", _
        "        var shell = new ActiveXObject('WScript.Shell');", _
        "        shell.Run('rundll32 url.dll,FileProtocolHandler ' + url, 1, false);", _
        "        window.close();", _
        "    } catch (e) {", _
        "        alert('Error opening URL: ' + e.message);", _
        "    }", _
        "}", _
        "</script>", _
        "</body>", _
        "</html>" _
    )

    For i = 0 To UBound(htmlLines)
        f.WriteLine htmlLines(i)
    Next

    f.Close
End If

Set shell = CreateObject("WScript.Shell")
shell.Run """mshta.exe"" """" & htaPath & """" """" & caller & """" """" & whmcsURL & """" """" & chatwootURL & """", 1, False
