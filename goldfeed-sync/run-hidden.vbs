Set sh = CreateObject("WScript.Shell")
p = Replace(WScript.ScriptFullName, WScript.ScriptName, "")
sh.Run "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & p & "GoldFeedSync.ps1""", 0, False
