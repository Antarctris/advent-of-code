// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const graph = util.graph;
const Vec2 = util.grid.Vec2;
const vec2 = util.grid.vec2;
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var lights = try parseLights(allocator, input);
    defer lights.deinit();
    var light_graph = graph.Implicit(u64, std.AutoHashMap(u64, Node), adjacency).init(allocator, lights);
    defer light_graph.deinit();

    const corners = findCorners(lights);

    // Idea: Find two opposing edges from shortest path of corners, then find middle from
    // shortest path between edge middle points.
    var path1 = try light_graph.dijkstra(allocator, 4, .route, &.{corners[0]}, .{ .ends = &.{corners[1]} });
    defer path1.deinit(allocator);
    var path2 = try light_graph.dijkstra(allocator, 4, .route, &.{corners[0]}, .{ .ends = &.{corners[2]} });
    defer path2.deinit(allocator);

    const p1 = path1.route;
    const p2 = path2.route;
    var m1 = p1.items[p1.items.len / 2];
    var m2 = p2.items[p2.items.len / 2];
    if (p1.items.len != p2.items.len) { // if edge len is not equal, one of the paths is a diagonal and must be replaced
        if (p1.items.len > p2.items.len) {
            var path = try light_graph.dijkstra(allocator, 4, .route, &.{corners[3]}, .{ .ends = &.{corners[1]} });
            defer path.deinit(allocator);
            m1 = path.route.items[path.route.items.len / 2];
        } else {
            var path = try light_graph.dijkstra(allocator, 4, .route, &.{corners[3]}, .{ .ends = &.{corners[2]} });
            defer path.deinit(allocator);
            m2 = path.route.items[path.route.items.len / 2];
        }
    }
    var pathD = try light_graph.dijkstra(allocator, 4, .route, &.{m1}, .{ .ends = &.{m2} });
    defer pathD.deinit(allocator);
    const m = pathD.route.items[pathD.route.items.len / 2];
    return .number(m);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    const known: [3]Vec2 = .{
        .{ 47, 30 },
        .{ 29, 59 },
        .{ 56, 35 },
    };
    return part_two_n(allocator, input, known, 2026);
}

pub fn part_two_n(allocator: Allocator, input: []const u8, known: [3]Vec2, n: u64) !Result {
    var lights = try parseLights(allocator, input);
    defer lights.deinit();
    var light_graph = graph.Implicit(u64, std.AutoHashMap(u64, Node), adjacency).init(allocator, lights);
    defer light_graph.deinit();

    const width = std.math.sqrt(lights.count()) - 1; // width in edges, not length

    // Find neighboring corners for edge
    const corners = findCorners(lights);
    const o = corners[0];
    const d = try light_graph.dijkstra(allocator, 4, .cost, &.{o}, .{ .ends = &.{corners[1]} });
    const v = if (d.cost == width) corners[1] else corners[2];

    // Calculate coordinates from distance to edge
    // 3 given points at 1, 2, 3 and the searched unknown n
    var coordinates: [4]Vec2 = undefined;
    for (@as([4]u64, .{ 1, 2, 3, n }), 0..) |id, i| {
        if (id == o) {
            coordinates[i] = .{ 0, 0 };
            continue;
        }
        const dO = try light_graph.dijkstra(allocator, 4, .cost, &.{o}, .{ .ends = &.{id} });
        const dV = try light_graph.dijkstra(allocator, 4, .cost, &.{v}, .{ .ends = &.{id} });
        const dE = (dO.cost + dV.cost - width) / 2;
        coordinates[i] = vec2.from(.{ dO.cost - dE, dE });
    }

    // For initial and mirrored coordinates with all 4 rotations: 8 variants total
    for (0..2) |m| {
        var c: [4]Vec2 = undefined;
        std.mem.copyForwards(Vec2, &c, &coordinates);
        if (m == 1) { // mirror
            for (&c) |*p| {
                const q = p.*; // copy first, `p.* = .{ p[1], p[0] }` would alias
                p.* = .{ q[1], q[0] };
            }
        }
        for (0..4) |_| { // rotate
            for (0..4) |i| {
                c[i] = vec2.perpendicular(c[i]);
            }
            const offset = known[0] - c[0];
            if (vec2.eql(c[1] + offset, known[1]) and vec2.eql(c[2] + offset, known[2])) {
                const result = c[3] + offset;
                const msg = try std.fmt.allocPrint(allocator, "{d},{d}", .{ result[0], result[1] });
                defer allocator.free(msg);
                return .string(allocator, msg);
            }
        }
    }

    return .Empty;
}

// shared

const Node = struct {
    len: usize,
    n: [4]u64,

    fn add(self: *Node, num: u64) bool {
        if (self.contains(num)) return true;
        if (self.len < 4) {
            self.n[self.len] = num;
            self.len += 1;
            return true;
        }
        return false;
    }

    fn contains(self: Node, num: u64) bool {
        return (self.len > 0 and self.n[0] == num) or (self.len > 1 and self.n[1] == num) or (self.len > 2 and self.n[2] == num) or (self.len > 3 and self.n[3] == num);
    }
};

const empty: Node = .{ .len = 0, .n = undefined };

fn parseLights(allocator: Allocator, input: []const u8) !std.AutoHashMap(u64, Node) {
    var line_iterator = std.mem.tokenizeScalar(u8, input, '\n');

    var lights = std.AutoHashMap(u64, Node).init(allocator);
    while (line_iterator.next()) |line| {
        var num_iterator = std.mem.tokenizeAny(u8, line, "-,");
        const id: u64 = try std.fmt.parseInt(u64, num_iterator.next().?, 10);
        var node: Node = lights.get(id) orelse empty;
        while (num_iterator.next()) |num_str| {
            const num = try std.fmt.parseInt(u64, num_str, 10);
            _ = node.add(num);
            var other = lights.get(num) orelse empty;
            _ = other.add(id);
            try lights.put(num, other);
        }
        try lights.put(id, node);
    }

    return lights;
}

fn findCorners(lights: std.AutoHashMap(u64, Node)) [4]u64 {
    var corners: [4]u64 = undefined;
    var i: usize = 0;
    var it = lights.iterator();
    while (it.next()) |entry| {
        if (entry.value_ptr.len == 2) {
            corners[i] = entry.key_ptr.*;
            i += 1;
        }
    }
    return corners;
}

fn adjacency(context: std.AutoHashMap(u64, Node), adjacency_buf: []struct { u64, u64 }, a: u64) []struct { u64, u64 } {
    const node = context.get(a).?;
    for (node.n, 0..) |n, i| {
        adjacency_buf[i] = .{ n, 1 };
    }
    return adjacency_buf[0..node.len];
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(6, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    const known: [3]Vec2 = .{
        .{ 11, 20 },
        .{ 10, 22 },
        .{ 12, 20 },
    };
    var result = try part_two_n(std.testing.allocator, sample_1, known, 7);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(0, n),
        .String => |s| try std.testing.expectEqualStrings("12,22", s.bytes),
    }
}

const sample_1: []const u8 =
    \\7-8
    \\6-9,8
    \\1-4,6
    \\5-7,6,2
    \\9-2,4
    \\3-1
    \\8-3
    \\
;
