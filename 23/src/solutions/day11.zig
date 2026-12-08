// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const grid = util.grid;
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    return try measureUniverse(allocator, input, 2);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    return try measureUniverse(allocator, input, 1000000);
}

// shared

pub fn measureUniverse(allocator: Allocator, input: []const u8, age_factor: u64) !Result {
    var universe = try grid.Bytes.parse(allocator, input);
    defer universe.deinit();

    var empty_cols: std.array_hash_map.Auto(u64, void) = .empty;
    defer empty_cols.deinit(allocator);
    for (0..universe.width) |i| {
        try empty_cols.put(allocator, @intCast(i), {});
    }
    var empty_rows: u64 = 0;

    var galaxies: std.ArrayListUnmanaged(grid.Vec2) = .empty;
    defer galaxies.deinit(allocator);

    for (0..universe.height) |y| {
        var empty: bool = true;
        for (0..universe.width) |x| {
            const p = grid.vec2.from(.{ x, y });
            if (universe.get(p).? == '#') {
                _ = empty_cols.fetchOrderedRemove(@intCast(x));
                empty = false;
                try galaxies.append(allocator, p + grid.vec2.from(.{ 0, empty_rows * (age_factor - 1) }));
            }
        }
        if (empty) {
            empty_rows += 1;
        }
    }
    var last: i64 = std.math.maxInt(i64);
    while (empty_cols.pop()) |col| {
        for (0..galaxies.items.len) |gi| {
            if (galaxies.items[gi][0] > col.key and galaxies.items[gi][0] < last) {
                galaxies.items[gi] += grid.vec2.from(.{ (empty_cols.keys().len + 1) * (age_factor - 1), 0 });
            }
        }
        last = @intCast(col.key);
    }
    var universe_distance: u64 = 0;
    for (0..galaxies.items.len) |gi| {
        for (gi + 1..galaxies.items.len) |di| {
            universe_distance += grid.vec2.manhattanDistance(galaxies.items[gi], galaxies.items[di]);
        }
    }
    return .number(universe_distance);
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_2" {
    var result = try measureUniverse(std.testing.allocator, example_input, 2);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(374, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_10" {
    var result = try measureUniverse(std.testing.allocator, example_input, 10);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(1030, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_100" {
    var result = try measureUniverse(std.testing.allocator, example_input, 100);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(8410, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const example_input: []const u8 =
    \\...#......
    \\.......#..
    \\#.........
    \\..........
    \\......#...
    \\.#........
    \\.........#
    \\..........
    \\.......#..
    \\#...#.....
    \\
;
