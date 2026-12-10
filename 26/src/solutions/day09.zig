// imports
const std = @import("std");
const mem = std.mem;
const Allocator = mem.Allocator;

const util = @import("util");
const grid = util.grid;
const Result = util.Result;

// part 1
pub fn partOne(allocator: Allocator, input: []const u8) !Result {
    var state = try State.init(allocator, input, false);
    defer state.deinit(allocator);
    _ = try state.fill(allocator);
    return .num(calcPrintTime(state.board));
}

// part 2
pub fn partTwo(allocator: Allocator, input: []const u8) !Result {
    var state = try State.init(allocator, input, true);
    defer state.deinit(allocator);
    const start, _ = trace(state.board, .{ .p = state.board.locationOfScalar('F').?, .d = 1 });
    if (!try solve(&state, allocator, start.?)) return error.SolutionNotFound;
    return .num(calcPrintTime(state.board));
}

const Orientation = struct { p: grid.Vec2, d: u2 };

fn solve(state: *State, allocator: Allocator, o: Orientation) !bool {
    if (try state.fill(allocator) == .contradiction) return false;

    const o_traced, _ = trace(state.board, o);
    const from = o_traced orelse return state.placed == state.total; // loop closed

    const next = from.p + grid.cardinal_directions[from.d];
    const in = from.d +% 2;
    for (0..4) |d| {
        const out: u2 = @intCast(d);
        if (out == in) continue;
        const c = state.board.get(next + grid.cardinal_directions[out]) orelse continue;
        if (c != '.' and mask(c) & dmask(out +% 2) == 0) continue; // No matching connection

        const undo_len = state.undo_stack.items.len;
        if (try state.place(allocator, next, shapeOf(dmask(in) | dmask(out)).?) == .progress and try solve(state, allocator, from)) return true;
        state.undoTo(undo_len);
    }
    return false;
}

// Traces until it hits empty, or returns null on loop
fn trace(mainboard: grid.Bytes, start: Orientation) struct { ?Orientation, u64 } {
    var o = start;
    var steps: u64 = 0;
    while (true) {
        const next = o.p + grid.cardinal_directions[o.d];
        steps += 1;
        const c = mainboard.get(next) orelse unreachable;
        if (c == '.') return .{ o, steps };
        const m = mask(c) & ~dmask(o.d +% 2);
        if (m == 0) unreachable;
        o = .{ .p = next, .d = @intCast(@ctz(m)) };
        if (@reduce(.And, next == start.p)) return .{ null, steps }; // back at start: loop closed
    }
    return .{ o, steps };
}

// shared
// Directions, indexed from 0..4 from N clockwise
const N = 1;
const E = 2;
const S = 4;
const W = 8;
const shapes = "|-LF7J";
const masks = [6]u4{ N | S, E | W, N | E, E | S, S | W, W | N };

fn dmask(d: u2) u4 {
    return @as(u4, 1) << d;
}

fn mask(c: u8) u4 { // '.', '#' and unknown chars connect nowhere
    const i = mem.indexOfScalar(u8, shapes, c) orelse return 0;
    return masks[i];
}

fn shapeOf(m: u4) ?u8 {
    return shapes[mem.indexOfScalar(u4, &masks, m) orelse return null];
}

const Deduction = enum { none, progress, contradiction };

