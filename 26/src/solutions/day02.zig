// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var distance: u64 = 0;
    var current: u8 = 'r';
    for (input) |next| {
        if (next == ' ' or next == '\n') continue;
        if (next == current) {
            distance += 6;
            continue;
        }
        const start = std.mem.findScalar(u8, waypoints, current).?;
        const stop = std.mem.findScalarPos(u8, waypoints, start, next).?;
        distance += stop - start;
        current = next;
    }

    return Result.number(distance);
}

const waypoints = "roygbvroygbv";

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var counts: [6]u64 = .{ 0, 0, 0, 0, 0, 0 };
    for (input) |next| {
        if (color_index(next)) |c| {
            counts[c] += 1;
        }
    }
    // Furthest distance is always a repeat, so handle them in bulk (6 * amount of color)
    var current: usize = 0;
    var distance: u64 = 6 * counts[current];
    var done: [6]bool = .{ true, false, false, false, false, false };
    while (@reduce(.And, @as(@Vector(6, bool), done)) == false) {
        // Find next by trying biggest distance of colors first then come closer
        for (0..5) |i| {
            const c = (current + 5 - i) % 6;
            if (done[c]) continue;
            done[c] = true;
            if (counts[c] > 0) {
                distance += (5 - i) + 6 * (counts[c] - 1);
                current = c;
                break;
            }
        }
    }

    return Result.number(distance);
}

pub fn color_index(char: u8) ?usize {
    return switch (char) {
        'r' => 0,
        'o' => 1,
        'y' => 2,
        'g' => 3,
        'b' => 4,
        'v' => 5,
        else => null,
    };
}

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(16, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_1.sample_2" {
    var result = try part_one(std.testing.allocator, sample_2);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(11, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_1.sample_3" {
    var result = try part_one(std.testing.allocator, sample_3);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(30, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_1.sample_4" {
    var result = try part_one(std.testing.allocator, sample_4);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(35, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_5" {
    var result = try part_two(std.testing.allocator, sample_5);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(32, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_6" {
    var result = try part_two(std.testing.allocator, sample_6);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(33, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_7" {
    var result = try part_two(std.testing.allocator, sample_7);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(55, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_8" {
    var result = try part_two(std.testing.allocator, sample_8);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(103, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 = "obbvb";
const sample_2: []const u8 = "roygbv";
const sample_3: []const u8 = "vbgyor";
const sample_4: []const u8 = "vvvvvv";
const sample_5: []const u8 = "rybryb";
const sample_6: []const u8 = "vrvbvg";
const sample_7: []const u8 = "groovyyoyo";
const sample_8: []const u8 = "roygbvroygbvroygbv";
