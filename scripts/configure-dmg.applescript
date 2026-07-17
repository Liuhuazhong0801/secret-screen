on run arguments
    set volumeName to item 1 of arguments

    with timeout of 20 seconds
        tell application "Finder"
            tell disk volumeName
                open
                delay 1

                set dmgWindow to container window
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

                set position of item "Secret Screen.app" to {175, 190}
                set position of item "Applications" to {465, 190}

                update without registering applications
                delay 2
                close dmgWindow
            end tell
        end tell
    end timeout
end run
