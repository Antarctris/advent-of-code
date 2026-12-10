// imports
const std = @import("std");
const mem = std.mem;
const Allocator = mem.Allocator;

const util = @import("util");
const grid = util.grid;
const Result = util.Result;

// part 1
pub fn partOne(allocator: Allocator, input: []const u8) !Result {
    var tree_map = try grid.Bytes.parse(allocator, input);
    defer tree_map.deinit(allocator);

    var squares: u64 = 0;

    for (0..tree_map.width) |x| {
        for (0..tree_map.height) |y| {
            const current: grid.Vec2 = grid.vec2.from(.{ x, y });
            // If tree, check squares
            if (tree_map.get(current) == '#') {
                for (1..tree_map.width - x) |s| {
                    const b: grid.Vec2 = grid.vec2.from(.{ x + s, y });
                    const c: grid.Vec2 = grid.vec2.from(.{ x + s, y + s });
                    const d: grid.Vec2 = grid.vec2.from(.{ x, y + s });
                    if (!tree_map.isInBounds(c)) break;
                    if (tree_map.get(b) != '#') continue;
                    if (tree_map.get(c) != '#') continue;
                    if (tree_map.get(d) != '#') continue;
                    squares += 1;
                }
            }
        }
    }

    return .num(squares);
}

// part 2
pub fn partTwo(allocator: Allocator, input: []const u8) !Result {
    var tree_map = try grid.Bytes.parse(allocator, input);
    defer tree_map.deinit(allocator);

    var squares: u64 = 0;

    for (0..tree_map.width) |x| {
        for (0..tree_map.height) |y| {
            for (1..tree_map.width - x) |s| {
                for (0..s) |r| {
                    const a: grid.Vec2 = grid.vec2.from(.{ x + r, y });
                    const b: grid.Vec2 = grid.vec2.from(.{ x + s, y + r });
                    const c: grid.Vec2 = grid.vec2.from(.{ x + s - r, y + s });
                    const d: grid.Vec2 = grid.vec2.from(.{ x, y + s - r });
                    if (!tree_map.isInBounds(c)) break; // still suffices, x is bound by loops
                    if (tree_map.get(a) != '#') continue;
                    if (tree_map.get(b) != '#') continue;
                    if (tree_map.get(c) != '#') continue;
                    if (tree_map.get(d) != '#') continue;
                    squares += 1;
                }
            }
        }
    }

    return .num(squares);
}

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try partOne(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_2" {
    var result = try partOne(std.testing.allocator, sample_2);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_3" {
    var result = try partOne(std.testing.allocator, sample_3);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_4" {
    var result = try partOne(std.testing.allocator, sample_4);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_5" {
    var result = try partOne(std.testing.allocator, sample_5);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(2, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_6" {
    var result = try partOne(std.testing.allocator, sample_6);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(2, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_7" {
    var result = try partOne(std.testing.allocator, sample_7);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(2, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_8" {
    var result = try partOne(std.testing.allocator, sample_8);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(2, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_9" {
    var result = try partOne(std.testing.allocator, sample_9);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(5, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_10" {
    var result = try partOne(std.testing.allocator, sample_10);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(30, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_1" {
    var result = try partTwo(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_11" {
    var result = try partTwo(std.testing.allocator, sample_11);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_12" {
    var result = try partTwo(std.testing.allocator, sample_12);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_13" {
    var result = try partTwo(std.testing.allocator, sample_13);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_14" {
    var result = try partTwo(std.testing.allocator, sample_14);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(6, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_15" {
    var result = try partTwo(std.testing.allocator, sample_15);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(6, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_16" {
    var result = try partTwo(std.testing.allocator, sample_16);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(5, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_17" {
    var result = try partTwo(std.testing.allocator, sample_17);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(196, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

const sample_1: []const u8 =
    \\#...#
    \\.....
    \\.....
    \\.....
    \\#...#
;

const sample_2: []const u8 =
    \\.#..#
    \\.....
    \\.....
    \\.#..#
    \\.....
;

const sample_3: []const u8 =
    \\.....
    \\.....
    \\.##..
    \\.##..
    \\.....
;

const sample_4: []const u8 =
    \\#.###
    \\.##.#
    \\##.##
    \\.#.#.
    \\.##.#
;

const sample_5: []const u8 =
    \\#..#
    \\.##.
    \\.##.
    \\#..#
;

const sample_6: []const u8 =
    \\#...#
    \\.....
    \\..#.#
    \\.....
    \\#.#.#
;

const sample_7: []const u8 =
    \\#...#..
    \\.......
    \\..#...#
    \\.......
    \\#...#..
    \\.......
    \\..#...#
;

const sample_8: []const u8 =
    \\.##..
    \\.##.#
    \\.....
    \\#.##.
    \\..##.
;

const sample_9: []const u8 =
    \\#.#.#
    \\.....
    \\#.#.#
    \\.....
    \\#.#.#
;

const sample_10: []const u8 =
    \\#####
    \\#####
    \\#####
    \\#####
    \\#####
;

const sample_11: []const u8 =
    \\.#...
    \\....#
    \\.....
    \\#....
    \\...#.
;

const sample_12: []const u8 =
    \\..#..
    \\.....
    \\#...#
    \\.....
    \\..#..
;

const sample_13: []const u8 =
    \\....#..
    \\.......
    \\#......
    \\.......
    \\......#
    \\.......
    \\..#....
;

const sample_14: []const u8 =
    \\#..#..#
    \\.......
    \\.......
    \\#..#..#
    \\.......
    \\.......
    \\#..#..#
;

const sample_15: []const u8 =
    \\..#....
    \\....#..
    \\.#....#
    \\...#...
    \\#....#.
    \\..#....
    \\....#..
;

const sample_16: []const u8 =
    \\#.###
    \\.##.#
    \\##.##
    \\.#.#.
    \\.##.#
;

const sample_17: []const u8 =
    \\#######
    \\#######
    \\#######
    \\#######
    \\#######
    \\#######
    \\#######
;
