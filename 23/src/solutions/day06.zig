// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var line_iterator = std.mem.tokenizeScalar(u8, input, '\n');
    var time_iterator = std.mem.tokenizeScalar(u8, line_iterator.next().?[9..], ' ');
    var dist_iterator = std.mem.tokenizeScalar(u8, line_iterator.next().?[9..], ' ');

    var combinations: u64 = 1;
    while (time_iterator.next()) |time_str| {
        if (dist_iterator.next()) |dist_str| {
            const time: u64 = try std.fmt.parseInt(u64, time_str, 10);
            const dist: u64 = try std.fmt.parseInt(u64, dist_str, 10);
            var margin: u32 = 0;
            for (0..time) |t| {
                margin += if (t * (time - t) > dist) 1 else 0;
            }
            if (margin > 0) {
                combinations *= margin;
            }
        }
    }

    return .number(combinations);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var line_iterator = std.mem.splitScalar(u8, input, '\n');
    const time_str = try trimInlineScalar(u8, allocator, line_iterator.next().?[9..], ' ');
    defer allocator.free(time_str);
    const dist_str = try trimInlineScalar(u8, allocator, line_iterator.next().?[9..], ' ');
    defer allocator.free(dist_str);

    const time: u64 = try std.fmt.parseInt(u64, time_str, 10);
    const dist: u64 = try std.fmt.parseInt(u64, dist_str, 10);
    var margin: u64 = time;
    for (0..time) |t| {
        if (t * (time - t) > dist) {
            // Margin is symmetric, therefore when I found how many are NOT included I can
            // subtract double of that. Further if I wait the whole time, thats also not
            // working therefore I account that one, too.
            margin -= 2 * (t - 1) + 1;
            break;
        }
    }

    return .number(margin);
}

fn trimInlineScalar(T: type, allocator: Allocator, input: []const T, scalar: T) ![]T {
    var accumulator: std.ArrayList(T) = .empty;
    errdefer accumulator.deinit(allocator);
    var iterator = std.mem.tokenizeScalar(T, input, scalar);
    while (iterator.next()) |token| {
        try accumulator.appendSlice(allocator, token);
    }
    return accumulator.toOwnedSlice(allocator);
}

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(288, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(71503, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\Time:      7  15   30
    \\Distance:  9  40  200
    \\
;
