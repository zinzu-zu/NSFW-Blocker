-- Night Lock, the app. The installer compiles this into /Applications/Night Lock.app.
-- It only asks: every change goes through the nightlock helper to the
-- background job, which checks it. Kept to plain ASCII on purpose.
property cli : "/Library/Application Support/Night Lock/bin/nightlock"
property iconPath : "/Library/Application Support/Night Lock/share/art/icon.icns"
property anotherApp : "Another app..."

on run
	try
		set summary to runCli("status")
		set isOn to (runCli("get enabled") is "1")
	on error
		catWindow("Night Lock isn't installed yet. Double-click Install Night Lock.command first.", {"OK"})
		return
	end try
	if isOn then
		set choices to {}
		if runCli("get can_postpone") is "yes" then set end of choices to "Postpone tonight's lock by 1 hour"
		set end of choices to "Add an app to the lock"
		set method to runCli("get method")
		if runCli("get turning_off") is "yes" then
			set end of choices to "Keep the lock (stop turning it off)"
		else if method is "wait" then
			set end of choices to "Turn the lock off (wait " & hoursText(runCli("get hours")) & ")"
		else if method is "go" then
			set end of choices to "Turn the lock off (win a game of Go)"
		else
			set end of choices to "Turn the lock off (type the words)"
		end if
		activate
		set picked to choose from list choices with title "Night Lock" with prompt summary OK button name "Go" cancel button name "Close"
		if picked is false then return
		set picked to item 1 of picked
		if picked starts with "Postpone" then
			catWindow(tryCli("postpone"), {"OK"})
		else if picked starts with "Add" then
			addApps()
		else if picked starts with "Keep" then
			catWindow(tryCli("keep"), {"OK"})
		else if method is "wait" then
			catWindow(tryCli("unlock"), {"OK"})
		else if method is "go" then
			if catWindow(tryCli("unlock"), {"Close", "Open online-go.com"}) is "Open online-go.com" then open location "https://online-go.com/play"
		else
			-- The background job opens the words window by itself.
			tryCli("unlock")
		end if
	else
		if catWindow(summary, {"Close", "Turn on..."}) is "Turn on..." then turnOn()
	end if
end run

-- A window with the Night Lock cat; returns the button pressed.
on catWindow(theMessage, theButtons)
	activate
	set theIcon to missing value
	try
		set theIcon to (POSIX file iconPath) as alias
	end try
	if theIcon is missing value then
		set r to display dialog theMessage with title "Night Lock" buttons theButtons default button (count of theButtons) with icon note
	else
		set r to display dialog theMessage with title "Night Lock" buttons theButtons default button (count of theButtons) with icon theIcon
	end if
	return button returned of r
end catWindow

-- Runs the helper; stops with an error when it fails.
on runCli(args)
	return do shell script (quoted form of cli) & " " & args
end runCli

-- Runs the helper; returns its message either way.
on tryCli(args)
	try
		return do shell script (quoted form of cli) & " " & args
	on error errMsg
		return errMsg
	end try
end tryCli

on quotedList(theItems)
	set s to ""
	repeat with x in theItems
		set s to s & " " & quoted form of (x as text)
	end repeat
	return s
end quotedList

on joinList(theItems)
	set s to ""
	repeat with x in theItems
		if s is "" then
			set s to (x as text)
		else
			set s to s & ", " & (x as text)
		end if
	end repeat
	return s
end joinList

-- Turns "Another app..." into the apps you pick in the Finder.
on pickedNames(picked)
	set names to {}
	repeat with x in picked
		set x to x as text
		if x is anotherApp then
			try
				set chosen to choose application with title "Night Lock" with prompt "Pick the apps to put to sleep at night:" with multiple selections allowed as alias
				repeat with a in chosen
					set end of names to (do shell script "basename " & quoted form of (POSIX path of a) & " .app")
				end repeat
			end try
		else
			set end of names to x
		end if
	end repeat
	return names
end pickedNames

on addApps()
	set current to paragraphs of runCli("get apps")
	set choices to {}
	repeat with g in paragraphs of runCli("groups")
		if current does not contain (g as text) then set end of choices to (g as text)
	end repeat
	set end of choices to anotherApp
	activate
	set picked to choose from list choices with title "Night Lock" with prompt "Which apps should also sleep at night?" OK button name "Add" cancel button name "Cancel" with multiple selections allowed
	if picked is false then return
	set names to pickedNames(picked)
	if names is {} then return
	catWindow(tryCli("add" & quotedList(names)), {"OK"})
end addApps

on askTime(thePrompt, defaultTime)
	repeat
		activate
		set t to text returned of (display dialog thePrompt with title "Night Lock" default answer defaultTime buttons {"Cancel", "Next"} default button 2 cancel button 1)
		try
			return runCli("check-time " & quoted form of t)
		on error
			catWindow("\"" & t & "\" doesn't look like a time. Please write it like 21:30.", {"OK"})
		end try
	end repeat
end askTime

