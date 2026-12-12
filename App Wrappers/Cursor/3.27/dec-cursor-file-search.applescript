(*
	@Purpose:
		Handlers for the current file search (the editor's Find / Replace widget, Cmd+F).

	@Project:
		applescript-core-apps3

	@Build:
		./scripts/build-lib.sh 'App Wrappers/Cursor/3.27/dec-cursor-file-search'

	@Created: Sat, Dec 12, 2026, at 12:56:10 PM
	@Last Modified: Sat, Dec 12, 2026, at 01:20:00 PM

	@Change Logs:
		Sat, Dec 12, 2026, at 01:20:00 PM - AI Added isFileSearchVisible(), showFileSearch() (focuses the editor first), closeFileSearch(), getFileSearchText() and getFileSearchMatchSummary(). See "## File search" in ui-structure-notes.md.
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
		Manual: Show File Search
		Manual: Close File Search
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

	logger's infof("Is file search visible: {}", sut's isFileSearchVisible())
	logger's infof("File search text: {}", sut's getFileSearchText())
	logger's infof("File search match summary: {}", sut's getFileSearchMatchSummary())

	if caseIndex is 1 then

	else if caseIndex is 2 then
		sut's showFileSearch()
		logger's infof("Is file search visible after: {}", sut's isFileSearchVisible())

	else if caseIndex is 3 then
		sut's closeFileSearch()
		logger's infof("Is file search visible after: {}", sut's isFileSearchVisible())

	end if

	spot's finish()
	logger's finish()
end spotCheck


(*  *)
on decorate(mainScript)
	loggerFactory's inject(me)

	script CursorFileSearchDecorator
		property parent : mainScript

		(*
			Index paths ("UI element N", outermost first) from getHtmlContent() to the
			active editor's overlay widgets container, which holds the Find / Replace
			widget. Captured live against Cursor 3.27 on 2026-12-12. Same as the editor
			text area path up to index 20, then the 4th child instead of the 1st; the
			second candidate is for windows with the primary sidebar hidden. See
			"## File search" in ui-structure-notes.md.
		*)
		property FILE_SEARCH_OVERLAY_PATH_CANDIDATES : {{1, 3, 1, 1, 2, 2, 1, 2, 2, 1, 2, 1, 1, 1, 1, 2, 1, 2, 1, 1, 4}, {1, 3, 1, 1, 2, 2, 1, 2, 1, 1, 2, 1, 1, 1, 1, 2, 1, 2, 1, 1, 4}}


		(*
			@return - true if the Find / Replace widget of the active editor is open.
		*)
		on isFileSearchVisible()
			if running of application "Cursor" is false then return false

			set findWidget to my _findFileSearchWidget()
			if findWidget is missing value then return false

			tell application "System Events" to tell process "Cursor"
				try
					return value of attribute "AXDOMClassList" of findWidget contains "visible"
				end try
			end tell

			false
		end isFileSearchVisible


		(*
			Opens the Find / Replace widget via the Edit > Find menu item. Edit > Find
			acts on the focused part of the window (it opens the agent panel's search
			when the agent panel is focused), so the editor is focused first.
			Requires the editor decorator (focusEditor()).
		*)
		on showFileSearch()
			if running of application "Cursor" is false then return
			if isFileSearchVisible() then return

			focusEditor()
			tell application "System Events" to tell process "Cursor"
				set frontmost to true
				try
					click menu item "Find" of menu 1 of menu bar item "Edit" of menu bar 1
				end try
			end tell
		end showFileSearch


		(* Closes the Find / Replace widget by pressing its "Close (Esc)" button. *)
		on closeFileSearch()
			if running of application "Cursor" is false then return
			if not isFileSearchVisible() then return

			set findWidget to my _findFileSearchWidget()
			tell application "System Events" to tell process "Cursor"
				repeat with nextButton in buttons of findWidget
					if description of nextButton starts with "Close" then
						click nextButton
						return
					end if
				end repeat
			end tell
		end closeFileSearch


		(*
			@return - the text in the search input, or missing value if the widget is not open.
		*)
		on getFileSearchText()
			if not isFileSearchVisible() then return missing value

			set findWidget to my _findFileSearchWidget()
			tell application "System Events" to tell process "Cursor"
				try
					return value of text area 1 of UI element 1 of UI element 1 of UI element 2 of findWidget
				end try
			end tell

			missing value
		end getFileSearchText


		(*
			@return - the match counter text, e.g. "2 of 12" or "No results", or missing value if the widget is not open.
		*)
		on getFileSearchMatchSummary()
			if not isFileSearchVisible() then return missing value

			set findWidget to my _findFileSearchWidget()
			tell application "System Events" to tell process "Cursor"
				try
					return value of static text 1 of findWidget
				end try
			end tell

			missing value
		end getFileSearchMatchSummary


		(*
			The widget is created on first use and stays in the tree after closing
			(only its "visible" DOM class is removed), so missing value here means
			it has not been opened yet in the active editor.
		*)
		on _findFileSearchWidget()
			set htmlContent to getHtmlContent()
			if htmlContent is missing value then return missing value

			tell application "System Events" to tell process "Cursor"
				repeat with nextCandidatePath in FILE_SEARCH_OVERLAY_PATH_CANDIDATES
					try
						set overlayContainer to htmlContent
						repeat with nextIndex in contents of nextCandidatePath
							set overlayContainer to UI element (contents of nextIndex) of overlayContainer
						end repeat
						repeat with nextGroup in groups of overlayContainer
							if description of nextGroup is "Find / Replace" then return contents of nextGroup
						end repeat
					end try
				end repeat
			end tell
			missing value
		end _findFileSearchWidget
	end script
end decorate