/// The board plus everything needed to undo placements and to detect loops early.
const State = struct {
    board: grid.Bytes,
    other_end: []usize, // the cell at the other end following the traces
    undo_stack: std.ArrayListUnmanaged(Undo) = .empty,
    queue: std.ArrayListUnmanaged(grid.Vec2) = .empty,
    total: usize,
    placed: usize = 0,
    loop_rule: bool, // part 1 only uses the counting rules

    // A placement changes one board cell and two other_end entries
    const Undo = struct { v: grid.Vec2, a: usize, old_a: usize, b: usize, old_b: usize };

    fn init(allocator: Allocator, input: []const u8, loop_rule: bool) !State {
        const board = try grid.Bytes.parse(allocator, input);
        var self: State = .{
            .board = board,
            .other_end = try allocator.alloc(usize, board.bytes.len),
            .total = board.bytes.len - board.countScalar('#'),
            .loop_rule = loop_rule,
        };
        errdefer self.deinit(allocator);

        // Clear the given pipes and place them again one by one, so other_end gets set up
        const given = try allocator.dupe(u8, board.bytes);
        defer allocator.free(given);
        for (board.bytes) |*c| {
            if (c.* != '#') c.* = '.';
        }
        for (given, 0..) |c, i| {
            if (mask(c) == 0) continue;
            if (try self.place(allocator, board.locationFromByteIndex(i), c) == .contradiction) return error.InvalidInput;
        }
        self.undo_stack.clearRetainingCapacity(); // the given pipes are never undone

        self.queue.clearRetainingCapacity();
        for (0..board.bytes.len) |i| try self.queue.append(allocator, self.board.locationFromByteIndex(i));
        return self;
    }

    fn deinit(self: *State, allocator: Allocator) void {
        self.board.deinit(allocator);
        allocator.free(self.other_end);
        self.undo_stack.deinit(allocator);
        self.queue.deinit(allocator);
    }

    /// Puts pipe `c` on the empty cell `v` and joins the segments it connects to.
    /// Every pipe `c` points to is expected to be '.' or a pipe pointing back.
    fn place(self: *State, allocator: Allocator, p: grid.Vec2, c: u8) !Deduction {
        const vi = self.board.byteIndexOfVec(p);
        var ends: [2]usize = .{ vi, vi }; // new ends of the joined segment
        var pipes: [2]?usize = .{ null, null }; // neighbouring pipes it connects to
        var k: usize = 0;
        for (0..4) |i| {
            const d: u2 = @intCast(i);
            if (mask(c) & dmask(d) == 0) continue;
            const q = p + grid.cardinal_directions[d];
            if ((self.board.get(q) orelse '.') != '.') {
                pipes[k] = self.board.byteIndexOfVec(q);
                ends[k] = self.other_end[self.board.byteIndexOfVec(q)];
            }
            k += 1;
        }
        // Both neighbours belong to the same segment: this closes a loop.
        // Only allowed if it is the very last cell.
        if (self.loop_rule and pipes[0] != null and pipes[1] != null and ends[0] == pipes[1].?) {
            if (self.placed + 1 != self.total) return .contradiction;
        }

        self.board.set(p, c);
        try self.undo_stack.append(allocator, .{ .v = p, .a = ends[0], .old_a = self.other_end[ends[0]], .b = ends[1], .old_b = self.other_end[ends[1]] });
        self.other_end[ends[0]] = ends[1];
        self.other_end[ends[1]] = ends[0];
        self.placed += 1;

        // Recheck the empty cells around v and around both segment ends
        for ([_]grid.Vec2{ p, self.board.locationFromByteIndex(ends[0]), self.board.locationFromByteIndex(ends[1]) }) |v| {
            for (grid.cardinal_directions) |dir| {
                if (self.board.get(v + dir) == '.') try self.queue.append(allocator, v + dir);
            }
        }
        return .progress;
    }

    fn undoTo(self: *State, len: usize) void {
        while (self.undo_stack.items.len > len) {
            const u = self.undo_stack.pop().?;
            self.other_end[u.b] = u.old_b;
            self.other_end[u.a] = u.old_a;
            self.board.set(u.v, '.');
            self.placed -= 1;
        }
        self.queue.clearRetainingCapacity();
    }

    /// Deduces until the queue is empty
    fn fill(self: *State, allocator: Allocator) !Deduction {
        while (self.queue.pop()) |v| {
            if (try self.deduce(allocator, v) == .contradiction) {
                self.queue.clearRetainingCapacity();
                return .contradiction;
            }
        }
        return .progress;
    }

    fn deduce(self: *State, allocator: Allocator, v: grid.Vec2) !Deduction {
        if (self.board.get(v).? != '.') return .none;

        var pos: u4 = 0; // connection
        var neg: u4 = 0; // blocked
        for (0..4) |i| {
            const d: u2 = @intCast(i);
            const c = self.board.get(v + grid.cardinal_directions[d]) orelse '#';
            if (c == '.') continue; // unknown, could go either way
            if (mask(c) & dmask(d +% 2) != 0) pos |= dmask(d) else neg |= dmask(d);
        }
        // Not the last two cells: then the loop rule can block sides as well
        if (self.loop_rule and self.placed + 2 < self.total) neg |= self.loopBlocked(v, pos);

        if (@popCount(pos) > 2 or @popCount(neg) > 2) return .contradiction;
        const m: u4 = if (@popCount(pos) == 2) pos else if (@popCount(neg) == 2) ~neg else return .none; // not enough info yet

        return self.place(allocator, v, shapeOf(m) orelse return .none);
    }

    /// If placement would form an invalid loop, it is blocked
    fn loopBlocked(self: State, v: grid.Vec2, pos_: u4) u4 {
        var blocked: u4 = 0;
        for (0..4) |i| {
            const d: u2 = @intCast(i);
            if (pos_ & dmask(d) == 0) continue;
            const f = self.other_end[self.board.byteIndexOfVec(v + grid.cardinal_directions[d])];
            for (0..4) |j| { // empty cells that f points into
                const fd: u2 = @intCast(j);
                if (mask(self.board.bytes[f]) & dmask(fd) == 0) continue;
                const t = self.board.locationFromByteIndex(f) + grid.cardinal_directions[fd];
                if (self.board.get(t) != '.' or @reduce(.And, t == v)) continue;
                for (0..4) |k| { // is it next to v?
                    if (@reduce(.And, v + grid.cardinal_directions[k] == t)) blocked |= dmask(@intCast(k));
                }
            }
        }
        return blocked;
    }
};

