// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    return countSpringRowsArrangements(allocator, input, 1);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    return countSpringRowsArrangements(allocator, input, 5);
}

// shared

fn countSpringRowsArrangements(allocator: Allocator, input: []const u8, fold: u64) !Result {
    const spring_rows = try parseSpringRows(allocator, input, fold);
    defer {
        for (spring_rows) |row| row.deinit(allocator);
        allocator.free(spring_rows);
    }

    var memo: std.AutoHashMapUnmanaged(Key, u64) = .empty;
    defer memo.deinit(allocator);

    var total_arrangements: u64 = 0;
    for (spring_rows) |row| {
        total_arrangements += try countSpringRowArrangements(allocator, row, &memo);
        memo.clearRetainingCapacity();
    }

    return .number(total_arrangements);
}

/// Very dense and hard to read. Core idea is to check for the next group, which positions
/// it can take (using the upperBound) and for each position pass the recursion with the
/// shortened SpringRow (indexed from after the position and one group less).
///
/// Memoization happens on a key, which is the length of the remaining string and groups,
/// which is unique within each SpringRow, therefore not reused across all rows.
fn countSpringRowArrangements(allocator: Allocator, row: SpringRow, memo: *std.AutoHashMapUnmanaged(Key, u64)) !u64 {
    if (memo.get(row.key())) |v| return v;
    if (mem.countScalar(u8, row.springs, '#') > util.mem.sum(u64, row.groups)) return (try memo.getOrPutValue(allocator, row.key(), 0)).value_ptr.*;
    var count: u64 = 0;
    const group: u64 = row.groups[0];
    const upperBound = mem.indexOfScalar(u8, row.springs[0 .. row.springs.len - group], '#') orelse row.springs.len - group;
    var index: usize = 0;
    while (index <= upperBound) {
        if (util.mem.indexOfAnySeriesPos(u8, row.springs[0 .. upperBound + group], index, "?#", group)) |i| {
            const iSubsequent = i + group;
            if (row.groups.len == 1) {
                count += @intFromBool(std.mem.indexOfScalarPos(u8, row.springs, iSubsequent, '#') == null);
            } else if (iSubsequent < row.springs.len and row.springs[iSubsequent] != '#' and row.springs[iSubsequent + 1 ..].len >= row.groups[1]) {
                count += try countSpringRowArrangements(allocator, .{ .springs = row.springs[iSubsequent + 1 ..], .groups = row.groups[1..] }, memo);
            }
            index = i + 1;
            continue;
        }
        break;
    }
    return (try memo.getOrPutValue(allocator, row.key(), count)).value_ptr.*;
}

fn parseSpringRows(allocator: Allocator, input: []const u8, fold: u64) ![]SpringRow {
    var spring_rows: std.ArrayListUnmanaged(SpringRow) = .empty;
    defer spring_rows.deinit(allocator);

    var line_iterator = std.mem.tokenizeScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        try spring_rows.append(allocator, try parseSpringRow(allocator, line, fold));
    }
    return spring_rows.toOwnedSlice(allocator);
}

fn parseSpringRow(allocator: Allocator, input: []const u8, fold: u64) !SpringRow {
    const i = std.mem.indexOfScalar(u8, input, ' ').?;
    var groups: std.ArrayListUnmanaged(u64) = .empty;
    defer groups.deinit(allocator);
    var group_iterator = std.mem.tokenizeAny(u8, input[i..], " ,");
    while (group_iterator.next()) |num_str| {
        try groups.append(allocator, try std.fmt.parseInt(u64, num_str, 10));
    }
    return .{
        .springs = try unfold(allocator, u8, input[0..i], "?", fold),
        .groups = try unfold(allocator, u64, groups.items, &.{}, fold),
    };
}

fn unfold(allocator: Allocator, comptime T: type, input: []const T, delimiter: []const T, times: u64) ![]T {
    const out = try allocator.alloc(T, input.len * times + delimiter.len * (times - 1));
    var i: usize = 0;
    for (0..times) |n| {
        if (n > 0) {
            @memcpy(out[i..][0..delimiter.len], delimiter);
            i += delimiter.len;
        }
        @memcpy(out[i..][0..input.len], input);
        i += input.len;
    }
    return out;
}

const SpringRow = struct {
    springs: []const u8,
    groups: []const u64,

    fn deinit(self: SpringRow, allocator: Allocator) void {
        allocator.free(self.springs);
        allocator.free(self.groups);
    }

    fn key(self: SpringRow) Key {
        return .{ .springs_len = self.springs.len, .groups_len = self.groups.len };
    }
};

const Key = struct { springs_len: usize, groups_len: usize };

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(21, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}
test "part_1.sample_2" {
    var result = try part_one(std.testing.allocator, sample_2);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(56, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}
test "part_1.sample_3" {
    var result = try part_one(std.testing.allocator, sample_3);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(1, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(525152, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\???.### 1,1,3
    \\.??..??...?##. 1,1,3
    \\?#?#?#?#?#?#?#? 1,3,1,6
    \\????.#...#... 4,1,1
    \\????.######..#####. 1,6,5
    \\?###???????? 3,2,1
    \\
;

const sample_2: []const u8 =
    \\?????????????????# 1,3,1,2,2,1
    \\
;

const sample_3: []const u8 =
    \\?????#?#.?#? 4,3
    \\
;
