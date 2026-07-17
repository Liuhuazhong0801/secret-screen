on run arguments
    set folderPath to item 1 of arguments

    with timeout of 20 seconds
        tell application "Finder"
            set targetFolder to folder (POSIX file folderPath as alias)
            open targetFolder
            delay 1

            set dmgWindow to container window of targetFolder
            set current view of dmgWindow to icon view
            set toolbar visible of dmgWindow to false
            set statusbar visible of dmgWindow to false
            set pathbar visible of dmgWindow to false
            set sidebar width of dmgWindow to 0
            set bounds of dmgWindow to {180, 180, 820, 600}

            set iconOptions to icon view options of dmgWindow
            set arrangement of iconOptions to not arranged
            set icon size of iconOptions to 112
            set text size of iconOptions to 14

            set position of item "Secret Screen.app" of targetFolder to {175, 190}
            set position of item "Applications" of targetFolder to {465, 190}

            update targetFolder without registering applications
            delay 2
            close dmgWindow
            delay 2
        end tell
    end timeout
end run
