//! CLI used by the shared `aoc` tool: advent-of-code <day> <part 1|2> <input-file> [<min-runs> [<budget-ms> [<deadline-ms>]]]
//!
//! Prints only the answer of the requested part. With benchmark arguments the part is run
//! repeatedly on the already loaded input, at least <min-runs> times (default 1) and for at
//! least <budget-ms> (default 0), but no further run is started once it would likely end
//! after <deadline-ms> (default none). Without them it runs exactly once.
//! With any of them a last line `<runs> <mean-ms> <min-ms> <stddev-ms>` follows the answer.
//! Records and the README are handled by `aoc`.
//! Exit codes: 0 = ok, 1 = usage/error, 2 = part not implemented.

const std = @import("std");
const mem = std.mem;
const fmt = std.fmt;
const Io = std.Io;
const Allocator = mem.Allocator;

const solutions = @import("solutions");

const Bench = struct { min_runs: u64 = 1, budget_ms: f64 = 0, deadline_ms: f64 = std.math.inf(f64) };

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    if (args.len < 4 or args.len > 7) usage();
    const day = fmt.parseUnsigned(u8, args[1], 10) catch usage();
    const part = fmt.parseUnsigned(u8, args[2], 10) catch usage();
    const input = try Io.Dir.cwd().readFileAlloc(io, args[3], arena, .limited(1 << 26)); // 64 MiB
    var bench: Bench = .{};
    if (args.len > 4) bench.min_runs = fmt.parseUnsigned(u64, args[4], 10) catch usage();
    if (args.len > 5) bench.budget_ms = fmt.parseFloat(f64, args[5]) catch usage();
    if (args.len > 6) bench.deadline_ms = fmt.parseFloat(f64, args[6]) catch usage();
    const stats = args.len > 4;

    inline for (solutions.days) |entry| {
        if (entry[0] == day) return switch (part) {
            1 => run(entry[1].partOne, io, init.gpa, input, bench, stats),
            2 => run(entry[1].partTwo, io, init.gpa, input, bench, stats),
            else => usage(),
        };
    }
    std.debug.print("No solution for day {d} found in src/solutions/.\n", .{day});
    std.process.exit(1);
}

fn run(comptime part: anytype, io: Io, gpa: Allocator, input: []const u8, b: Bench, stats: bool) !void {
    var buffer: [1024]u8 = undefined;
    var file_writer: Io.File.Writer = .init(.stdout(), io, &buffer);
    const stdout = &file_writer.interface;

    // every run gets a fresh arena, so repeated runs neither leak nor see each other's memory
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var runs: u64 = 0;
    var total: f64 = 0;
    var squares: f64 = 0;
    var min: f64 = std.math.inf(f64);
    // the first run also counts, so a long part is not run twice just to print its answer
    while (runs == 0 or ((runs < b.min_runs or total < b.budget_ms) and total * @as(f64, @floatFromInt(runs + 1)) / @as(f64, @floatFromInt(runs)) <= b.deadline_ms)) : (runs += 1) {
        _ = arena.reset(.retain_capacity);
        const start: Io.Clock.Timestamp = .now(io, .awake);
        var result = try part(arena.allocator(), input);
        const ms = @as(f64, @floatFromInt(start.untilNow(io).raw.toNanoseconds())) / std.time.ns_per_ms;
        defer result.deinit(arena.allocator());
        if (runs == 0) switch (result) {
            .empty => std.process.exit(2),
            .number => |n| try stdout.print("{d}\n", .{n}),
            .string => |s| try stdout.print("{s}\n", .{s}),
        };
        total += ms;
        squares += ms * ms;
        min = @min(min, ms);
    }
    if (stats) {
        const mean = total / @as(f64, @floatFromInt(runs));
        try stdout.print("{d} {d} {d} {d}\n", .{ runs, mean, min, @sqrt(@max(0, squares / @as(f64, @floatFromInt(runs)) - mean * mean)) });
    }
    try stdout.flush();
}

fn usage() noreturn {
    std.debug.print("Usage: advent-of-code <day> <part 1|2> <input-file> [<min-runs> [<budget-ms> [<deadline-ms>]]]\n", .{});
    std.process.exit(1);
}
