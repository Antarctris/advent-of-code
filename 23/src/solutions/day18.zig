// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Vec2 = @Vector(2, i64);
const vec2 = util.vec.Extensions(Vec2);
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var line_iterator = std.mem.tokenizeScalar(u8, input, '\n');
    var area_sum: i64 = 0;
    var edge_sum: u64 = 0;
    var last: Vec2 = .{ 0, 0 };
    while (line_iterator.next()) |line| {
        const n: u32 = try std.fmt.parseInt(u32, std.mem.trim(u8, line[2..4], " "), 10);
        const d: Vec2 = switch (line[0]) {
            'U' => .{ 0, 1 },
            'R' => .{ 1, 0 },
            'D' => .{ 0, -1 },
            'L' => .{ -1, 0 },
            else => unreachable,
        };
        const current: Vec2 = @as(Vec2, @splat(n)) * d;
        area_sum += vec2.determinant(last, current);
        edge_sum += n;
        last += current;
    }
    area_sum += vec2.determinant(last, .{ 0, 0 });

    const area = @abs(@divFloor(area_sum, 2)) - edge_sum / 2 + 1;
    return .number(edge_sum + area);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    _ = allocator;
    var line_iterator = std.mem.tokenizeScalar(u8, input, '\n');
    var area_sum: i64 = 0;
    var edge_sum: u64 = 0;
    var last: Vec2 = .{ 0, 0 };
    while (line_iterator.next()) |line| {
        const i = std.mem.indexOfScalar(u8, line, '(').? + 2;
        const n: u32 = try std.fmt.parseInt(u32, line[i .. i + 5], 16);
        const d: Vec2 = switch (line[i + 5]) {
            '3' => .{ 0, 1 },
            '0' => .{ 1, 0 },
            '1' => .{ 0, -1 },
            '2' => .{ -1, 0 },
            else => unreachable,
        };
        const current: Vec2 = @as(Vec2, @splat(n)) * d;
        area_sum += vec2.determinant(last, current);
        edge_sum += n;
        last += current;
    }
    area_sum += vec2.determinant(last, .{ 0, 0 });

    const area = @abs(@divFloor(area_sum, 2)) - edge_sum / 2 + 1;
    return .number(edge_sum + area);
}

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(62, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(952408144115, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\R 6 (#70c710)
    \\D 5 (#0dc571)
    \\L 2 (#5713f0)
    \\D 2 (#d2c081)
    \\R 2 (#59c680)
    \\D 2 (#411b91)
    \\L 5 (#8ceee2)
    \\U 2 (#caa173)
    \\L 1 (#1b58a2)
    \\U 2 (#caa171)
    \\R 2 (#7807d2)
    \\U 3 (#a77fa3)
    \\L 2 (#015232)
    \\U 2 (#7a21e3)
    \\
;
