# Light and dark: the colours the application gives its texts, tables and
# labels (ui::colours) can be read on the background they are shown on, in
# a light palette, a dark one and the light one again; the icons and charts
# follow.  Dark is what Tk 9.2 gives (wm attributes -appearance), else a
# dark palette (tk_setPalette, as X resources give) and a dark theme (of
# the theme's elements in dark colours, as the dark themes of others).
source [file join [file dirname [info script]] common.tcl]
start tickets
foreach tab {timeline tickets branches tags files wiki} {
    tktaalik::show $tab
    update
}
# A ticket with comments (their panels), a check-in (its details).
tktaalik::show tickets
set t .tickets.main.list.t
waitUntil {[llength [$t children {}]]}
$t selection set [lindex [$t children {}] 0]
waitUntil {[llength [.tickets.main.details.nb.comments.text tag ranges cardhead]]}
tktaalik::show timeline
set t .timeline.main.list.t
waitUntil {[llength [$t children {}]]}
$t selection set [lindex [$t children {}] 0]
update
tkstats::window
update

# The contrast of two colours (WCAG): 1 to 21.
proc luminance {w colour} {
    set l 0
    foreach c [winfo rgb $w $colour] k {0.2126 0.7152 0.0722} {
        set c [expr {$c / 65535.0}]
        set c [expr {$c <= 0.03928 ? $c / 12.92 : pow(($c + 0.055) / 1.055, 2.4)}]
        set l [expr {$l + $k * $c}]
    }
    return $l
}
proc contrast {w a b} {
    set x [luminance $w $a]
    set y [luminance $w $b]
    expr {(max($x, $y) + 0.05) / (min($x, $y) + 0.05)}
}
proc windows {w} {
    set all [list $w]
    foreach c [winfo children $w] { lappend all {*}[windows $c] }
    return $all
}
# Where a tag of a text starts: the colours the text has there, the tags'
# of the highest priority over the text's own.
proc textColours {t index} {
    set fg [$t cget -foreground]
    set bg [$t cget -background]
    foreach tag [$t tag names $index] {
        if {[$t tag cget $tag -elide] eq "1"} { return {} }
        if {[$t tag cget $tag -foreground] ne ""} { set fg [$t tag cget $tag -foreground] }
        if {[$t tag cget $tag -background] ne ""} { set bg [$t tag cget $tag -background] }
    }
    list $fg $bg
}
# The texts in colours that cannot be read (contrast under 3), as
# "WINDOW TAG FG BG RATIO".
proc unreadable {} {
    set bad {}
    foreach w [windows .] {
        switch -- [winfo class $w] {
            Text {
                foreach tag [$w tag names] {
                    if {$tag eq "sel" || ([$w tag cget $tag -foreground] eq ""
                            && [$w tag cget $tag -background] eq "")} continue
                    set first [lindex [$w tag ranges $tag] 0]
                    if {$first eq "" || [$w get $first] in {"" " " "\n" "\t"}} continue
                    set c [textColours $w $first]
                    if {![llength $c]} continue
                    lassign $c fg bg
                    set r [contrast $w $fg $bg]
                    if {$r < 3} { lappend bad [list $w $tag $fg $bg [format %.1f $r]] }
                }
            }
            Treeview {
                set bg [ttk::style lookup Treeview -fieldbackground]
                if {$bg eq ""} { set bg [ttk::style lookup Treeview -background] }
                foreach tag [$w tag names] {
                    set fg [$w tag configure $tag -foreground]
                    if {$fg eq ""} continue
                    set b [$w tag configure $tag -background]
                    set r [contrast $w $fg [if {$b ne ""} {set b} else {set bg}]]
                    if {$r < 3} { lappend bad [list $w $tag $fg $bg [format %.1f $r]] }
                }
            }
            TLabel {
                set fg [$w cget -foreground]
                if {$fg eq ""} continue
                set bg [ttk::style lookup TLabel -background]
                if {$bg eq ""} { set bg [ttk::style lookup . -background] }
                set r [contrast $w $fg $bg]
                if {$r < 3} { lappend bad [list $w {} $fg $bg [format %.1f $r]] }
            }
        }
    }
    return $bad
}
# Something to check in each kind.
proc counts {} {
    set n {Text 0 Treeview 0 TLabel 0}
    dict for {key options} $ui::painted {
        set w [lindex $key 0]
        if {[winfo exists $w] && [dict exists $n [winfo class $w]]} { dict incr n [winfo class $w] }
    }
    return $n
}
# (On Windows Tk 9.2 makes only the title bar dark: the colours stay the
# system's.)
set appearance [expr {![catch {tk appearance}] && [tk windowingsystem] ne "win32"}]
proc toDark {} {
    if {$::appearance} {
        wm attributes . -appearance dark
    } else {
        tk_setPalette background #2b2b2b foreground #e8e8e8 selectColor #1e1e1e
        set ::lightTheme [ttk::style theme use]
        if {"dark" ni [ttk::style theme names]} {
            ttk::style theme create dark -parent $::lightTheme -settings {
                ttk::style configure . -background #2b2b2b -foreground #e8e8e8 \
                    -fieldbackground #1e1e1e
                ttk::style configure Treeview -background #1e1e1e -foreground #e8e8e8
            }
        }
        ttk::style theme use dark
    }
    update
}
proc toLight {} {
    if {$::appearance} {
        # (As when the desktop goes back to light: "light" itself is
        # Tk's grey for the texts too.)
        wm attributes . -appearance auto
    } else {
        tk_setPalette background #d9d9d9 foreground black selectColor #ffffff
        ttk::style theme use $::lightTheme
    }
    update
}
set chart [lindex [lmap w [windows .] {if {[winfo class $w] eq "Canvas" && [info exists charts::spec($w)]} {set w} else continue}] 0]
set d .tickets.main.details.nb.comments.text

