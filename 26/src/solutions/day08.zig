// imports
const std = @import("std");
const mem = std.mem;
const fmt = std.fmt;
const Allocator = mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn partOne(allocator: Allocator, input: []const u8) !Result {
    const seed, const start, const length = try parseInput(input);

    const pw = try allocator.alloc(u8, length);
    defer allocator.free(pw);

    for (0..length) |i| {
        pw[i] = seed[indexOfCharAt(seed.len, start + i - 1)];
    }

    return .str(allocator, pw);
}

// brute force version of part 1
pub fn partOneBruteForce(allocator: Allocator, input: []const u8) !Result {
    const seed, const start, const length = try parseInput(input);

    var current = try allocator.alloc(u8, seed.len);
    defer allocator.free(current);
    mem.copyForwards(u8, current, seed);

    var step: u64 = 1;
    while (current.len < start + length) : (step += 1) {
        var next = try allocator.alloc(u8, current.len + step);
        @memmove(next[0..current.len], current);
        @memmove(next[current.len..], current[step - 1 .. 2 * step - 1]);
        mem.reverse(u8, next[current.len..]);
        allocator.free(current);
        current = next;
    }

    std.debug.print("\n{s}\n", .{current});
    return .str(allocator, current[start - 1 .. start + length - 1]);
}

// part 2
pub fn partTwo(allocator: Allocator, input: []const u8) !Result {
    const seed, const start, const length = try parseInput(input);
    const start_offset = 100000000000000;

    const pw = try allocator.alloc(u8, length);
    defer allocator.free(pw);

    for (0..length) |i| {
        pw[i] = seed[indexOfCharAt(seed.len, start_offset + start + i - 1)];
    }

    return .str(allocator, pw);
}

// shared

fn parseInput(input: []const u8) !struct { []const u8, u64, u64 } {
    var input_iterator = mem.tokenizeAny(u8, input, " \n");
    _ = input_iterator.next();
    const seed = input_iterator.next().?;
    _ = input_iterator.next();
    _ = input_iterator.next();
    const start = try fmt.parseInt(u64, input_iterator.next().?, 10);
    _ = input_iterator.next();
    _ = input_iterator.next();
    const length = try fmt.parseInt(u64, input_iterator.next().?, 10);
    return .{ seed, start, length };
}

/// Important: pos is an index, the puzzle wants nth element instead, so subtract 1.
fn indexOfCharAt(init_len: u64, pos: usize) usize {
    if (pos < init_len) return pos; // regular recursion end, found pos in original len
    if (pos == init_len) return 0; // early exit for fist step

    // Deprecated:
    // Search for how many steps are necessary to get to index pos
    //var steps: u64 = 1;
    //while (init_len + util.math.sumTo(u64, steps + 1) - 1 < pos) steps += 1;

    // Calculate how many steps are necessary to get to index pos using the quadratic formula
    //     ax² + bx + c = 0
    // <=> x = -b +- sqrt(b² - 4ac) / 2a
    const steps_len = pos - init_len;
    //     sumTo(step) = step(step-1)/2
    // <=> step(step-1)/2 ≤ steps_len               // *2, reform, -steps_len
    // <=> step² - step - 2steps_len ≤ 0            // quadratic formula
    // <=> step ≤ (1 + sqrt(8steps_len + 1)) / 2
    // positive path is enough and integer division truncation helps to find the exact solution
    const steps: u64 = (1 + @as(u64, std.math.sqrt(8 * steps_len + 1))) / 2;

    // Calculate index from where pos should have originated and continue recursion
    const offset = init_len + util.math.sumTo(u64, steps);
    const step_dst_pos = pos - offset;
    const step_src_pos = steps - 1 - step_dst_pos; // inverse index
    const origin = steps - 1 + step_src_pos;
    return indexOfCharAt(init_len, origin);
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try partOne(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(0, n),
        .string => |s| try std.testing.expectEqualStrings("dceacbed", s),
    }
}

test "part_1.sample_2" {
    var result = try partOne(std.testing.allocator, sample_2);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(0, n),
        .string => |s| try std.testing.expectEqualStrings("2043", s),
    }
}

test "part_2.sample_1" {
    var result = try partTwo(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(0, n),
        .string => |s| try std.testing.expectEqualStrings("edebcaac", s),
    }
}

const sample_1: []const u8 =
    \\Seed: abcde
    \\Password start: 60
    \\Password length: 8
    \\
;

const sample_2: []const u8 =
    \\Seed: 01234
    \\Password start: 12
    \\Password length: 4
    \\
;