on askWords(defaultWords)
	repeat
		activate
		set w to text returned of (display dialog "How many random words should you have to type to turn the lock off?" & return & return & "More words make it harder to give in on a weak evening. Between 5 and 300." with title "Night Lock" default answer defaultWords buttons {"Cancel", "Next"} default button 2 cancel button 1)
		try
			runCli("check-words " & quoted form of w)
			return w
		on error
			catWindow("Please type a number between 5 and 300.", {"OK"})
		end try
	end repeat
end askWords

on hoursText(h)
	if h is "1" then return "1 hour"
	return h & " hours"
end hoursText

on askHours(defaultHours)
	repeat
		activate
		set h to text returned of (display dialog "How many hours should you have to wait before the lock turns off?" & return & return & "Until the wait is over, the lock keeps working, and you can still change your mind. Between 1 and 168 (a week)." with title "Night Lock" default answer defaultHours buttons {"Cancel", "Next"} default button 2 cancel button 1)
		try
			runCli("check-hours " & quoted form of h)
			return h
		on error
			catWindow("Please type a whole number between 1 and 168.", {"OK"})
		end try
	end repeat
end askHours

-- A list to pick one line from; Cancel stops the whole thing, as in the other windows.
on pickOne(thePrompt, theChoices, usual)
	activate
	set picked to choose from list theChoices with title "Night Lock" with prompt thePrompt default items {usual} OK button name "Next" cancel button name "Cancel"
	if picked is false then error number -128
	return item 1 of picked
end pickOne

on askGo()
	set playerName to runCli("get go_user")
	repeat
		activate
		set playerName to text returned of (display dialog "What is your player name on online-go.com?" & return & return & "Night Lock looks at this player's games to see that you won. No password needed. If you don't have an account yet, make one there first." with title "Night Lock" default answer playerName buttons {"Cancel", "Next"} default button 2 cancel button 1)
		set answer to tryCli("check-player " & quoted form of playerName)
		if answer starts with "Found " then exit repeat
		catWindow(answer, {"OK"})
	end repeat
	set rank to pickOne("How strong must the bot be, at least?" & return & return & "k is kyu: 25k is a beginner, 1k is strong. d is dan: stronger still. online-go.com shows each bot's rank.", {"25k", "20k", "18k", "15k", "12k", "10k", "8k", "5k", "3k", "1k", "1d", "3d", "5d"}, runCli("get go_rank"))
	set boardSize to pickOne("How big must the board be, at least?" & return & return & "9 is a quick game, 19 the full one.", {"9", "13", "19"}, runCli("get go_size"))
	return "go:" & rank & ":" & boardSize & ":" & playerName
end askGo

-- How turning the lock off will work. Returns what the helper's "on" takes:
-- "30" for words to type, "24h" for hours to wait, "go:15k:13:NAME" for a win at Go.
on askTurningOff()
	set typeIt to "Type words"
	set waitIt to "Wait some hours"
	set winIt to "Win a game of Go"
	set usual to typeIt
	set method to runCli("get method")
	if method is "wait" then set usual to waitIt
	if method is "go" then set usual to winIt
	set b to pickOne("What should it take to turn the lock off?" & return & return & "Type words: you type random words, and it turns off right away." & return & return & "Wait some hours: you ask, and it only turns off after the hours you choose." & return & return & "Win a game of Go: you ask, and it turns off once you beat a bot on online-go.com.", {typeIt, waitIt, winIt}, usual)
	if b is winIt then return askGo()
	if b is waitIt then return askHours(runCli("get hours")) & "h"
	return askWords(runCli("get words"))
end askTurningOff

on turnOn()
	set defaults to paragraphs of runCli("get apps")
	set choices to paragraphs of runCli("groups")
	repeat with d in defaults
		if choices does not contain (d as text) then set end of choices to (d as text)
	end repeat
	set end of choices to anotherApp
	activate
	set picked to choose from list choices with title "Night Lock" with prompt "Which apps should go to sleep at night? Hold Command to pick several." default items defaults OK button name "Next" cancel button name "Cancel" with multiple selections allowed
	if picked is false then return
	set names to pickedNames(picked)
	if names is {} then return
	set startTime to askTime("When should the lock start each night? Use 24-hour time, like 21:30.", runCli("get start"))
	set endTime to askTime("When should it end in the morning? For example 06:30.", runCli("get end"))
	set offRule to askTurningOff()
	if offRule starts with "go:" then
		set price to "win a game of Go against a bot on online-go.com. Only a game you start after asking counts, without handicap"
	else if offRule ends with "h" then
		set price to "ask, and then wait " & hoursText(text 1 thru -2 of offRule)
	else
		set price to "type " & offRule & " random words"
	end if
	set msg to "Ready?" & return & return & "Every night from " & startTime & " to " & endTime & ", these apps sleep: " & joinList(names) & "." & return & return & "You can postpone the lock by an hour twice a week. To turn it off, you'll have to " & price & "."
	if catWindow(msg, {"Cancel", "Turn it on"}) is "Turn it on" then
		catWindow(tryCli("on " & quoted form of startTime & " " & quoted form of endTime & " " & quoted form of offRule & quotedList(names)), {"OK"})
	end if
end turnOn
