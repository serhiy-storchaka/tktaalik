# Notes for coding agents

Tktaalik is a Tk desktop application for Fossil repositories (see
README.md for what it does, `docs/` for how).  It is plain Tcl/Tk: no build step, no
dependencies beyond Tcl/Tk and the `fossil` executable.

## Layout

- `tktaalik`: the application: the window, the tabs, menus, shortcuts,
  settings.  Sourcing it with `::tktaalik_test` set does not start it.
- `lib/tk*.tcl`: one file per tab (`tktimeline`, `tktsearch` for Tickets,
  `tkbranches`, `tktags`, `tkfiles`, `tkcommit`, `tkstash`, `tkwiki`,
  `tkforum`, `tkfulltext` for Search), each in its own namespace with `build` (called when the tab is first shown),
  `setRepository` and `activate` procs, and `saveConfig` if the tab keeps
  settings (called on quit); `here` and `goTo` for Back and Forward
  (`tktaalik::location`, `tktaalik::navigate`).
- `lib/tkinfo.tcl`, `lib/tksettings.tcl`, `lib/tkusers.tcl`,
  `lib/tkremotes.tcl`, `lib/tkuv.tcl`, `lib/tkstats.tcl` (Statistics):
  the windows of the Repository menu (listed in
  `tktaalik::dialogs`): `window` opens one (made by `tktaalik::dialogWindow`
  the first time), `setRepository` follows the repository shown.
- `lib/tablecols.tcl`: sortable, movable, hideable `ttk::treeview` columns
  with heading and cell tooltips; use it for any new table.
