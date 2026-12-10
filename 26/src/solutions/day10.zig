// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const grid = util.grid;
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var grid_iterator = std.mem.tokenizeSequence(u8, input, "\n\n");
    var product: u64 = 1;
    while (grid_iterator.next()) |g| {
        var map = try grid.Bytes.parse(allocator, g);
        defer map.deinit(allocator);
        const starts = try map.locationsOfScalar(allocator, '@');
        defer allocator.free(starts);
        var sum: u64 = 0;
        for (starts) |start| {
            var graph = util.graph.Implicit(grid.Vec2, grid.Bytes, adjacentScalar).init(allocator, map);
            defer graph.deinit();
            const cost = try graph.dijkstra(allocator, 4, .cost, &.{start}, .{ .isEndFn = isEndScalar });
            sum += cost.cost;
        }
        product *= sum;
    }
    return .number(product);
}

fn adjacentScalar(map: grid.Bytes, buf: []struct { grid.Vec2, u64 }, p: grid.Vec2) []struct { grid.Vec2, u64 } {
    var i: usize = 0;
    for (grid.CardinalDirections) |d| {
        const q = step(map, p, d);
        if (@reduce(.And, q == p)) continue;
        buf[i] = .{ q, 1 };
        i += 1;
    }
    return buf[0..i];
}

fn isEndScalar(map: grid.Bytes, p: grid.Vec2) bool {
    return if (map.get(p)) |c| (c == 'S') else false;
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var grid_iterator = std.mem.tokenizeSequence(u8, input, "\n\n");
    var product: u64 = 1;
    while (grid_iterator.next()) |g| {
        var map = try grid.Bytes.parse(allocator, g);
        defer map.deinit(allocator);
        product *= try solveBroadcast(allocator, map);
    }
    return .number(product);
}

const max_robots = 16;
const Robots = [max_robots]grid.Vec2;

const Broadcast = struct {
    len: usize, // actual robot count
    map: grid.Bytes,
    dst: []u32,
};

/// Solve by interpreting the positions of all robots together as one node in the graph.
/// Dijkstra was too slow, so a distance map is created, containing the distance of each
/// '.' to 'S' and used as heuristic for a_star
fn solveBroadcast(allocator: Allocator, map: grid.Bytes) !u64 {
    var robot_buf: Robots = undefined;
    const starts = try map.locationsOfScalar(allocator, '@');
    defer allocator.free(starts);
    if (starts.len > max_robots) return error.NotEnoughBuffer;
    @memcpy(robot_buf[0..starts.len], starts);
    const dist = try createDistMap(allocator, map, 'S');
    defer allocator.free(dist);
    var graph = util.graph.Implicit(Robots, Broadcast, adjacentMulti).init(allocator, .{ .map = map, .len = starts.len, .dst = dist });
    defer graph.deinit();
    const cost = try graph.a_star(allocator, 4, heuristicOverDst, .cost, &.{robot_buf}, .{ .isEndFn = isEndMulti });
    return cost.cost;
}

fn createDistMap(allocator: Allocator, map: grid.Bytes, dest: u8) ![]u32 {
    const dist = try allocator.alloc(u32, map.bytes.len);
    errdefer allocator.free(dist);
    @memset(dist, std.math.maxInt(u32));
    const starts = try map.locationsOfScalar(allocator, dest);
    defer allocator.free(starts);
    var queue: std.ArrayList(grid.Vec2) = .empty;
    defer queue.deinit(allocator);
    for (starts) |s| {
        dist[map.byteIndexOfVec(s)] = 0;
        try queue.append(allocator, s);
    }
    var i: usize = 0;
    while (i < queue.items.len) : (i += 1) {
        const p = queue.items[i];
        for (grid.CardinalDirections) |d| {
            const q = p + d;
            const qi = map.byteIndexOfVec(q);
            if (map.get(q).? == '#' or dist[qi] != std.math.maxInt(u32)) continue;
            dist[qi] = dist[map.byteIndexOfVec(p)] + 1;
            try queue.append(allocator, q);
        }
    }
    return dist;
}

fn adjacentMulti(bc: Broadcast, buf: []struct { Robots, u64 }, r: Robots) []struct { Robots, u64 } {
    var n: usize = 0;
    for (grid.CardinalDirections) |d| {
        for (0..bc.len) |i| {
            buf[n].@"0"[i] = step(bc.map, r[i], d);
            buf[n].@"1" = 1;
        }
        if (std.mem.eql(grid.Vec2, r[0..bc.len], buf[n].@"0"[0..bc.len])) continue;
        n += 1;
    }
    return buf[0..n];
}

fn heuristicOverDst(bc: Broadcast, r: Robots) u64 {
    var d_max: u64 = 0;
    for (0..bc.len) |i| {
        d_max = @max(d_max, bc.dst[bc.map.byteIndexOfVec(r[i])]);
    }
    return d_max;
}

fn isEndMulti(bc: Broadcast, r: Robots) bool {
    for (0..bc.len) |i| if (!isEndScalar(bc.map, r[i])) return false;
    return true;
}

// shared

fn step(map: grid.Bytes, p: grid.Vec2, d: grid.Vec2) grid.Vec2 {
    if (map.get(p + d)) |qv| {
        if (qv != '#') {
            return p + d;
        }
    }
    return p;
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(48384, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(11424, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\###################
    \\#@#...#@....#@....#
    \\#.#.#.#.###.#.#####
    \\#...#.#.#.#.#.#...#
    \\#.#####.#.#.#.#.#.#
    \\#....S#...#S#...#S#
    \\###################
    \\
    \\#########################
    \\#@..#.#@....#@..#.#@....#
    \\#.###.#.#####.#.#.#####.#
    \\#.....#.#...#.#.#.#.#...#
    \\#####.#.#.###.###.#.#.###
    \\#....S#....S#....S#....S#
    \\#########################
    \\
    \\#########################
    \\#@..#...#@....#.#@......#
    \\#.#.#.#.#.#####.#.#.#####
    \\#.#...#.#.#.....#.#.....#
    \\#.#######.#.###.#.#####.#
    \\#...#...#.#...#.#.#...#.#
    \\#.#.#.###.###.#.#.###.#.#
    \\#.#....S#.....#S#...#..S#
    \\#########################
    \\
;
