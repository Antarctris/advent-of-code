// imports
const std = @import("std");
const mem = std.mem;
const Allocator = mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn partOne(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var total_instructions: u64 = 0;
    var line_iterator = mem.tokenizeScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        total_instructions += getLeastInstructions(line);
    }

    return .num(total_instructions);
}

// part 2
pub fn partTwo(allocator: Allocator, input: []const u8) !Result {
    const code = try mem.replaceOwned(u8, allocator, input, "\n", "");
    defer allocator.free(code);
    const total_instructions = getLeastInstructions(code);
    return .num(total_instructions);
}

// shared

pub fn getLeastInstructions(code: []const u8) u64 {
    pattern: for (1..code.len + 1) |len| {
        for (0..len) |i| { // for each index in pattern
            var found: ?u8 = null;
            var r: usize = 0;
            // check each offset for index
            while (i + r * len < code.len) : (r += 1) {
                if (code[i + r * len] == '?') continue;
                if (found) |c| {
                    if (c != code[i + r * len]) continue :pattern;
                } else {
                    found = code[i + r * len];
                }
            }
        }
        // Only if every pattern index works
        return len;
    }
    return code.len;
}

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
        .number => |n| try std.testing.expectEqual(3, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_3" {
    var result = try partOne(std.testing.allocator, sample_3);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(5, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_4" {
    var result = try partOne(std.testing.allocator, sample_4);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(6, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_5" {
    var result = try partTwo(std.testing.allocator, sample_5);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(16, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

const sample_1: []const u8 =
    \\rgbrgbrgbr
    \\?rv
    \\o??v???y
    \\??bg?v??
    \\??b?????
    \\???
;

const sample_2: []const u8 = "rgbrgbrgbr"; // 3
const sample_3: []const u8 = "o??v???y"; // 5
const sample_4: []const u8 = "rgbo?y"; //6

const sample_5: []const u8 =
    \\rro??
    \\?g
    \\?g???
    \\??r?????
    \\??g?
    \\??
    \\yy?v?o
    \\???v
    \\b?g??
    \\?y??v?or
    \\????r?o
    \\??
    \\?????
    \\?r??v?r
    \\
;
