// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;

    var id_list: [1000]u64 = std.mem.zeroes([1000]u64);

    var line_iterator = mem.tokenizeScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        const id: u64 = try std.fmt.parseInt(u64, line, 10);
        id_list[id] += 1;
    }

    var results: [3]u64 = .{ 0, 0, 0 };
    for (id_list) |count| {
        if (count > results[0]) {
            results[0] = count;
            std.mem.sort(u64, &results, {}, comptime std.sort.asc(u64));
        }
    }
    var result: u64 = 1;
    for (id_list[1..], 1..) |count, id| {
        if (std.mem.containsAtLeastScalar(u64, &results, count, 1)) {
            result *= id;
        }
    }

    return Result.number(result);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;

    var id_list: [1000]u64 = std.mem.zeroes([1000]u64);

    var line_iterator = mem.tokenizeScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        const id: u64 = try std.fmt.parseInt(u64, line, 10);
        id_list[id] += 1;
    }

    var results: [3]u64 = .{ 1000, 1000, 1000 };
    for (id_list) |count| {
        if (count != 0 and count < results[0]) {
            results[0] = count;
            std.mem.sort(u64, &results, {}, comptime std.sort.desc(u64));
        }
    }
    var result: u64 = 1;
    for (id_list[1..], 1..) |count, id| {
        if (std.mem.containsAtLeastScalar(u64, &results, count, 1)) {
            result *= id;
        }
    }

    return Result.number(result);
}

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(186276, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(193050, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\57
    \\57
    \\55
    \\57
    \\76
    \\78
    \\57
    \\45
    \\43
    \\78
    \\43
    \\76
    \\43
    \\78
    \\57
    \\45
    \\57
    \\76
    \\43
    \\43
    \\76
;
