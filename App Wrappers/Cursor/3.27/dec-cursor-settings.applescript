(*
	@Purpose:
		Handlers for the Cursor Settings editor tab, including reading the Plan & Usage percentages.

	@Project:
		applescript-core-apps3

	@Build:
		./scripts/build-lib.sh 'App Wrappers/Cursor/3.27/dec-cursor-settings'

	@Created: Sun, Dec 13, 2026, at 10:00:00 AM
	@Last Modified: Sun, Dec 13, 2026, at 10:00:00 AM

	@Change Logs:
		Sun, Dec 13, 2026, at 10:00:00 AM - AI Added isSettingsVisible(), showSettings(), hideSettings(), getSettingsSection(), switchSettingsSection(), showPlanAndUsage(), getUsagePercent(), getCursorModelsUsagePercent(), getOtherModelsUsagePercent() and getUsageResetText(). See "## Settings" in ui-structure-notes.md.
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
		Manual: Show Settings
		Manual: Hide Settings
		Manual: Show Plan & Usage
		Manual: Switch Section: General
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

	if caseIndex is 1 then

	else if caseIndex is 2 then
		sut's showSettings()

	else if caseIndex is 3 then
		sut's hideSettings()

	else if caseIndex is 4 then
		sut's showPlanAndUsage()

	else if caseIndex is 5 then
		sut's switchSettingsSection("General")

	end if

	logger's infof("Is settings visible: {}", sut's isSettingsVisible())
	logger's infof("Settings section: {}", sut's getSettingsSection())
	logger's infof("Cursor Models usage %: {}", sut's getCursorModelsUsagePercent())
	logger's infof("Other Models usage %: {}", sut's getOtherModelsUsagePercent())
	logger's infof("Usage reset: {}", sut's getUsageResetText())

	spot's finish()
	logger's finish()
end spotCheck


