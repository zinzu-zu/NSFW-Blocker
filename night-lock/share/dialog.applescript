-- Night Lock's cat window. The background job runs it as you with osascript:
--   osascript dialog.applescript TITLE MESSAGE ICON MAIN OTHER SECONDS ANSWER [TYPED]
-- ICON is an .icns file (or empty), OTHER may be empty, ANSWER is "answer" for a
-- typing box, and TYPED is text to put back in that box (what was typed before). Prints "button<TAB>typed text", "timeout" or "none".
-- Kept to plain ASCII: the cute text and emoji come in as arguments.
on run argv
	set theTitle to item 1 of argv
	set theMessage to item 2 of argv
	set iconPath to item 3 of argv
	set mainButton to item 4 of argv
	set otherButton to item 5 of argv
	set waitSeconds to (item 6 of argv) as integer
	set wantAnswer to ((item 7 of argv) is "answer")
	set typedBefore to ""
	if (count of argv) > 7 then set typedBefore to item 8 of argv
	if otherButton is "" then
		set theButtons to {mainButton}
	else
		set theButtons to {otherButton, mainButton}
	end if
	set theIcon to missing value
	if iconPath is not "" then
		try
			set theIcon to (POSIX file iconPath) as alias
		end try
	end if
	activate
	try
		if wantAnswer and theIcon is not missing value then
			set r to display dialog theMessage with title theTitle default answer typedBefore buttons theButtons default button mainButton with icon theIcon giving up after waitSeconds
		else if wantAnswer then
			set r to display dialog theMessage with title theTitle default answer typedBefore buttons theButtons default button mainButton with icon note giving up after waitSeconds
		else if theIcon is not missing value then
			set r to display dialog theMessage with title theTitle buttons theButtons default button mainButton with icon theIcon giving up after waitSeconds
		else
			set r to display dialog theMessage with title theTitle buttons theButtons default button mainButton with icon note giving up after waitSeconds
		end if
	on error
		return "none"
	end try
	if gave up of r then return "timeout"
	set typed to ""
	if wantAnswer then set typed to text returned of r
	return (button returned of r) & tab & typed
end run
