# Year config for the shared ../aoc tool (sourced by bash, run from this directory).

AOC_LANG="Zig 0.17.1"
AOC_DAYS=25
AOC_REQUIRES=(zig)                           # tools that must be on PATH (else ../aoc loads direnv)

AOC_TEMPLATE="src/solutions/day00.zig"       # copied for a new day
AOC_SOLUTION_FMT="src/solutions/day%02d.zig" # printf format: new files, README links, save -> day mapping
AOC_WATCH=(src util build.zig)               # watched by the debug pane (input/ always is)

# Solution CLI: <cmd...> <day> <part 1|2> <input-file> [<min-runs> [<budget-ms> [<deadline-ms>]]] (see ../aoc)
AOC_CMD_DEBUG=(zig-out/bin/advent-of-code)
AOC_CMD_RELEASE=(zig-out/release/bin/advent-of-code)

aoc_build_debug() { zig build; }
aoc_build_release() { zig build -Doptimize=ReleaseSafe -p zig-out/release; }
aoc_test() { zig build "test-day$(printf %02d "$1")"; }
