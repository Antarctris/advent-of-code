//! CLI used by the shared `aoc` tool: advent-of-code <day> <part> <input-file>
//!
//! Prints only the answer of the requested part. Timing, records and the README are
//! handled by `aoc`. Part 0 only reads the input (baseline for startup + input read).
//! Exit codes: 0 = ok, 1 = usage/error, 2 = part not implemented.

const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

const solutions = @import("solutions");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 4) usage();
    const day = std.fmt.parseUnsigned(u8, args[1], 10) catch usage();
    const part = std.fmt.parseUnsigned(u8, args[2], 10) catch usage();
    const input = try Io.Dir.cwd().readFileAlloc(io, args[3], arena, .limited(1 << 26)); // 64 MiB

    inline for (solutions.days) |entry| {
        if (entry[0] == day) return runPart(entry[1], part, io, arena, input);
    }
    std.debug.print("No solution for day {d} found in src/solutions/.\n", .{day});
    std.process.exit(1);
}

fn runPart(comptime Day: type, part: u8, io: Io, arena: Allocator, input: []const u8) !void {
    var result = switch (part) {
        0 => return,
        1 => try Day.part_one(arena, input),
        2 => try Day.part_two(arena, input),
        else => usage(),
    };
    defer result.deinit();

    var buffer: [1024]u8 = undefined;
    var file_writer: Io.File.Writer = .init(.stdout(), io, &buffer);
    const stdout = &file_writer.interface;
    switch (result) {
        .Empty => std.process.exit(2),
        .Number => |n| try stdout.print("{d}\n", .{n}),
        .String => |s| try stdout.print("{s}\n", .{s.bytes}),
    }
    try stdout.flush();
}

fn usage() noreturn {
    std.debug.print("Usage: advent-of-code <day> <part 0|1|2> <input-file>\n", .{});
    std.process.exit(1);
}