check "coloured: [counts]" {[dict get [counts] Text] > 20 && [dict get [counts] Treeview] > 3 && [dict get [counts] TLabel] > 0}
check "light: all can be read: [unreadable]" {![llength [unreadable]]}
check "light: the error colour as before" {[ui::colour error] eq "red3"}
check "light: icons in dark lines" {![string match *-dark-* [[icons::get search] cget -file]]}
check "light: a chart on white" {$chart ne "" && [$chart cget -background] eq "white"}

toDark
check "dark: the texts dark ([$d cget -background])" {[ui::dark $d]}
check "dark: all can be read: [unreadable]" {![llength [unreadable]]}
check "dark: the panels of the comments too ([$d tag cget cardhead -background])" {[ui::dark [$d tag cget cardhead -background]]}
check "dark: a chart on dark ([$chart cget -background])" {[ui::dark [$chart cget -background]]}
# (Where the theme is dark: in Tk 9.2; clam is not, with a palette.)
set icon [[icons::get search] cget -file]
check "dark: icons in light lines where the theme is dark ($icon)" {[ui::dark [ttk::style lookup . -background]] == [string match *-dark-* $icon]}
# What changes later gets the colours of now.
ui::colours .tickets.status {} -foreground error
check "dark: a status line in the error colour of dark" {[.tickets.status cget -foreground] ne "red3"}
ui::colours .tickets.status {} -foreground ""

toLight
check "light again: all can be read: [unreadable]" {![llength [unreadable]]}
# (Not the same: Tk's palette has one background for the texts and the
# frames, which the texts keep after a dark one in Tk 9.2 too.)
check "light again: the panels light ([$d tag cget cardhead -background])" {![ui::dark [$d tag cget cardhead -background]]}
check "light again: icons in dark lines" {![string match *-dark-* [[icons::get search] cget -file]]}
check "light again: a chart on white" {[$chart cget -background] eq "white"}
done
