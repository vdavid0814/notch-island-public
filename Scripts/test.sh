#!/bin/bash
# Runs the Swift Testing suite. Extra arguments go to `swift test` (e.g. --filter AppCommand).
#
# The widget snapshots (WidgetSnapshotTests) are exact only in a process of their own: suites that
# draw before them shift a few values by 1 in 255. They run only with NI_SNAPSHOTS set (verify, or
# record to write them). Without a --filter, the suite runs without them, then they run alone as a
# second step; the run fails if either does. A --filter that selects them
# does the same two steps.
#
# So does what drives widgets and Customize's editor by clicks and drags (the suites in `Driven`): beside
# other suites that click in a window of their own, clicks are lost. And so do the random widgets and texts
# (the …FuzzTests), every gesture on every widget (GestureModelTests), a swipe over the gallery's pictures and every
# song at every size of Now Playing, a minute of the main thread: beside them, a suite that looks at a fade of a sixth
# of a second comes too late. Both run only with NI_DRIVE set.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Scripts/developer-dir.sh"

cd "$ROOT"

filtered=false
filter=""
previous=""
unfiltered=()
for argument in ${@+"$@"}; do
    if [[ $previous == --filter ]]; then filtered=true; filter="$argument"
    elif [[ $argument == --filter=* ]]; then filtered=true; filter="${argument#--filter=}"
    elif [[ $argument != --filter ]]; then unfiltered+=("$argument"); fi
    previous="$argument"
done

drawing=(WidgetSnapshotTests)
driven=(ClickOnceTests EditorDriveTests InnerPanelDriveTests InspectorWritesTests NumberFieldDriveTests SongWordsPressTests WidgetPressTests)
random=(GalleryPagesTests TextFuzzTests PlacementFuzzTests GestureModelTests InspectorWorksTests NowPlayingLayoutTests TakenTextsTests NowPlayingSituationsTests)
if $filtered && ! grep -Eq -- "$filter" <<< "$(printf 'NotchIslandKitTests.%s/\n' "${drawing[@]}" "${random[@]}"; printf 'NotchIslandKitTests.Driven/%s/\n' "${driven[@]}")"; then
    exec xcrun swift test ${@+"$@"}
fi

status=0
env -u NI_SNAPSHOTS -u NI_DRIVE xcrun swift test ${@+"$@"} || status=$?
# Each in a process of its own.
for suite in "${drawing[@]}"; do
    if ! $filtered || grep -Eq -- "$filter" <<< "NotchIslandKitTests.$suite/"; then
        # The same on every Mac: not this one's Light or Dark Mode or Liquid Glass slider.
        NI_APPEARANCE=dark NI_GLASS_TINT=0 NI_SNAPSHOTS="${NI_SNAPSHOTS:-verify}" xcrun swift test ${unfiltered[@]+"${unfiltered[@]}"} --filter "$suite" || status=$?
    fi
done
# The suites named, in one process of their own.
alone() {
    local prefix="$1" suite selected=()
    shift
    for suite in "$@"; do
        if ! $filtered || grep -Eq -- "$filter" <<< "NotchIslandKitTests.$prefix$suite/"; then selected+=("$suite"); fi
    done
    (( ${#selected[@]} )) || return 0
    NI_DRIVE=1 xcrun swift test ${unfiltered[@]+"${unfiltered[@]}"} --filter "$prefix($(IFS='|'; echo "${selected[*]}"))/" || status=$?
}
alone Driven/ "${driven[@]}"
alone "" "${random[@]}"
exit "$status"
