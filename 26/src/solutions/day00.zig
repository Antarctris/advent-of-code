// imports
const std = @import("std");
const mem = std.mem;
const fmt = std.fmt;
const Allocator = mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn partOne(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    _ = input;
    return .empty;
}

// part 2
pub fn partTwo(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    _ = input;
    return .empty;
}

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try partOne(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(0, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_1" {
    var result = try partTwo(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(0, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

const sample_1: []const u8 =
    \\
;
