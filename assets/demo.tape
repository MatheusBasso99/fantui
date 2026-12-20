# The README's demo GIF (assets/demo.gif). Regenerate it with `make demo-gif`:
# vhs (brew install vhs) records these frames, then ffmpeg crops the margin
# vhs leaves around the terminal and encodes the GIF. Takes about 5 minutes,
# most of it the warm-up off camera. Runs on simulated hardware (--demo) with
# a throwaway config, so neither the fans nor ~/.config/fantui are touched.
Output build/demo/frames/
Set Shell "bash"
Set FontFamily "Menlo"
Set FontSize 15
Set Width 1200
Set Height 680
Set Padding 0
Set Framerate 20
Set TypingSpeed 45ms
Set CursorBlink false

# Setup, off camera. The demo temperature follows 65 + 32·sin(2πt/90) from
# launch: the warm-up (two periods plus 36 s) fills the history and puts the
# trough (~33°C) under the curve editing at the end.
Hide
Type `export COLORTERM=truecolor PS1='' XDG_CONFIG_HOME="$(mktemp -d)"`
Enter
Type `mkdir -p "$XDG_CONFIG_HOME/fantui" && echo '{"theme":"catppuccin_mocha"}' > "$XDG_CONFIG_HOME/fantui/config.json"`
Enter
Type "clear && bin/fantui --demo"
Enter
Sleep 216s
Show

# 1 · Layouts, in Catppuccin Mocha
Sleep 2.5s
Type "/layout side"
Sleep 250ms
Enter
Sleep 2.2s
Type "/layout compact"
Sleep 250ms
Enter
Sleep 2s
Type "/layout stats"
Sleep 250ms
Enter
Sleep 2s
Type "/layout zen"
Sleep 250ms
Enter
Sleep 2s
Type "/layout full"
Sleep 250ms
Enter
Sleep 2.2s

# 2 · Themes: the picker previews live, then straight commands
Type "/theme"
Sleep 250ms
Enter
Sleep 1s
Down
Sleep 900ms
Down
Sleep 900ms
Enter
Sleep 1.4s
Type "/theme night city"
Sleep 250ms
Enter
Sleep 1.6s
Type "/theme solarized light"
Sleep 250ms
Enter
Sleep 1.6s
Type "/theme vampire count"
Sleep 250ms
Enter
Sleep 1.2s

# 3 · Curve: start the fan earlier: 40°C and 50°C go from Auto to 20%.
# The temperature sits in the 40°C column, so the fan picks it up at once.
Left
Sleep 350ms
Left
Sleep 350ms
Left
Sleep 700ms
Up
Sleep 500ms
Up
Sleep 1.6s
Right
Sleep 450ms
Up
Sleep 400ms
Up
Sleep 3.2s

Hide
Type "q"
Sleep 300ms
