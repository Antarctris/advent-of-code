// imports
const std = @import("std");
const mem = std.mem;
const Allocator = mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn partOne(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var distance: u64 = 0;
    var current: u8 = 'r';
    for (input) |next| {
        if (next == ' ' or next == '\n') continue;
        if (next == current) {
            distance += 6;
            continue;
        }
        const start = mem.findScalar(u8, waypoints, current).?;
        const stop = mem.findScalarPos(u8, waypoints, start, next).?;
        distance += stop - start;
        current = next;
    }

    return .num(distance);
}

const waypoints = "roygbvroygbv";

// part 2
pub fn partTwo(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var counts: [6]u64 = .{ 0, 0, 0, 0, 0, 0 };
    for (input) |next| {
        if (colorIndex(next)) |c| {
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

    return .num(distance);
}

pub fn colorIndex(char: u8) ?usize {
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
    var result = try partOne(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(16, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_2" {
    var result = try partOne(std.testing.allocator, sample_2);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(11, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_3" {
    var result = try partOne(std.testing.allocator, sample_3);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(30, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_4" {
    var result = try partOne(std.testing.allocator, sample_4);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(35, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_5" {
    var result = try partTwo(std.testing.allocator, sample_5);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(32, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_6" {
    var result = try partTwo(std.testing.allocator, sample_6);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(33, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_7" {
    var result = try partTwo(std.testing.allocator, sample_7);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(55, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_8" {
    var result = try partTwo(std.testing.allocator, sample_8);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(103, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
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
