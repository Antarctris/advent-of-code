// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const grid = util.grid;
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var map_iterator = std.mem.tokenizeSequence(u8, input, "\n\n");
    var sum: u64 = 0;
    while (map_iterator.next()) |map_str| {
        if (map_str.len == 0) continue;
        const row_major = try grid.Bytes.parse(allocator, map_str);
        defer row_major.deinit();
        const col_major = try row_major.columnsToRows();
        defer col_major.deinit();

        if (indexOfRowMirror(row_major, 0)) |i| {
            sum += 100 * i;
        } else if (indexOfRowMirror(col_major, 0)) |i| {
            sum += i;
        }
    }
    return .number(sum);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var map_iterator = std.mem.tokenizeSequence(u8, input, "\n\n");
    var sum: u64 = 0;
    while (map_iterator.next()) |map_str| {
        if (map_str.len == 0) continue;
        const row_major = try grid.Bytes.parse(allocator, map_str);
        defer row_major.deinit();
        const col_major = try row_major.columnsToRows();
        defer col_major.deinit();

        if (indexOfRowMirror(row_major, 1)) |i| {
            sum += 100 * i;
        } else if (indexOfRowMirror(col_major, 1)) |i| {
            sum += i;
        } else {
            std.debug.print("\n{s}\n", .{map_str});
        }
    }

    return .number(sum);
}

// shared

pub fn indexOfRowMirror(map: grid.Bytes, tolerance: usize) ?usize {
    var optional_mirror: ?usize = null;
    var deviations: usize = 0;
    var row_index: usize = 1;
    while (row_index <= map.height) : (row_index += 1) {
        if (optional_mirror) |gm| {
            const lm = gm - 1;
            if (lm + gm < row_index or row_index == map.height) {
                if (deviations == tolerance) return optional_mirror; // FINISHED
            } else if (util.mem.eqlTolerance(u8, map.row(lm + gm - row_index), map.row(row_index), tolerance)) |f| {
                deviations += f;
                if (deviations <= tolerance) {
                    continue;
                }
            }

            // Only get here if not equal or tolerance exceeded
            row_index = gm;
            optional_mirror = null;
            deviations = 0;
        } else if (row_index < map.height) {
            if (util.mem.eqlTolerance(u8, map.row(row_index - 1), map.row(row_index), tolerance)) |f| {
                deviations = f;
                optional_mirror = row_index;
            }
        }
    }
    return if (deviations == tolerance) optional_mirror else null;
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(405, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(400, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_2" {
    var result = try part_two(std.testing.allocator, sample_2);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(6, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\#.##..##.
    \\..#.##.#.
    \\##......#
    \\##......#
    \\..#.##.#.
    \\..##..##.
    \\#.#.##.#.
    \\
    \\#...##..#
    \\#....#..#
    \\..##..###
    \\#####.##.
    \\#####.##.
    \\..##..###
    \\#....#..#
    \\
;

const sample_2: []const u8 =
    \\##.####
    \\..#....
    \\###....
    \\#.#....
    \\#.#....
    \\..#....
    \\###.##.
    \\#..####
    \\#.#####
    \\###....
    \\#..####
    \\.######
    \\##.####
    \\.#.....
    \\
;
