' Ask user for duration in minutes
duration = InputBox("For how many minutes do you want to stay active?", "Keep Active", 60)

If duration = "" Then
    WScript.Quit  ' User cancelled
End If

If Not IsNumeric(duration) Then
    MsgBox "Please enter numbers only.", vbExclamation, "Invalid Input"
    WScript.Quit
End If

' Convert minutes to milliseconds
totalTime = CInt(duration) * 60000
startTime = Timer

Set objShell = CreateObject("WScript.Shell")

Do
    ' Toggle NumLock twice (no visible effect)
    objShell.SendKeys "{NUMLOCK}"
    WScript.Sleep 200
    objShell.SendKeys "{NUMLOCK}"

    ' Wait 1 minute before repeating
    WScript.Sleep 60000

    ' Check if time is over
    If (Timer - startTime) * 1000 >= totalTime Then Exit Do

Loop

MsgBox "Your active time of " & duration & " minutes is completed.", vbInformation, "Done"
