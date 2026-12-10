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

    var id_list: [1000]u64 = mem.zeroes([1000]u64);

    var line_iterator = mem.tokenizeScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        const id: u64 = try fmt.parseInt(u64, line, 10);
        id_list[id] += 1;
    }

    var results: [3]u64 = .{ 0, 0, 0 };
    for (id_list) |count| {
        if (count > results[0]) {
            results[0] = count;
            mem.sort(u64, &results, {}, comptime std.sort.asc(u64));
        }
    }
    var result: u64 = 1;
    for (id_list[1..], 1..) |count, id| {
        if (mem.containsAtLeastScalar(u64, &results, count, 1)) {
            result *= id;
        }
    }

    return .num(result);
}

// part 2
pub fn partTwo(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;

    var id_list: [1000]u64 = mem.zeroes([1000]u64);

    var line_iterator = mem.tokenizeScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        const id: u64 = try fmt.parseInt(u64, line, 10);
        id_list[id] += 1;
    }

    var results: [3]u64 = .{ 1000, 1000, 1000 };
    for (id_list) |count| {
        if (count != 0 and count < results[0]) {
            results[0] = count;
            mem.sort(u64, &results, {}, comptime std.sort.desc(u64));
        }
    }
    var result: u64 = 1;
    for (id_list[1..], 1..) |count, id| {
        if (mem.containsAtLeastScalar(u64, &results, count, 1)) {
            result *= id;
        }
    }

    return .num(result);
}

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try partOne(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(186276, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_1" {
    var result = try partTwo(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(193050, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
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