- `lib/diffview.tcl`, `lib/htmltext.tcl` (HTML into a text widget, for
  rendered ticket comments), `lib/searchterms.tcl` (the search syntax),
  `lib/ticketquery.tcl`, `lib/ticketwrite.tcl` and `lib/ticketreports.tcl`
  (tickets), the parts of the large tabs (sourced at the end of the tab's
  file, in its namespace): `lib/ticketdialogs.tcl`, `lib/ticketdetails.tcl`,
  `lib/ticketattach.tcl` (Tickets), `lib/branchops.tcl` (Branches),
  `lib/bisect.tcl`, `lib/pull.tcl`, `lib/changelog.tcl` (Timeline),
  `lib/goto.tcl` (Go to: what a hash or name is, and the tab for it),
  `lib/imageview.tcl` (attachments: the kind of file and its icon, and
  an image in a window; JPEG and other formats only with the optional Img
  extension, loaded when needed),
  `lib/formattext.tcl` (a text in a chosen format with its preview: use it
  wherever text can be written in more than one format; its markup
  buttons and keys, and its Preview button),
  `lib/refpick.tcl` (references to tickets, check-ins and branches for
  formattext: what a text names, and a window to find one),
  `lib/complete.tcl` (completion in the search boxes: each tab gives its
  keys, where their values come from and their icons, `TAB::completion`),
  `lib/tagwrite.tcl` (tag, amend and reparent dialogs: `tagwrite::apply`
  runs the dry run, confirms, then runs), `lib/commitops.tcl` and
  `lib/diffopts.tcl` (the Commit tab's operations and diff options),
  `lib/config.tcl` (settings files),
  `lib/web.tcl` (a server's web forms and single sync requests through
  curl, for what has no command: forum posts),
  `lib/charts.tcl` (bars, lines and grids on a canvas, sparklines and
  diffstat bars: use it for any new chart; its tooltips, clicks, copying
  and saving, the size of the text),
  `lib/graph.tcl` (the graph of the check-ins beside the Timeline's rows,
  an image in the tree column of each),
  `lib/icons.tcl` (icons and tooltips).
- `lib/fossil.tcl` and `lib/ui.tcl`: the layer every window uses.  New
  code runs Fossil only through `fossil::` (`run ?-dir? ?-input?`,
  `runIn`, `start`/`stop`/`stopAll` for the background, `runWindow` for a
  long command with its output shown, `valueProblem`, `argOk`, `opt`,
  `mask`, `autosync`, `urlquery`, `urlDecode`; no `exec fossil`, `cd` or
  `open |fossil` of its own) and makes its dialogs only through `ui::`
  (`confirm`, `ask`, `askCancel`, `errorBox`, `infoBox`, `copy`, `openServer`, `dialog`,
  `buttons`, `form` with `-preview` and `-help`, `later`, `setText`,
  `textWindow`, `busy` and `busyHold`/`busyRelease` while waiting,
  `colours` and `colour` for every colour; no
  `tk_messageBox`, `clipboard`, modal loop, `. configure -cursor watch`
  or colour of its own).  The API is listed at the top of each file.  The tabs' short
  procs that call it with their own context (`inCheckout` with the tab's
  checkout, `sql` with its repository, `openUrl`, a `confirm` with the
  tab's title) are fine; a proc that only passes its arguments on is not:
  call the layer.
- `icons/`: PNG icons in 16, 24 and 32 pixels (the application icon up to
  256), drawn by `tools/make-icons.py` (Pillow).  Change the script and
  regenerate; do not edit the PNGs by hand.
- `install.sh`: installs a copy (`PREFIX/share/tktaalik`, the command
  `PREFIX/bin/tktaalik`, the menu launcher and icons); a new file the
  application reads at run time must be copied there too (tested by
  `tests/install.tcl`).
- `tools/`: the icon generator and the desktop launcher.

## Rules

- **Tk 8.6 and 9.0 both.**  Every change must work on both; test both.
  Where they differ, branch on `package vsatisfies [package provide Tk] 9`
  (examples: images in table cells are Tk 9 only, Tk 8.6 shows emoji; the
  mouse side buttons are bound differently, see `tktaalik::sideButtons`).
- **Colours by name, light and dark.**  A colour of a text's tag, a
  table's tag, a label or a status line is set with `ui::colours W TAG
  OPTION NAME` (TAG "" for W itself), what is drawn (charts, images) with
  `ui::colour NAME W` and `ui::whenColours`; never a colour of its own.
  The names have a light and a dark colour (`ui::palette`), the shades
  (`dim`, `faint`, `shade`...) are mixed from W's own text and background,
  and all are set again when the theme or the appearance changes: Tk 9.2
  follows the desktop's dark mode on X11 and Wayland (and keeps the
  default theme there: clam does not follow), macOS its own.  A tag with
  a background needs a text colour that can be read on it in both.  Icons
  drawn in dark lines get light ones (`NAME-dark-SIZE.png`, by
  `tools/make-icons.py`).  `tests/appearance.tcl` checks the contrast of
  every one, light, dark and light again.
- **X11 is not the only Unix.**  A Tk built for Wayland says `wayland`
  for `tk windowingsystem`: test for `win32` and `aqua`, not for `x11`.
  There positions (`winfo rootx`, `%X`) count from each toplevel, and a
  popup (`wm overrideredirect`) is drawn in the window it is transient
  for, else in the main window: make it transient for the widget's
  toplevel (as `icons::tipShow` does).
- **ASCII-only sources.**  Write non-ASCII characters as \u escapes
  (\u00b7); Tcl 8.6 on Windows reads sources in the system code page.
  Characters beyond the BMP go through `tktsearch::emoji`.  Escapes are not
  processed in braced text: help texts in braces go through
  `subst -nocommands -novariables` when shown.  Check with
  `grep -nP '[^\x00-\x7F]' tktaalik lib/*.tcl`.
- **Never write to the repository behind the user's back.**  Everything that
  changes a repository or checkout is confirmed first, and nothing syncs:
  `--nosync` on commit, update, merge, branch commands (merge and branch
  through `fossil::nosync`: Fossil 2.25 and older refuse it there); refuse
  while autosync is on.  Pushing is the user's step: only File > Push and
  Sync (`lib/pull.tcl`) push, after a confirmation of what goes.
- **Tcl 9 namespaces.**  Refer to namespace variables as `::ns::var` or
  through `variable`; relative names resolve differently in Tcl 9
  (`info commands icons::x` inside another namespace finds nothing: use
  `::icons::x`).  Do not name procs after core commands (`open`, `load`,
  `update`, `read`, `source`, `info`, `error`, `text`, `apply`, `place`):
  inside the namespace they shadow the command, also in trace and binding
  scripts that run there.  Write `::apply` in such scripts.
- **`text insert` takes text and tags in pairs**: pass `""` for a chunk
  without tags, or the next chunk becomes a tag list.
- **Choose strings with `if`, not with `?:`.**  `expr` returns a string
  that looks like a number as the number: `expr {$c ? $id : ""}` turns
  the hash 8413e79232 into Inf, 007 into 7, 0x10 into 16, and fails on
  NaN.  For hashes, names, paths, texts and lists write
  `[if {$c} {set id}]`, `[if {[dict exists $d $k]} {dict get $d $k} else {set default}]`;
  keep `?:` for numbers, booleans and fixed words.
- **Settings** live in `config::path NAME` (`~/.config/tktaalik/NAME.conf`,
  or under `$XDG_CONFIG_HOME`), a Tcl dict with one key per line written by
  `config::put`.  Keep old keys readable when changing the format.
- **Match the surrounding code**: comments in sentences that say why, not
  what; namespaced procs; no new dependencies.
- **Keep the manual (`docs/`) in step** with visible changes (tabs, keys,
  search terms, dialogs, options).  README.md is only a general overview
  (what the application is, requirements, running, where the manual is),
  with no details of the interface: they go into the manual.  The manual
  is for users, one page per tab or topic; F1 opens it through
  `help::contexts` in `lib/helpview.tcl` (a widget path prefix ->
  `page#anchor`; an anchor is the heading lowercased, other characters
  runs as "-").  A new dialog or window gets an entry there and a section
  to point at; `tests/help.tcl` checks that every page, required section,
  link and F1 target exists.  README.md and the manual use semantic line
  breaks: each sentence on a line of its own, a long one broken after a
  clause (a comma, a semicolon, a colon); not in tables and code.
- **Fossil's options**: a feature that runs a Fossil command should offer
  what its options do where that makes sense in a window, and say why not
  otherwise.  Anything that writes asks first, with Fossil's dry run (`-n`)
  in the question where the command has one; nothing is pushed or synced
  but by Push and Sync.

## Testing

The tests are in `tests/`, one script per area, run under Xvfb with each
Tk in `$WISH` (default `wish8.6 wish9.0`; for a Tk built for Wayland,
`TKTAALIK_WAYLAND=1` runs each under a headless sway of its own,
`tests/wl-run.sh`):

    tests/run.sh [-j N] [NAME...]

They run N at a time (default: the processors, at most 8), each with its
own X display, directory and scratch copy; the results come in order at
the end, then the slowest tests with their times.  The whole suite takes a
minute on Linux.  Keep tests fast: never clone or rebuild the Tk repository in
a test (a clone takes a minute: clone a small repository made in the
test), avoid queries that join every comment with every check-in, and
let a stopped command take its children with it (`fossil::kill`).

The tests read a repository in the shape of Tk's (its ticket setup, branch
and tag names, files; tickets, comments and links of the kinds they look
for), one of another ticket schema (the TIPs', with a `tip_number`, and a
technote) and one with a forum.  `tests/make-repos.tcl` makes them in a
second, small (some 500 KB), in `$TKTAALIK_TMP/repos`: `run.sh` makes them
again when the script, its data (`tests/data/*.conf`, the ticket setups)
or the Fossil changes, and each month (a ticket has changes of the last
year).  `TKTAALIK_REPO`, `TKTAALIK_REPO2` and `TKTAALIK_FORUM` name others
instead: copies of the Tk repository, of the TIPs' and of the Fossil forum,
which the tests must pass on as well.  So a test finds what it needs by
what it is (a query), not by a hash of a check-in or a post (those differ
between the two), and does not count on the size of the real ones: what a
test needs that the small repository lacks goes into `make-repos.tcl`, and
a limit of 1000 rows is tested with a lower one (`tktimeline::firstLimit`,
`tkbranches::checkinLimit`, `tkfulltext::firstLimit`).  The tests only read
them; the tests that write (Settings, Stash, applying attachments) get a
scratch copy made by `tests/scratch.sh`, and every test has its own
`FOSSIL_HOME`.  Optional: the XTEST helper `tests/xbutton.c`, which
`run.sh` compiles if it can, and the Img
extension on the `TCLLIBPATH` (`attach-images` then views a JPEG; without
it, checks that View is disabled: run it both ways).  See
`tests/common.tcl`.  `FOSSIL` runs them with another Fossil (the
application uses it, and `run.sh` puts it first on the `PATH` for the
tests): check a change with an old and a new Fossil too
(docs/configuration.md, Environment variables).  `TKTAALIK_TIMEOUT`
is how long a test may run before it is stopped (seconds, 120 by default;
the slowest take some 30 on Linux, 80 on Windows): smaller to find one
that hangs sooner.

- `tests/smoke.sh REPOSITORY...` opens every tab and window on any
  repositories (only read) and fails on an error; worth running on a few
  unlike ones (old ticket schemas, many tags, Fossil's own repository).
- A new test sources `common.tcl` and uses `check LABEL CONDITION` and
  `done`; a line `need scratch` makes `run.sh` give it a scratch copy (and
  skips it without one).  Settings files of every namespace with a
  `configFile` go to the test's temporary directory.  The test files
  are UTF-8 (`run.sh` runs them with `-encoding utf-8`).
- Use the kit of `common.tcl` (listed at its end), not copies of your own:
  the message boxes, file dialogs and browser are faked for every test
  (answers set with `::answer`/`::answers`, what was shown in `::boxes`,
  `::boxArgs`, `::browsed`); `start TAB ?PATH? ?SIZE?` opens the
  application; `waitUntil COND` instead of a loop of `after`/`vwait` (it
  fails with a message instead of hanging); `whenOpen W SCRIPT` instead of
  `after N SCRIPT` to answer a modal dialog; `sql`, `labels`, `fossilIn`, `purges`.
  Define your own only for something else.
- Never run Tk tests on the user's display: their mouse and keyboard
  disturb them, and synthetic input on a real (Xwayland) display can
  trigger system prompts.  `run.sh` uses `xvfb-run` (or `wl-run.sh`), with
  the private D-Bus session inside it, which starts no services
  (`tests/dbus-session.conf`), and without `WAYLAND_DISPLAY`: services a
  session starts get its display, and must not get the user's (KDE's
  portal did, for Tk 9.2).  `common.tcl` keeps Tk 9.2 from asking the
  desktop's portal: the tests are the same on every desktop.
- Read real repositories only with read-only commands (`fossil sql
  --readonly`, `fossil cat`, `fossil diff`).  Anything that writes is
  tested on a scratch copy.
- `event generate` is not always the same as real input (the mouse side
  buttons in Tk 9 are an example); for input handling, test with real
  events (XTEST on Xvfb) as well.
- Quirks met so far: `fossil sql` reports an SQL error on its output and
  exits 0; since Fossil 2.28 `-q` is the global `--quiet` (use long
  options: `--quote`, not `-q`, for `fossil ticket`), `fossil sql -R` has no
  search functions (`fossil::hasSearch`; the Search tab warns), and the
  default output mode of `fossil sql` is no longer `-quote` (always set
  `.mode`); the SQLite shell of newer Fossils (2.29) escapes control
  characters such as the `char(2)` list separators unless told not to,
  which older ones refuse (`fossil::sqlMode` finds which).  Fossil 2.21 is
  the oldest supported (Debian LTS; 2.23 in Ubuntu 24.04): check what an
  option needs with `fossil::helpMatches` or `fossil::hasCommand` rather
  than the version.  Met so far: `--NAME=VALUE` is 2.22 and newer
  (`fossil::command` splits it), `merge-info` and `user default -v`/`""`
  2.26, `cat -o` and `settings --value` 2.23, `whatis -q` 2.23; 2.23
  ignores `diff -c 0` and takes minutes for `describe` on the Tk
  repository; before 2.26 `title()` of wiki pages and technotes is empty
  and `fossil settings` writes a multi-line value unindented; `diff
  --branch` is from `root:` up to 2.28 (with what merges brought in),
  from `merge-in:` later and on the web: name `merge-in:` itself;
  `fossil::run` (exec) turns CRLF into LF and drops the trailing
  newline, so byte-exact checks export to a file and read it in binary;
  unversioned names cannot contain white space, `uv rm` leaves a row with a
  NULL hash, and `unversioned.mtime` is in Unix seconds; attachment targets
  are the page name, the technote ID or the ticket UUID.
- In Tk 8.6 a treeview lays out rows after `see`: wait until `bbox` is not
  empty before using a row's position.  To stub a namespaced proc but keep
  calling it, rename it within its namespace (`rename ns::p ns::realP`).
- Fossil commands that ask a question read the empty stdin of
  `fossil::run` as "No": after the application's own confirmation, use the
  command's force option, or feed "y" (as `tkstash::dropAll` does).
- Modal dialogs in tests: answer them with a chain of `after` steps that
  wait for the dialog (see `tests/commit-ops.tcl`, the `steps` helper of
  `tests/timeline-edit.tcl`), so a late dialog does not miss its answer.
- Full-text search uses Fossil's SQL functions in `fossil sql`
  (`search_init`, then `search_match`, `search_score`, `search_snippet`,
  `title`, `body`); `search_match` before `search_init` crashes Fossil.
