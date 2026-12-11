// importd
const std = @import("std");
const mem = std.mem;
const fmt = std.fmt;
const Allocator = mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn partOne(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var line_iterator = mem.tokenizeScalar(u8, input, '\n');
    var acc: i64 = 2026;
    while (line_iterator.next()) |line| {
        var it = mem.tokenizeScalar(u8, line, ' ');
        _ = it.next();
        _ = it.next();
        const a = it.next().?;
        const o = it.next().?;
        const b = it.next().?;
        const x = try fmt.parseInt(i64, if (mem.eql(u8, a, "acc")) b else a, 10);
        _ = it.next();
        _ = it.next();
        if (it.next()) |c| {
            const n = try fmt.parseInt(i64, it.next().?, 10);
            if (!con(c[0], acc, n)) continue;
        }
        acc = op(o[0], acc, x);
    }
    return .num(@intCast(acc));
}

fn op(c: u8, acc: i64, x: i64) i64 {
    return switch (c) {
        '+' => acc + x,
        '-' => x - acc,
        else => unreachable,
    };
}

fn con(c: u8, acc: i64, x: i64) bool {
    return switch (c) {
        '>' => acc > x,
        '<' => acc < x,
        else => unreachable,
    };
}

// part 2
pub fn partTwo(allocator: Allocator, input: []const u8) !Result {
    var ranges = RangeList{};
    defer ranges.deinit(allocator);
    try ranges.insert(allocator, .{ .lo = 2026, .hi = 2027 });

    var line_iterator = mem.splitBackwardsScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        var translated = RangeList{};

        if (line.len == 0) continue;
        var it = mem.tokenizeScalar(u8, line, ' ');
        _ = it.next();
        _ = it.next();
        const a = it.next().?;
        const o = it.next().?;
        const b = it.next().?;
        const x = try fmt.parseInt(i64, if (mem.eql(u8, a, "acc")) b else a, 10);
        _ = it.next();
        _ = it.next();
        if (it.next()) |c| {
            const n = try fmt.parseInt(i64, it.next().?, 10);
            const min = std.math.minInt(i64);
            const max = std.math.maxInt(i64);
            const cond: Range = if (c[0] == '<') .{ .lo = min, .hi = n } else .{ .lo = n + 1, .hi = max };
            const not_cond: Range = if (c[0] == '<') .{ .lo = n, .hi = max } else .{ .lo = min, .hi = n + 1 };
            for (ranges.items.items) |range| {
                const tr = range.revert(o[0], x).intersect(cond);
                if (tr) |r| try translated.insert(allocator, r);
                const eq = range.intersect(not_cond);
                if (eq) |r| try translated.insert(allocator, r);
            }
        } else {
            for (ranges.items.items) |r| try translated.insert(allocator, r.revert(o[0], x));
        }
        ranges.deinit(allocator);
        ranges = translated;
    }
    var sum: u64 = 0;
    for (ranges.items.items) |r| sum += @abs(r.hi - r.lo);
    return .num(sum);
}

const Range = struct {
    lo: i64,
    hi: i64,

    pub fn revert(r: Range, o: u8, x: i64) Range {
        return switch (o) {
            '+' => .{ .lo = r.lo -| x, .hi = r.hi -| x },
            '-' => .{ .lo = x -| r.hi +| 1, .hi = x -| r.lo +| 1 },
            else => unreachable,
        };
    }

    pub fn intersect(r: Range, other: Range) ?Range {
        const i = Range{ .lo = @max(r.lo, other.lo), .hi = @min(r.hi, other.hi) };
        return if (i.lo >= i.hi) null else i;
    }
};

const RangeList = struct {
    items: std.ArrayList(Range) = .empty,

    pub fn deinit(self: *RangeList, allocator: Allocator) void {
        self.items.deinit(allocator);
    }

    pub fn insert(self: *RangeList, allocator: Allocator, range: Range) !void {
        var r = range;
        var i = std.sort.upperBound(Range, self.items.items, r.lo, orderByMin);
        // Merge lo
        if (i > 0) {
            const l = self.items.items[i - 1];
            if (l.hi >= r.lo) {
                r.lo = l.lo;
                r.hi = @max(r.hi, l.hi);
                i -= 1;
                _ = self.items.orderedRemove(i);
            }
        }
        // Merge hi
        while (i < self.items.items.len) {
            const b = self.items.items[i];
            if (r.hi >= b.lo) {
                r.hi = @max(r.hi, b.hi);
                _ = self.items.orderedRemove(i);
            } else {
                break;
            }
        }
        try self.items.insert(allocator, i, r);
    }

    fn orderByMin(key: i64, item: Range) std.math.Order {
        return std.math.order(key, item.lo);
    }
};

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try partOne(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(3545, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_1" {
    var result = try partTwo(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(40, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

const sample_1: []const u8 =
    \\acc = acc + 48 if acc < 460
    \\acc = 1538 - acc
    \\acc = 2109 - acc if acc > 1055
    \\acc = acc + 513
    \\acc = acc + -8 if acc > 1554
    \\acc = 3937 - acc
    \\acc = 4773 - acc if acc > 2385
    \\acc = acc + 1 if acc > 2380
    \\acc = 4765 - acc if acc < 2382
    \\acc = acc + -1 if acc < 2384
    \\acc = 4769 - acc if acc < 2385
    \\acc = acc + -359
    \\
;
