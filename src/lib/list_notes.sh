list_notes() {
  local folder_name="$1"
  osascript 2>/dev/null <<EOF
tell application "Notes"
  try
    set noteList to every note in folder "$folder_name"
    set output to ""
    repeat with n in noteList
      set noteId to id of n
      set noteName to name of n
      set output to output & noteId & "	" & noteName & linefeed
    end repeat
    return output
  on error errMsg
    error errMsg
  end try
end tell
EOF
}
