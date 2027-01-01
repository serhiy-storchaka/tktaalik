#!/bin/sh
# Runs the tests under Xvfb with each Tk in $WISH (default "wish8.6 wish9.0",
# names on PATH or paths), several at a time:
#
#   tests/run.sh [-j N] [NAME...]
#
# The tests read a repository in the shape of Tk's (they expect its
# tickets and branches), the ones that write use a scratch copy of it; some
# also one of another ticket schema and one with a forum.  They are made by
# make-repos.tcl (in $TKTAALIK_TMP/repos, again when the script or the
# Fossil changes, and each month), or TKTAALIK_REPO, TKTAALIK_REPO2 and
# TKTAALIK_FORUM name others: copies of the Tk repository, of the TIPs' and
# of the Fossil forum, as
#
#   TKTAALIK_REPO=~/src/tk.fossil tests/run.sh
#
# See tests/common.tcl for the other settings.  Each test gets its own
# FOSSIL_HOME, so ~/.fossil is not touched.  FOSSIL, if set, is the Fossil
# to test with (a path, or a name on PATH): the application uses it, and
# it comes first on PATH for the tests and scratch.sh.
#
# At the end, the slowest tests and their times (seconds).
#
# TKTAALIK_TIMEOUT: the seconds a test may run before it is stopped (120;
# the slowest take some 30 on Linux, 80 on Windows), smaller to find a
# test that hangs sooner.
#
# TKTAALIK_WAYLAND: if set (to 1), under Wayland instead, for a Tk built for
# it: each test in a headless sway of its own (wl-run.sh), as
#
#   TKTAALIK_WAYLAND=1 WISH=~/src/tk-wayland/bin/wish9.2 tests/run.sh
#
# -j N: N tests at a time (default: the processors, at most 8; each test
# that writes makes a scratch copy of the repository, kept only if the test
# fails).  The results are printed in order when all are done.
set -u
self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
cd "$(dirname "$0")"

