# Icons for the buttons of tktaalik, and the buttons with them.
#
#   icons::get NAME ?row?        the image (search, save, clear, help, link,
#                                copy; for tickets st-*, pr-*, sv-*; for the timeline
#                                k-*), in the size that suits the default
#                                font, or with "row" a table row
#   icons::button W NAME TIP CMD a ttk::button with the icon and a tooltip
#   icons::copyButton W TIP CMD  a small flat copy button, as high as a
#                                line of text (the details of a selection)
#   icons::appIcon               the application icon, for all windows
#   icons::tooltip W TEXT        a tooltip for any widget
#   icons::tipLater W TEXT ?X Y? show a tooltip after a moment: below W, or
#                                at the screen position X Y (for a part of
#                                W, like a table cell); icons::tipHide
#
# The icons are PNG files (Tk 8.6 has no SVG) in icons/, in 16, 24 and 32
# pixels, drawn by tools/make-icons.py; those in dark lines also in light
# ones (NAME-dark-SIZE.png), taken when the theme is dark.

namespace eval icons {
    variable images {}          ;# name-size -> image
    variable copyButtons {}     ;# the copy buttons in a text
    variable tipAfter ""        ;# the pending tooltip
    # The PNG files: icons/NAME-SIZE.png, drawn by tools/make-icons.py.
    variable dir [file normalize [file join [file dirname [info script]] .. icons]]
}

proc icons::size {} {
    set line [font metrics TkDefaultFont -linespace]
    expr {$line <= 19 ? 16 : $line <= 27 ? 24 : 32}
}

# The size of an icon in a table row (a line of the default font).
proc icons::rowSize {} {
    set line [font metrics TkDefaultFont -linespace]
    expr {$line <= 22 ? 16 : $line <= 30 ? 24 : 32}
}

proc icons::get {name {where button}} {
    variable images
    set size [expr {$where eq "row" ? [rowSize] : [size]}]
    if {![dict exists $images $name-$size]} {
        dict set images $name-$size [image create photo -format png -file [File $name $size]]
    }
    dict get $images $name-$size
}

proc icons::File {name size} {
    variable dir
    set dark [file join $dir $name-dark-$size.png]
    if {[ui::dark [ttk::style lookup . -background]] && [file exists $dark]} {
        return $dark
    }
    file join $dir $name-$size.png
}

# The theme changed: the icons in the lines for it (the images are read
# again, wherever they are shown), the copy buttons on their texts.
proc icons::Recolour {} {
    variable images
    variable copyButtons
    dict for {key image} $images {
        regexp {^(.*)-(\d+)$} $key -> name size
        set file [File $name $size]
        if {[$image cget -file] ne $file} { $image configure -file $file }
    }
    set copyButtons [lmap w $copyButtons {
        if {![winfo exists $w]} continue
        $w configure -style [CopyStyle $w]
        set w
    }]
}
ui::whenColours icons::Recolour

# The application's icon, for all windows: every size, the window manager
# picks.
proc icons::appIcon {} {
    variable dir
    set images [lmap n {256 128 64 48 32 24 16} {
        image create photo -format png -file [file join $dir tktaalik-$n.png]
    }]
    wm iconphoto . -default {*}$images
}

proc icons::button {w name tip command} {
    ttk::style configure Icon.TButton -padding {6 2}
    ttk::button $w -image [get $name] -style Icon.TButton -width 0 -command $command
    tooltip $w $tip
    return $w
}

proc icons::copyButton {w tip command} {
    variable copyButtons
    ttk::button $w -image [get copy row] -style [CopyStyle $w] -takefocus 0 -command $command
    if {[$w cget -style] ne "Toolbutton"} { lappend copyButtons $w }
    tooltip $w $tip
    return $w
}

# In a text widget: on its background, not a grey square.
proc icons::CopyStyle {w} {
    set parent [string range $w 0 [string last . $w]-1]
    if {[winfo class $parent] ne "Text"} { return Toolbutton }
    set bg [$parent cget -background]
    set style Copy[string map {# "" " " ""} $bg].Toolbutton
    ttk::style configure $style -background $bg
    return $style
}

# ---------------------------------------------------------------- tooltips

proc icons::tooltip {w text} {
    # (A binding substitutes %: "100%" must be written "100%%".)
    bind $w <Enter> [string map {% %%} [list icons::tipLater $w $text]]
    bind $w <Leave> icons::tipHide
    bind $w <ButtonPress> icons::tipHide
}

# (IMAGE: an icon on the left of the text.)
proc icons::tipLater {w text {X ""} {Y ""} {image ""}} {
    variable tipAfter
    after cancel $tipAfter
    set tipAfter [after 600 [list icons::tipShow $w $text $X $Y $image]]
}

proc icons::tipShow {w text {X ""} {Y ""} {image ""}} {
    if {![winfo exists $w]} return
    set t .iconsTip
    destroy $t
    toplevel $t -background gray30 -borderwidth 0
    wm overrideredirect $t 1
    # (On Wayland a popup is drawn in the window it is transient for, else
    # in the main window, and positions count from that window.)
    wm transient $t [winfo toplevel $w]
    catch {wm attributes $t -type tooltip}
    label $t.l -text $text -justify left -background #ffffe0 -foreground black -padx 6 -pady 2 \
        -font TkTooltipFont
    if {$image ne ""} { $t.l configure -image $image -compound left }
    pack $t.l -padx 1 -pady 1
    # Below the widget, or the pointer; on the screen.
    update idletasks
    # (Hidden meanwhile: the events handled include the pointer leaving the
    # widget, for the new window under it on Windows.)
    if {![winfo exists $t] || ![winfo exists $w]} return
    if {$X eq ""} {
        set X [winfo rootx $w]
        set y [expr {[winfo rooty $w] + [winfo height $w] + 2}]
    } else {
        set y [expr {$Y + 20}]
    }
    set x [expr {min($X, [winfo screenwidth $w] - [winfo reqwidth $t])}]
    wm geometry $t +[expr {max($x, 0)}]+$y
}

proc icons::tipHide {} {
    variable tipAfter
    after cancel $tipAfter
    destroy .iconsTip
}
