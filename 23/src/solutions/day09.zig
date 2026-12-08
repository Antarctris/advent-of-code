// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var line_iterator = mem.splitScalar(u8, input, '\n');
    var sum: i64 = 0;
    while (line_iterator.next()) |line| {
        if (line.len == 0) continue;
        sum += try getNextinSequence(allocator, line, false);
    }
    return .number(@intCast(sum));
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var line_iterator = mem.splitScalar(u8, input, '\n');
    var sum: i64 = 0;
    while (line_iterator.next()) |line| {
        if (line.len == 0) continue;
        sum += try getNextinSequence(allocator, line, true);
    }
    return .number(@intCast(sum));
}

// shared

fn getNextinSequence(allocator: Allocator, line: []const u8, reverse: bool) !i64 {
    var stack: std.ArrayListUnmanaged([]i64) = .empty;
    defer stack.deinit(allocator);

    var sequence = try parseSequence(allocator, line);
    defer allocator.free(sequence);

    if (reverse) {
        std.mem.reverse(i64, sequence);
    }

    while (!std.mem.allEqual(i64, sequence, sequence[0])) {
        var derivative = try allocator.alloc(i64, sequence.len - 1);
        for (0..sequence.len - 1) |i| {
            derivative[i] = sequence[i + 1] - sequence[i];
        }
        try stack.append(allocator, sequence);
        sequence = derivative;
    }
    var next: i64 = sequence[sequence.len - 1];
    while (stack.items.len > 0) {
        const current = stack.pop().?;
        next = current[current.len - 1] + next;
        allocator.free(sequence);
        sequence = current;
    }
    //std.debug.print("{s} => {d}\n", .{ line, next });
    return next;
}

fn parseSequence(allocator: Allocator, line: []const u8) ![]i64 {
    var sequence: std.ArrayListUnmanaged(i64) = .empty;
    defer sequence.deinit(allocator);

    var token_iterator = std.mem.tokenizeScalar(u8, line, ' ');
    while (token_iterator.next()) |token| {
        const n: i64 = try std.fmt.parseInt(i64, token, 10);
        try sequence.append(allocator, n);
    }

    return sequence.toOwnedSlice(allocator);
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(114, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(2, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\0 3 6 9 12 15
    \\1 3 6 10 15 21
    \\10 13 16 21 30 45
    \\
;
