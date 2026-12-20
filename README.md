# fangui

## Installation

Requirements: an Apple Silicon Mac (M1 or later).

**Homebrew** (from the project's tap):

```sh
brew install MatheusBasso99/fangui/fangui
sudo fangui install      # once: installs the background daemon
```

The first command adds the tap by itself; once it is added, `brew install
fangui` and `brew upgrade fangui` work by name. Homebrew builds fangui from
source, so the first install also fetches Crystal and LLVM as build
dependencies.

**From source** (needs [Crystal](https://crystal-lang.org) ≥ 1.22.3 —
`brew install crystal`):

```sh
make install             # builds and installs ~/.local/bin/fangui
sudo ~/.local/bin/fangui install
```

`sudo fangui install` is the **only** command that needs `sudo`. It copies the
binary to `/Library/PrivilegedHelperTools/fangui` and registers a LaunchDaemon
(`/Library/LaunchDaemons/fangui.daemon.plist`) that applies the curve all the
time, including after a reboot. On the first install it starts from the curve
you have already edited. After updating fangui (`brew upgrade`, or `git pull` +
`make install`), run `sudo fangui install` again; the editor warns you when the
daemon is a different version.

To remove it:

```sh
sudo fangui uninstall    # removes the daemon and hands the fans back to macOS
brew uninstall fangui    # or: make uninstall
```

## How it works

A predefined fan curve for Apple Silicon Macs (M1 or later), right in the terminal,
in the style of `mactop`. The SMC logic and the look come from
[CurveFan](https://github.com/BeastOrange/CurveFan), ported to Crystal.

```
  fangui  Apple M4 · 1 fan · 1000–4900 RPM                                           CURVE 20%
╭─ Fan ────────────────────────╮╭─ Temperatures ───────────────╮╭─ Control · delay ↑0s ↓5s ────╮
│ 1639 RPM                     ││ CPU      55.8°C  max 57°     ││ State   fangui curve         │
│ ▕████░░░░░░░░░░░░░░░░░░▏ 16% ││ GPU      50.3°C              ││ Now     60°C → 20%           │
│ range 1000–4900              ││ Memory   44.3°C              ││ Target  1764 RPM             │
│ mode  manual                 ││ Curve    56.3°C  smoothed    ││ Editing 50°C → Auto          │
╰──────────────────────────────╯╰──────────────────────────────╯╰──────────────────────────────╯
                                     56.3°C
     ╭─ Fan curve ──────────────────────▼──────────────────────────────────────────────────────╮
     │                                  ┊                                                      │
     │                                  ┊                                                      │
     │                                  ┊                                                      │
     │                                  ┊                                                      │
100% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━━━━━━━●━━━━━━━━━●│
 90% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┃┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 80% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━━━━━━━●┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 70% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┃┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 60% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━━━━━━━●┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 50% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┃┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 40% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┏━━━━━━━━━●┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 30% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┃┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 20% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━━━━━━━●┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 10% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈Auto┃┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
Auto ┤━━━━━━━━○━━━━━━━━━○━━━━━━━━━◉┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
     │                                  ┊                                                      │
     │                                  ┊                                                      │
     │                                  ┊                                                      │
     ╰────────┬─────────┬─────────┬─────────┬─────────┬─────────┬─────────┬─────────┬─────────┬╯
            <30°C      40°C      50°C      60°C      70°C      80°C      90°C     100°C   100°C<

 ←/→ temperature   ↑/↓ power   / command   q quit
```

- **X axis — temperature:** `<30°C`, `40°C`, `50°C`, … `100°C`, `100°C<`. The
  `N°C` column covers temperatures from `N-10` to `N` (e.g. `40°C` = 30–40°C).
  The axis is a ruler: each label's tick sits at its own temperature, the
  upper end of its column, so the curve steps exactly at a tick and the
  temperature marker lines up with the labels.
- **Y axis — fan power:** `Auto`, `10%`, `20%` … `100%`.
  - `Auto` = macOS controls the fan in that range (fangui touches nothing).
  - `10–100%` = a fraction of the fan's RPM range (0% = minimum, 100% =
    maximum; on an M4 with 1000–4900 RPM, 30% = 2170 RPM).
- **Curve temperature:** the hotter of the CPU average and the GPU average,
  smoothed (at most 3°C/s, as in CurveFan). The curve always ends up on the
  column the temperature is in, after the temperature has held there for the
  **delay**: by default going up is immediate and going down waits 5 seconds,
  so a 1–2 s dip does not flip the fan between manual and macOS. `/delay`
  changes both waits (see [Delay](#delay)). During a wait the Control card
  counts down: `Now 50°C → 10%  Auto in 3s`.
- **RPM:** moves toward the target by at most 600 RPM/s (as in CurveFan).

Sensors are found by reading every SMC key (`Tp*`/`Te*` = CPU, `Tg*` = GPU,
`Tm*` = memory), so it needs no per-chip table and also works on chips newer
than M5.

## Usage

```sh
fangui           # opens the editor and turns the curve on; after you quit (q) it keeps running
fangui stop      # hands the fans back to macOS until the next `fangui` or `fangui start`
fangui start     # turns the curve back on without opening the editor
fangui status    # what the daemon is doing (temperature, column, RPM)
fangui --demo    # simulated hardware — nothing is read from or written to the SMC
```

None of these need `sudo`: the editor only talks to the daemon over a socket.
`fangui stop` is remembered: after a reboot the fans stay with macOS until you
run `fangui` or `fangui start`.

Without the daemon installed, `fangui` only monitors (it shows what the curve
would do), and `sudo fangui` controls the fan only while the editor is open (as
in v0.1).

### Keys

| Action                         | Normal          | Vim mode                 |
| ------------------------------ | --------------- | ------------------------ |
| Previous / next temperature    | `←` / `→`       | `h` / `l` (and arrows)   |
| More / less fan power          | `↑` / `↓`       | `k` / `j` (and arrows)   |
| First / last column            | `Home` / `End`  | `0` / `$`                |
| Command line                   | `/`             | `/` or `:`               |
| Help                           | `?`             | `?`                      |
| Quit                           | `q`, `Ctrl+C`   | `q`, `:q`                |

### Commands

| Command                       | What it does                                                                         |
| ----------------------------- | ------------------------------------------------------------------------------------ |
| `/theme [name]`               | picks a color theme from a list with a live preview, or applies the one named        |
| `/layout [name]`              | picks what the editor shows, or applies the layout named                             |
| `/delay [up\|down] [seconds]` | how long a temperature must hold before the fan follows it (also `/buffer`)          |
| `/vim`                        | turns vim mode on/off — shows `vim mode (activated)` / `(deactivated)`, and is saved |
| `/reset`                      | restores the default curve                                                           |
| `/help`                       | shows the help                                                                       |
| `/quit`                       | quits (also `/q`, `:q`, `:wq`)                                                       |

While you type a command the footer lists the ones that match, and `Tab`
completes the name.

`/theme`, `/layout` and `/delay` without an argument open a **picker**: `↑`/`↓`
(or `Tab`, `PgUp`/`PgDn`, `Home`/`End`) move, typing filters the list, `Enter`
applies and saves, `Esc` cancels and puts the previous choice back. In vim mode
`j`/`k` move and `/` starts the filter. The screen behind the picker shows the
highlighted theme or layout right away, and the right side of the picker shows
an example of it.

### Themes

`/theme` offers 103 themes: `fangui` (the classic look, on your terminal's own
background) and the 102 palettes of the
[wavellite](https://sol-vin.github.io/wavellite/) catalog, with their names and
colors — Warm Paper, Monokai, Trash80, Solarized Dark, Catppuccin Mocha, Tokyo
Midnight, Pico-8 and so on. `/theme monokai` or `/theme solarized dark` applies
one directly; a partial name such as `/theme solar` opens the picker filtered.

A catalog palette has no "cool / warm / hot" colors, so fangui picks them: its
green, orange and red when it has them, otherwise its coolest color, a neutral
and its warmest (or brightest) one. Colors too faint to read on the theme's
background fall back to its text color. Themes need a terminal with 24-bit
color to look right; on others the nearest of the 256 xterm colors is used.

### Layouts

| Layout    | Shows                                                    | Smallest terminal |
| --------- | -------------------------------------------------------- | ----------------- |
| `default` | the three cards on top, the curve below                  | 72×24             |
| `full`    | cards, curve and the history                             | 72×28             |
| `curve`   | the curve only (title and key hints stay)                | 60×18             |
| `compact` | one status line and the curve                            | 72×19             |
| `side`    | the curve with the cards stacked in a sidebar            | 104×21            |
| `stats`   | cards and a tall history, no curve                       | 72×15             |
| `zen`     | nothing but the curve: no title, no key hints            | 50×16             |

The **history** is the curve temperature and the fan speed since the editor
opened, one column every 2 seconds, newest on the right. The keys and commands
work the same in every layout, including the ones that hide their hints.

### Delay

The delay is how many seconds the temperature must stay away from the current
column before the fan follows it — a buffer against short spikes and dips.

```
/delay 10         both directions: wait 10 s
/delay up 3       heating up: wait 3 s before the fan speeds up
/delay down 20    cooling down: wait 20 s before it slows down
/delay            pick from a list (any value from 0 to 120 can be typed)
```

The defaults are `up 0` (react at once) and `down 5`. The wait does not start
over when the temperature crosses further columns in the same direction, so a
steady climb is followed after one delay, not one per column; it does start
over if the temperature comes back. The thermal guard (105°C) never waits. The
Control card shows the delays (`delay ↑3s ↓20s`) and the countdown.

With the daemon installed the delays live in the daemon, like the curve, and
keep applying after the editor closes.

### Saved settings

Every change to the curve or the delay goes straight to the daemon
(`/Library/Application Support/fangui/state.json`) and is also saved in
`~/.config/fangui/config.json`, along with vim mode, the theme and the layout:

```json
{
  "vim_mode": true,
  "theme": "monokai",
  "layout": "full",
  "curve": [null, null, null, 20, 40, 60, 80, 100, 100],
  "delay_up": 0,
  "delay_down": 5
}
```

`null` = Auto; the numbers are the fan power in % for `<30°C` … `100°C<`.

## Safety

Manual fan control carries a thermal risk. fangui hands the fan back to macOS
(automatic mode) whenever:

- you run `fangui stop` or `sudo fangui uninstall`;
- the current column is `Auto`;
- the temperature goes above **105°C** (thermal guard);
- the sensors stop answering or the SMC returns an error;
- the daemon is terminated (`SIGTERM`/`SIGINT`/`SIGHUP`, e.g. when the Mac
  shuts down).

If the daemon crashes or is killed, launchd restarts it within ~10 s
(`KeepAlive`), and it picks the curve back up (or stays stopped, if you had run
`fangui stop`). The log is `/var/log/fangui.log`, one line per state change.

The daemon runs as root, so:

- the socket `/var/run/fangui.sock` only accepts root and the user logged in at
  the Mac's screen (checked with `getpeereid`, like CurveFan's
  `isAuthorizedPeer`); anyone else gets `not allowed`;
- libgc and pcre2 are linked statically: the binary only loads libraries that
  ship with macOS (`/usr/lib`, `/System`), never from `/opt/homebrew`, which
  the user can write to. `fangui install` checks this with `otool -L` and
  refuses to install otherwise;
- the helper lives in `/Library/PrivilegedHelperTools`, owned by root, not in
  Homebrew's directory;
- user files (`~/.config/fangui`) are read and written with the user's
  privileges, even under `sudo`.

## Memory

The daemon is tuned for low RAM use: a steady **~3.2 MB** (the "Memory" column
in Activity Monitor), 1 thread and ~0.25% of one core. The first version
reached 7 MB after 5 minutes, still growing, with 11 threads. For comparison,
an empty Crystal program takes 2 MB and `/bin/sleep` takes 1 MB. Method,
hypotheses tested and results: [`bench/README.md`](bench/README.md).

## Development

```sh
make setup    # shards install + builds bin/ameba + enables the pre-commit hook
make check    # ameba + crystal spec
make demo     # runs on simulated hardware
bench/daemon_memory.sh -m real -l poll -d 300   # daemon RAM benchmark
```

The `.githooks/pre-commit` hook runs [Ameba](https://github.com/crystal-ameba/ameba)
(configured in `.ameba.yml`) and the specs before every commit; the commit is
blocked if either fails.

Layout:

```
src/main.cr               entry point of the `fangui` command
src/fangui.cr             the Fangui module: version and requires
src/fangui/smc/           AppleSMC access over IOKit + simulator (--demo/specs)
src/fangui/hardware.cr    fans, sensors, manual-mode unlock/restore
src/fangui/curve.cr       step curve (temperature columns × levels)
src/fangui/controller.cr  applies the curve every second, hands back to macOS
src/fangui/daemon/        daemon (socket, state, launchd install/uninstall)
src/fangui/config.cr      ~/.config/fangui/config.json
src/fangui/tui/           raw terminal, keys, canvas, colors, themes
src/fangui/ui/            screen, layouts, chart, pickers, app (keys/commands), session, loop
bench/                    daemon memory benchmark
packaging/homebrew/       Homebrew formula (for the tap)
```

Releases: `packaging/homebrew/fangui.rb` is the template of the formula
published in the [`homebrew-fangui`](https://github.com/MatheusBasso99/homebrew-fangui)
tap; the steps for a new version are at the top of that file.

## Credits

SMC access, decoding, the unlock/restore sequence, rate limits and the look are
ported from [CurveFan](https://github.com/BeastOrange/CurveFan) (MIT). The
theme names and palettes come from the color catalog of
[wavellite](https://github.com/sol-vin/wavellite) (MIT). See
`THIRD_PARTY_NOTICES.md`.

## License

MIT — Matheus Basso.
