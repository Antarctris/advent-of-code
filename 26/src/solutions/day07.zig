// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Vec2 = util.grid.Vec2;
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    return solve(allocator, input, "SHOVEL");
}

// original solution to part 1
pub fn search(allocator: Allocator, input: []const u8, needle: []const u8) !Result {
    var resolved: std.StringHashMapUnmanaged(Vec2) = .empty;
    defer resolved.deinit(allocator);
    var queue: std.ArrayListUnmanaged([]const u8) = .empty;
    defer queue.deinit(allocator);

    var line_iterator = std.mem.tokenizeScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        var key_it = std.mem.tokenizeAny(u8, line, " ,");
        const key = key_it.next().?;
        _ = key_it.next(); // skip 'is'
        const s = key_it.next().?;
        if (std.mem.eql(u8, s, "at")) {
            const x = try std.fmt.parseInt(i64, key_it.next().?, 10);
            const y = try std.fmt.parseInt(i64, key_it.next().?, 10);
            try resolved.put(allocator, key, .{ x, y });
        } else {
            try queue.append(allocator, line);
        }
    }

    while (queue.items.len > 0) {
        const len = queue.items.len;
        for (0..queue.items.len) |i| {
            var item_it = std.mem.tokenizeAny(u8, queue.items[i], " ,");
            const key = item_it.next().?;
            _ = item_it.next(); // skip 'is'
            const s1 = item_it.next().?;
            const s2 = item_it.next().?;
            _ = item_it.next().?; // skip 'from' or 'and'
            const s4 = item_it.next().?;
            if (std.mem.eql(u8, s1, "between")) {
                if (resolved.get(s2)) |a| {
                    if (resolved.get(s4)) |b| {
                        try resolved.put(allocator, key, @divTrunc(a + b, @as(Vec2, @splat(2))));
                        _ = queue.swapRemove(i);
                        break;
                    }
                }
            } else {
                if (resolved.get(s4)) |o| {
                    const x = try std.fmt.parseInt(i64, s1, 10);
                    const y = try std.fmt.parseInt(i64, s2, 10);
                    try resolved.put(allocator, key, o + Vec2{ x, y });
                    _ = queue.swapRemove(i);
                    break;
                }
            }
        }
        if (len == queue.items.len) break; // Could not resolve anymore
    }

    const shovel = resolved.get(needle).?;
    const result = try std.fmt.allocPrint(allocator, "{d},{d}", .{ shovel[0], shovel[1] });
    defer allocator.free(result);
    return .string(allocator, result);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    return solve(allocator, input, "X");
}

// shared

fn solve(allocator: Allocator, input: []const u8, needle: []const u8) !Result {
    var rows: std.ArrayListUnmanaged(Row) = .empty; // the active equations
    defer {
        for (rows.items) |*row| row.coeffs.deinit(allocator);
        rows.deinit(allocator);
    }

    var line_iterator = std.mem.tokenizeScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        var item_it = std.mem.tokenizeAny(u8, line, " ,");
        const key = item_it.next().?;
        _ = item_it.next(); // skip 'is'
        const s1 = item_it.next().?;
        const s2 = item_it.next().?;
        const s3 = item_it.next().?;
        const s4 = item_it.next(); // only on 'between' and 'from'
        var row: Row = .{};
        if (std.mem.eql(u8, s1, "between")) {
            try addTerm(allocator, &row, id(key), 2);
            try addTerm(allocator, &row, id(s2), -1);
            try addTerm(allocator, &row, id(s4.?), -1);
        } else if (std.mem.eql(u8, s3, "from")) {
            try addTerm(allocator, &row, id(key), 1);
            try addTerm(allocator, &row, id(s4.?), -1);
            const x = try std.fmt.parseFloat(f64, s1);
            const y = try std.fmt.parseFloat(f64, s2);
            row.rhs = .{ x, y };
        } else {
            try addTerm(allocator, &row, id(key), 1);
            const x = try std.fmt.parseFloat(f64, s2);
            const y = try std.fmt.parseFloat(f64, s3);
            row.rhs = .{ x, y };
        }
        try rows.append(allocator, row);
    }

    const needle_id = id(needle);
    outer: while (true) {
        for (rows.items) |row| {
            for (row.coeffs.keys()) |k| {
                if (k != needle_id) {
                    try eliminate(allocator, &rows, k);
                    continue :outer;
                }
            }
        }
        break; // no active row mentions anything but X
    }

    for (rows.items) |row| {
        if (row.coeffs.get(needle_id)) |a| {
            const x: i64 = @intFromFloat(row.rhs[0] / a);
            const y: i64 = @intFromFloat(row.rhs[1] / a);
            const result = try std.fmt.allocPrint(allocator, "{d},{d}", .{ x, y });
            defer allocator.free(result);
            return .string(allocator, result);
        }
    }
    return .Empty; // No result
}

const Row = struct {
    coeffs: std.AutoArrayHashMapUnmanaged(u32, f64) = .empty,
    rhs: [2]f64 = .{ 0, 0 },
};

fn addTerm(allocator: Allocator, row: *Row, col: u32, v: f64) !void {
    const gop = try row.coeffs.getOrPut(allocator, col);
    if (!gop.found_existing) gop.value_ptr.* = 0;
    gop.value_ptr.* += v; // adding (not setting) handles "A between B and B" correctly
}

fn eliminate(allocator: Allocator, rows: *std.ArrayListUnmanaged(Row), col: u32) !void {
    const pi = for (rows.items, 0..) |r, i| {
        if (r.coeffs.contains(col)) break i;
    } else return; // no equation contains col (free or already gone)

    var pivot = rows.swapRemove(pi);
    defer pivot.coeffs.deinit(allocator);
    const p = pivot.coeffs.get(col).?;

    for (rows.items) |*row| {
        const f = (row.coeffs.get(col) orelse continue) / p;
        var it = pivot.coeffs.iterator();
        while (it.next()) |e| {
            const gop = try row.coeffs.getOrPut(allocator, e.key_ptr.*);
            if (!gop.found_existing) gop.value_ptr.* = 0;
            gop.value_ptr.* -= f * e.value_ptr.*;
            if (gop.value_ptr.* == 0) _ = row.coeffs.swapRemove(e.key_ptr.*);
        }
        row.rhs[0] -= f * pivot.rhs[0];
        row.rhs[1] -= f * pivot.rhs[1];
    }
}

// Pseudo-Hash, faster and no collisions
fn id(name: []const u8) u32 {
    var n: u32 = 0;
    for (name) |ch| n = n * 27 + (ch - 'A' + 1); // A=1..Z=26; 0 is reserved so "A" != "AA"
    return n;
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(0, n),
        .String => |s| try std.testing.expectEqualStrings("10185,13797", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(0, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\A is at 10606,13707
    \\B is +17,-161 from A
    \\C is -91,+60 from D
    \\E is at 10379,13888
    \\G is +0,-0 from H
    \\SHOVEL is between F and C
    \\F is at 9960,13817
    \\D is between E and B
    \\
;
