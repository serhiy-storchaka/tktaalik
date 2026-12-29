# The application icon: on X11 the windows' _NET_WM_ICON; on Wayland the
# app_id, the name of the .desktop file the compositor takes the icon from
# (wm iconphoto does nothing there).
source [file join [file dirname [info script]] common.tcl]
if {[tk windowingsystem] eq "wayland"} {
    # Under the headless sway of wl-run.sh, asked for its windows.  The
    # application started as it is, not sourced: it names itself only when
    # it runs as the application.  Its settings here.
    set socks [glob -nocomplain -directory $env(XDG_RUNTIME_DIR) sway-ipc.*.sock]
    if {[auto_execok swaymsg] eq "" || [llength $socks] != 1} {
        puts "== $T(name): skipped (needs swaymsg and the sway of wl-run.sh)"
        exit 0
    }
    proc appIds {} {
        regexp -all -inline {"app_id": "[^"]*"} [exec swaymsg -s [lindex $::socks 0] -t get_tree]
    }
    wm withdraw .
    set pid [exec env XDG_CONFIG_HOME=$T(tmp)/config [info nameofexecutable] \
        [file join $T(dir) .. tktaalik] $T(repo) >& $T(tmp)/app.out &]
    waitUntil {[llength [appIds]]}
    check "app_id: [appIds]" {[appIds] eq {{"app_id": "tktaalik"}}}
    set f [open [file join $T(dir) .. tools tktaalik.desktop]]
    set desktop [read $f]
    close $f
    check "the .desktop file of that name: its icon" {[regexp -line {^Icon=tktaalik$} $desktop]}
    exec kill $pid
    done
}
if {[auto_execok xprop] eq "" || [auto_execok xwininfo] eq ""} {
    puts "== $T(name): skipped (needs xprop and xwininfo)"
    exit 0
}
tktaalik::main tickets [list $T(repo)]
update
proc wrapper {w} { regexp {Parent window id: (0x[0-9a-f]+)} [exec xwininfo -id [winfo id $w] -tree] -> p; return $p }
set id [wrapper .]
set p [exec xprop -len 99999999 -id $id _NET_WM_ICON]
set sizes [lmap {- w h} [regexp -all -inline {Icon \(([0-9]+) x ([0-9]+)\)} $p] {string cat ${w}x$h}]
check "_NET_WM_ICON: $sizes" {$sizes eq {256x256 128x128 64x64 48x48 32x32 24x24 16x16}}
toplevel .x; update
check "default for new toplevels" {[catch {exec xprop -len 99999999 -id [wrapper .x] _NET_WM_ICON} r] == 0 && [string match "*Icon (256 x 256)*" $r]}
done