(*  *)
on decorate(mainScript)
	loggerFactory's inject(me)

	script CursorSettingsDecorator
		property parent : mainScript

		(*
			Index paths ("UI element N", outermost first) from getHtmlContent() to the
			active editor group (editor group 1). Captured live against Cursor 3.27 on
			2026-12-13. Under it, UI element 1 > 1 > 1 is the tabs container and
			UI element 2 > 1 is the editor content, which is the settings root when
			the Cursor Settings tab is active. The second candidate is for windows with
			the primary sidebar hidden (index 9: 2 -> 1, same shift as the editor path).
			See "## Settings" in ui-structure-notes.md.
		*)
		property SETTINGS_EDITOR_GROUP_PATH_CANDIDATES : {{1, 3, 1, 1, 2, 2, 1, 2, 2, 1, 2, 1, 1, 1, 1, 2, 1}, {1, 3, 1, 1, 2, 2, 1, 2, 1, 1, 2, 1, 1, 1, 1, 2, 1}}

		(*
			Settings sidebar items in display order, used to find a section when the
			sidebar is compact (narrow) and its labels are removed from the tree.
		*)
		property SETTINGS_SECTIONS : {"General", "VS Code Settings", "Plan & Usage", "Agents", "Cloud Agents", "Models", "Voice", "Source Control", "Customize", "Browser & Network", "Code Intelligence", "Beta", "Docs"}

		property SETTINGS_TAB_PREFIX : "Cursor Settings,"


		(*
			@return - true if the Cursor Settings tab is the active editor.
		*)
		on isSettingsVisible()
			if running of application "Cursor" is false then return false

			my _findSettingsRoot() is not missing value
		end isSettingsVisible


		(* Opens (or activates) the Cursor Settings tab via Cursor > Preferences > Cursor Settings. *)
		on showSettings()
			if running of application "Cursor" is false then return
			if isSettingsVisible() then return

			tell application "System Events" to tell process "Cursor"
				set frontmost to true
				try
					click menu item "Cursor Settings" of menu 1 of menu item "Preferences" of menu 1 of menu bar item "Cursor" of menu bar 1
				end try
			end tell

			repeat 30 times
				if isSettingsVisible() then return
				delay 0.1
			end repeat
		end showSettings


		(* Closes the Cursor Settings tab by pressing its close button, whether active or not. *)
		on hideSettings()
			if running of application "Cursor" is false then return

			set settingsTab to my _findSettingsTab()
			if settingsTab is missing value then return

			tell application "System Events" to tell process "Cursor"
				try
					repeat with nextButton in buttons of toolbar 1 of settingsTab
						if description of nextButton starts with "Close" then
							click nextButton
							return
						end if
					end repeat
				end try
			end tell
		end hideSettings


		(*
			@return - the title of the settings page shown, e.g. "General" or "Plan & Usage", or missing value if the settings is not visible.
		*)
		on getSettingsSection()
			set settingsRoot to my _findSettingsRoot()
			if settingsRoot is missing value then return missing value

			tell application "System Events" to tell process "Cursor"
				try
					return name of UI element 1 of UI element 2 of settingsRoot
				end try
			end tell

			missing value
		end getSettingsSection


		(*
			Switches the settings page by pressing its sidebar item. Shows the
			settings first if needed.

			@sectionName - the sidebar label, e.g. "Plan & Usage". See SETTINGS_SECTIONS.
		*)
		on switchSettingsSection(sectionName)
			if running of application "Cursor" is false then return

			showSettings()
			if getSettingsSection() is sectionName then return

			set sectionCell to my _findSectionCell(sectionName)
			if sectionCell is missing value then return

			tell application "System Events" to tell process "Cursor"
				perform action "AXPress" of sectionCell
			end tell

			repeat 30 times
				if getSettingsSection() is sectionName then return
				delay 0.1
			end repeat
		end switchSettingsSection


		on showPlanAndUsage()
			switchSettingsSection("Plan & Usage")
		end showPlanAndUsage


		(*
			Reads a usage meter on the Plan & Usage page.

			@usageName - the meter label, e.g. "Cursor Models" or "Other Models".
			@return - the percent used as an integer, or missing value if the Plan & Usage page is not shown.
		*)
		on getUsagePercent(usageName)
			if getSettingsSection() is not "Plan & Usage" then return missing value

			set settingsRoot to my _findSettingsRoot()
			tell application "System Events" to tell process "Cursor"
				try
					repeat with nextSection in groups of settingsRoot
						repeat with nextFieldGroup in groups of nextSection
							repeat with nextEntry in groups of nextFieldGroup
								repeat with nextIndicator in progress indicators of nextEntry
									if description of nextIndicator is usageName then return (value of nextIndicator) as integer
								end repeat
							end repeat
						end repeat
					end repeat
				end try
			end tell

			missing value
		end getUsagePercent


		on getCursorModelsUsagePercent()
			getUsagePercent("Cursor Models")
		end getCursorModelsUsagePercent


		on getOtherModelsUsagePercent()
			getUsagePercent("Other Models")
		end getOtherModelsUsagePercent


		(*
			@return - e.g. "Usage limits reset on Dec 23 (10 days left)", or missing value if the Plan & Usage page is not shown.
		*)
		on getUsageResetText()
			if getSettingsSection() is not "Plan & Usage" then return missing value

			set settingsRoot to my _findSettingsRoot()
			tell application "System Events" to tell process "Cursor"
				try
					repeat with nextGroup in groups of UI element 3 of settingsRoot
						set nextText to value of static text 1 of nextGroup
						if nextText starts with "Usage limits reset" then return nextText
					end repeat
				end try
			end tell

			missing value
		end getUsageResetText


		(* The settings root is the active editor content, a group with DOM class cursor-settings-pane-outer-wrapper. *)
		on _findSettingsRoot()
			set editorGroup to my _findEditorGroup()
			if editorGroup is missing value then return missing value

			tell application "System Events" to tell process "Cursor"
				try
					set settingsRoot to UI element 1 of UI element 2 of editorGroup
					if value of attribute "AXDOMClassList" of settingsRoot contains "cursor-settings-pane-outer-wrapper" then return settingsRoot
				end try
			end tell

			missing value
		end _findSettingsRoot


		on _findSettingsTab()
			set editorGroup to my _findEditorGroup()
			if editorGroup is missing value then return missing value

			tell application "System Events" to tell process "Cursor"
				try
					repeat with nextTab in radio buttons of UI element 1 of UI element 1 of UI element 1 of editorGroup
						if description of nextTab starts with SETTINGS_TAB_PREFIX then return contents of nextTab
					end repeat
				end try
			end tell

			missing value
		end _findSettingsTab


		(*
			Finds the sidebar item by its label, or by its position among the nav
			items when the compact sidebar hides the labels.
		*)
		on _findSectionCell(sectionName)
			set settingsRoot to my _findSettingsRoot()
			if settingsRoot is missing value then return missing value

			set navCells to {}
			tell application "System Events" to tell process "Cursor"
				repeat with nextCell in groups of UI element 1 of settingsRoot
					try
						if value of attribute "AXDOMClassList" of nextCell contains "cursor-settings-sidebar-cell" then
							set end of navCells to contents of nextCell
							try
								if value of static text 1 of UI element 2 of nextCell is sectionName then return contents of nextCell
							end try
						end if
					end try
				end repeat
			end tell

			repeat with i from 1 to count of SETTINGS_SECTIONS
				if item i of SETTINGS_SECTIONS is sectionName then
					if i is greater than (count of navCells) then return missing value
					return item i of navCells
				end if
			end repeat

			missing value
		end _findSectionCell


		on _findEditorGroup()
			set htmlContent to getHtmlContent()
			if htmlContent is missing value then return missing value

			tell application "System Events" to tell process "Cursor"
				repeat with nextCandidatePath in SETTINGS_EDITOR_GROUP_PATH_CANDIDATES
					try
						set editorGroup to htmlContent
						repeat with nextIndex in contents of nextCandidatePath
							set editorGroup to UI element (contents of nextIndex) of editorGroup
						end repeat
						if value of attribute "AXDOMClassList" of UI element 1 of editorGroup contains "tabs" then return editorGroup
					end try
				end repeat
			end tell

			missing value
		end _findEditorGroup
	end script
end decorate