# One test (run by the main part below, several at a time): run.sh --one
# WISH TEST DISPLAY.  Its output goes to $TKTAALIK_TMP/out/WISH-TEST.
if [ "${1:-}" = --one ]; then
    w=$2; t=$3; display=$4
    # (A Tk given by its path: named by the file.)
    n=${w##*/}
    # (Each Tk its own directory: the tests of both run at the same time.)
    export TKTAALIK_TMP=$TKTAALIK_TMP/$n
    mkdir -p "$TKTAALIK_TMP"
    home=$TKTAALIK_TMP/home-$t
    rm -rf "$home"; mkdir -p "$home"
    unset TKTAALIK_SCRATCH
    scratch=""
    log=$TKTAALIK_TMP/../out/$n-$t
    # The tests that write ("need scratch") get a scratch copy.
    if grep -q '^need scratch' "$t.tcl"; then
        opt=""; [ "$t" = stash-search ] && opt=--stashes
        scratch=$TKTAALIK_TMP/scratch-$t
        if ! sh scratch.sh "$scratch" $opt >/dev/null 2>&1; then
            echo "$n $t: the scratch copy could not be made" > "$log.out"
            echo 1 > "$log.rc"
            exit 0
        fi
        export TKTAALIK_SCRATCH=$scratch
        home=$scratch/home
    fi
    start=$(date +%s)
    # (The tests are UTF-8: Tcl 8.6 on Windows would read them as cp1252.
    # The D-Bus session inside the display: what it starts must not get the
    # user's.)
    # (The output into a file, not read from a pipe: a process the test
    # leaves running would hold the pipe open, and the run would wait.)
    if [ -n "${TKTAALIK_WAYLAND:-}" ]; then
        FOSSIL_HOME=$home timeout ${TKTAALIK_TIMEOUT:-120} sh wl-run.sh "$w" -encoding utf-8 "$t.tcl" > "$log.full" 2>&1
    else
        FOSSIL_HOME=$home timeout ${TKTAALIK_TIMEOUT:-120} env -u WAYLAND_DISPLAY -u SWAYSOCK xvfb-run -a -n "$display" $dbus "$w" -encoding utf-8 "$t.tcl" > "$log.full" 2>&1
    fi
    rc=$?
    out=$(cat "$log.full")
    # A test that failed, crashed or was stopped can leave processes
    # running (a fossil server or fossil ui of its own): those with its
    # directories in their command line are stopped.
    if [ $rc -ne 0 ]; then
        if command -v cygpath >/dev/null 2>&1; then
            # (Windows, in Git's shell: the command lines with / or \.)
            d=$(cygpath -m "$TKTAALIK_TMP")
            powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object {
                \$_.CommandLine -and (\$_.CommandLine.Replace('\\', '/') -like '*$d/$t/*' -or
                \$_.CommandLine.Replace('\\', '/') -like '*$d/scratch-$t/*') } |
                ForEach-Object { Stop-Process -Id \$_.ProcessId -Force -ErrorAction SilentlyContinue }" >/dev/null 2>&1
        else
            pkill -f -- "$TKTAALIK_TMP/$t/" 2>/dev/null
            pkill -f -- "$TKTAALIK_TMP/scratch-$t/" 2>/dev/null
        fi
    fi
    echo $(( $(date +%s) - start )) > "$log.time"
    {
        echo "$out" | grep -E '^(FAIL|==)' | awk -v p="$n" '{print p, $0}'
        if [ $rc -ne 0 ]; then
            echo "$out" | grep -q '^==' || echo "$out" | tail -5 | awk -v p="$n $t:" '{print p, $0}'
        fi
    } > "$log.out"
    echo $rc > "$log.rc"
    # (The whole output kept for a test that failed.)
    [ $rc -eq 0 ] && rm -f "$log.full"
    # (A scratch copy is big: kept only to look at a failure.)
    [ $rc -eq 0 ] && [ -n "$scratch" ] && rm -rf "$scratch"
    exit 0
fi

jobs=""
if [ "${1:-}" = -j ]; then jobs=$2; shift 2; fi
TKTAALIK_TMP=${TKTAALIK_TMP:-${TMPDIR:-/tmp}/tktaalik-tests}
export TKTAALIK_TMP
mkdir -p "$TKTAALIK_TMP"
WISH=${WISH:-wish8.6 wish9.0}
# Another Fossil: first on PATH, as "fossil".
if [ -n "${FOSSIL:-}" ]; then
    exe=$(command -v "$FOSSIL") || { echo "FOSSIL: $FOSSIL not found"; exit 1; }
    case $exe in /*) ;; *) exe=$(pwd)/$exe ;; esac
    mkdir -p "$TKTAALIK_TMP/fossil-bin"
    ln -sf "$exe" "$TKTAALIK_TMP/fossil-bin/fossil"
    PATH=$TKTAALIK_TMP/fossil-bin:$PATH
    export FOSSIL PATH
    echo "With $(fossil version | head -1)"
fi
# Tk 9.1 with accessibility needs a D-Bus session, and Tk 9.2 asks the
# desktop's portal on it: a private one, which starts no services (under
# Wayland wl-run.sh makes it).  Neither may get the user's display: under
# Xvfb no WAYLAND_DISPLAY.
dbus=""
command -v dbus-run-session >/dev/null 2>&1 &&
    dbus="dbus-run-session --config-file=$(pwd)/dbus-session.conf --"
export dbus
# The repositories: made for those not named, kept while the script, its
# data and the Fossil are the same, in the same month (they have events of
# the last year).
if [ -z "${TKTAALIK_REPO:-}" ] || [ -z "${TKTAALIK_REPO2:-}" ] || [ -z "${TKTAALIK_FORUM:-}" ]; then
    repos=$TKTAALIK_TMP/repos
    stamp="$(cat make-repos.tcl data/*.conf | cksum) $(fossil version) $(date +%Y-%m)"
    if [ ! -f "$repos/tk.fossil" ] || [ "$(cat "$repos/stamp" 2>/dev/null)" != "$stamp" ]; then
        rm -f "$repos/stamp"
        if [ -n "${TKTAALIK_WAYLAND:-}" ]; then
            sh wl-run.sh "${WISH%% *}" -encoding utf-8 make-repos.tcl "$repos"
        else
            env -u WAYLAND_DISPLAY -u SWAYSOCK xvfb-run -a $dbus "${WISH%% *}" -encoding utf-8 make-repos.tcl "$repos"
        fi
        if [ $? -ne 0 ]; then
            echo "The test repositories could not be made (make-repos.tcl)"
            exit 1
        fi
        echo "$stamp" > "$repos/stamp"
    fi
    TKTAALIK_REPO=${TKTAALIK_REPO:-$repos/tk.fossil}
    TKTAALIK_REPO2=${TKTAALIK_REPO2:-$repos/tips.fossil}
    TKTAALIK_FORUM=${TKTAALIK_FORUM:-$repos/forum.fossil}
fi
TKTAALIK_REPO=$(cd "$(dirname "$TKTAALIK_REPO")" && pwd)/$(basename "$TKTAALIK_REPO")
export TKTAALIK_REPO TKTAALIK_REPO2 TKTAALIK_FORUM
if [ -z "$jobs" ]; then
    jobs=$(nproc 2>/dev/null || echo 4)
    [ "$jobs" -gt 8 ] && jobs=8
fi
# The XTEST helper, for real mouse buttons (the tests that need it skip
# those checks without it; on X11 only).
if [ -n "${TKTAALIK_WAYLAND:-}" ]; then
    TKTAALIK_XBUTTON=""
elif [ -z "${TKTAALIK_XBUTTON:-}" ] && command -v cc >/dev/null 2>&1 &&
        cc -o "$TKTAALIK_TMP/xbutton" xbutton.c -lX11 -lXtst 2>/dev/null; then
    TKTAALIK_XBUTTON=$TKTAALIK_TMP/xbutton
fi
export TKTAALIK_XBUTTON=${TKTAALIK_XBUTTON:-}
tests=${*:-$(ls *.tcl | grep -v -x -e common.tcl -e smoke.tcl -e make-repos.tcl | sed "s/\.tcl$//")}
rm -rf "$TKTAALIK_TMP/out"; mkdir -p "$TKTAALIK_TMP/out"
# Each test its own X display number (xvfb-run -a starting from it): two
# started at once do not take the same one.
n=0
for w in $WISH; do
    for t in $tests; do
        n=$((n + 1))
        echo "$w $t $((200 + n * 3))"
    done
done | xargs -P "$jobs" -n 3 sh "$self" --one
# The results, in order.
status=0
for w in $WISH; do
    for t in $tests; do
        log=$TKTAALIK_TMP/out/${w##*/}-$t
        if [ ! -f "$log.rc" ]; then
            echo "${w##*/} $t: did not run"; status=1; continue
        fi
        cat "$log.out"
        [ "$(cat "$log.rc")" -eq 0 ] || status=1
    done
done
echo "Slowest:"
for f in "$TKTAALIK_TMP"/out/*.time; do
    [ -f "$f" ] && echo "$(cat "$f") $(basename "$f" .time)"
done | sort -rn | head -10 | awk '{printf "  %4d s  %s\n", $1, $2}'
exit $status