fn calcPrintTime(mainboard: grid.Bytes) u64 {
    var sum: u64 = 0;
    for (0..mainboard.height) |x| {
        for (0..mainboard.width) |y| {
            sum += (1 + 1000 * x + y) * basePrintTime(mainboard.get(.{ @intCast(x), @intCast(y) }).?);
        }
    }
    return sum;
}

fn basePrintTime(char: u8) u64 {
    return switch (char) {
        '|' => 2,
        '-' => 3,
        'F' => 5,
        '7' => 7,
        'L' => 11,
        'J' => 13,
        else => 0,
    };
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try partOne(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(290521, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_2" {
    var result = try partOne(std.testing.allocator, sample_2);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(50104, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_1.sample_3" {
    var result = try partOne(std.testing.allocator, sample_3);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(1853455, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_1" {
    var result = try partTwo(std.testing.allocator, sample_1);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(662985, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

test "part_2.sample_3" {
    var result = try partTwo(std.testing.allocator, sample_3);
    defer result.deinit(std.testing.allocator);
    switch (result) {
        .empty => return error.SkipZigTest,
        .number => |n| try std.testing.expectEqual(2663193, n),
        .string => |s| try std.testing.expectEqualStrings("", s),
    }
}

const sample_1: []const u8 =
    \\...#..
    \\......
    \\F...F.
    \\L..7..
    \\......
    \\...#..
    \\
;

const sample_2: []const u8 =
    \\F-7
    \\|#|
    \\L-J
    \\
;

const sample_3: []const u8 =
    \\..........
    \\.|.F..|...
    \\..|....-..
    \\...L.F-..J
    \\L...#...-.
    \\.....-...|
    \\..7#L..|..
    \\|.........
    \\..||..-.-.
    \\..........
    \\
;
