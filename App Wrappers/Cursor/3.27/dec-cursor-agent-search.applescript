(*
	@Purpose:
		Handlers for the agent panel's search (the composer's Find widget, Edit > Find
		while the agent panel is focused).

	@Project:
		applescript-core-apps3

	@Build:
		./scripts/build-lib.sh 'App Wrappers/Cursor/3.27/dec-cursor-agent-search'

	@Created: Sat, Dec 12, 2026, at 01:20:00 PM
	@Last Modified: Sat, Dec 12, 2026, at 01:20:00 PM

	@Change Logs:
		Sat, Dec 12, 2026, at 01:20:00 PM - AI Added isAgentSearchVisible(), showAgentSearch(), closeAgentSearch(), getAgentSearchText() and getAgentSearchMatchSummary(). See "## Agent search" in ui-structure-notes.md.
*)
use scripting additions

use loggerFactory : script "core/logger-factory"

property logger : missing value

if {"Script Editor", "Script Debugger", "osascript"} contains the name of current application then spotCheck()

on spotCheck()
	loggerFactory's inject(me)
	logger's start()

	set listUtil to script "core/list"
	set cases to listUtil's splitAndTrimParagraphs("
		Main
		Manual: Show Agent Search
		Manual: Close Agent Search
	")

	set spotScript to script "core/spot-test"
	set spotClass to spotScript's new()
	set spot to spotClass's new(me, cases)
	set {caseIndex, caseDesc} to spot's start()
	if caseIndex is 0 then
		logger's finish()
		return
	end if

	set sutLib to script "core/cursor"
	set sut to sutLib's new()
	set sut to decorate(sut)

	logger's infof("Is agent search visible: {}", sut's isAgentSearchVisible())
	logger's infof("Agent search text: {}", sut's getAgentSearchText())
	logger's infof("Agent search match summary: {}", sut's getAgentSearchMatchSummary())

	if caseIndex is 1 then

	else if caseIndex is 2 then
		sut's showAgentSearch()
		logger's infof("Is agent search visible after: {}", sut's isAgentSearchVisible())

	else if caseIndex is 3 then
		sut's closeAgentSearch()
		logger's infof("Is agent search visible after: {}", sut's isAgentSearchVisible())

	end if

	spot's finish()
	logger's finish()
end spotCheck


(*  *)
on decorate(mainScript)
	loggerFactory's inject(me)

	script CursorAgentSearchDecorator
		property parent : mainScript

		(*
			Index paths ("UI element N", outermost first) from getHtmlContent() to the
			agent panel's find widget container (DOM class
			"composer-find-widget-container"). Captured live against Cursor 3.27 on
			2026-12-12. The first candidate is for windows with the primary sidebar
			shown, the second for windows with it hidden (index 9: 3 -> 2, same shift
			as the prompt path). See "## Agent search" in ui-structure-notes.md.
		*)
		property AGENT_SEARCH_CONTAINER_PATH_CANDIDATES : {{1, 3, 1, 1, 2, 2, 1, 2, 3, 1, 1, 1, 1, 1, 2, 1, 2, 1}, {1, 3, 1, 1, 2, 2, 1, 2, 2, 1, 1, 1, 1, 1, 2, 1, 2, 1}}


		(*
			@return - true if the agent panel's search widget is open.
		*)
		on isAgentSearchVisible()
			if running of application "Cursor" is false then return false

			set findWidget to my _findAgentSearchWidget()
			if findWidget is missing value then return false

			tell application "System Events" to tell process "Cursor"
				try
					return value of attribute "AXDOMClassList" of findWidget contains "visible"
				end try
			end tell

			false
		end isAgentSearchVisible


		(*
			Focuses the agent panel, then opens its search via the Edit > Find menu
			item (Edit > Find acts on the focused part of the window).
			Requires the agent panel decorator (focusOnAgentPanel()).
		*)
		on showAgentSearch()
			if running of application "Cursor" is false then return
			if isAgentSearchVisible() then return

			focusOnAgentPanel()
			tell application "System Events" to tell process "Cursor"
				set frontmost to true
				try
					click menu item "Find" of menu 1 of menu bar item "Edit" of menu bar 1
				end try
			end tell
		end showAgentSearch


		(* Closes the agent panel's search by pressing its "Close" button. *)
		on closeAgentSearch()
			if running of application "Cursor" is false then return

			set findWidget to my _findAgentSearchWidget()
			if findWidget is missing value then return

			tell application "System Events" to tell process "Cursor"
				repeat with nextButton in buttons of findWidget
					if description of nextButton is "Close" then
						click nextButton
						return
					end if
				end repeat
			end tell
		end closeAgentSearch


		(*
			@return - the text in the search input, or missing value if the search is not open.
		*)
		on getAgentSearchText()
			set findWidget to my _findAgentSearchWidget()
			if findWidget is missing value then return missing value

			tell application "System Events" to tell process "Cursor"
				try
					return value of text field 1 of UI element 1 of UI element 1 of UI element 1 of findWidget
				end try
			end tell

			missing value
		end getAgentSearchText


		(*
			@return - the match counter text, e.g. "No results", or missing value if the search is not open.
		*)
		on getAgentSearchMatchSummary()
			set findWidget to my _findAgentSearchWidget()
			if findWidget is missing value then return missing value

			tell application "System Events" to tell process "Cursor"
				try
					return value of static text 1 of UI element 2 of findWidget
				end try
			end tell

			missing value
		end getAgentSearchMatchSummary


		(*
			The container is always present; the widget inside it is removed when the
			search closes, so missing value here means the search is not open.
		*)
		on _findAgentSearchWidget()
			if running of application "Cursor" is false then return missing value

			set htmlContent to getHtmlContent()
			if htmlContent is missing value then return missing value

			tell application "System Events" to tell process "Cursor"
				repeat with nextCandidatePath in AGENT_SEARCH_CONTAINER_PATH_CANDIDATES
					try
						set findContainer to htmlContent
						repeat with nextIndex in contents of nextCandidatePath
							set findContainer to UI element (contents of nextIndex) of findContainer
						end repeat
						if value of attribute "AXDOMClassList" of findContainer contains "composer-find-widget-container" then
							try
								return UI element 1 of UI element 1 of findContainer
							end try
							return missing value
						end if
					end try
				end repeat
			end tell
			missing value
		end _findAgentSearchWidget
	end script
end decorate
