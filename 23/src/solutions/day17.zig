// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const grid = util.grid;
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var map = try grid.Bytes.parse(allocator, input);
    defer map.deinit();
    map.mutateBytes(digitToValue);

    const leastHeatLoss = try getLeastHeatLoss(allocator, map, 0, 3);

    return .number(leastHeatLoss);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var map = try grid.Bytes.parse(allocator, input);
    defer map.deinit();
    map.mutateBytes(digitToValue);

    const leastHeatLoss = try getLeastHeatLoss(allocator, map, 4, 10);

    return .number(leastHeatLoss);
}

// shared

pub fn digitToValue(c: u8) u8 {
    return c - '0';
}

pub fn getLeastHeatLoss(allocator: Allocator, map: grid.Bytes, comptime travel_min: u8, comptime travel_max: u8) !u64 {
    var weights: std.hash_map.AutoHashMapUnmanaged(u64, void) = .empty;
    try weights.ensureUnusedCapacity(allocator, 50000);
    defer weights.deinit(allocator);
    var queue: std.PriorityQueue(Node, void, orderNodes) = .empty;
    try queue.ensureUnusedCapacity(allocator, 10000);
    defer queue.deinit(allocator);

    const origin0 = Node{ .location = .{ 0, 0 }, .weight = 0, .direction = 1, .travelled = 0 };
    const origin1 = Node{ .location = .{ 0, 0 }, .weight = 0, .direction = 2, .travelled = 0 };

    try weights.put(allocator, hash(origin0), {});
    try weights.put(allocator, hash(origin1), {});

    try queue.push(allocator, origin0);
    try queue.push(allocator, origin1);

    while (queue.pop()) |node| {
        if (node.location[0] == map.width - 1 and node.location[1] == map.height - 1) {
            if (node.travelled < travel_min) continue;
            return node.weight;
        }

        const directions: [3]u2 = .{ node.direction, node.direction +% 3, node.direction +% 1 };
        for (directions) |d| {
            const next_location = node.location + grid.CardinalDirections[d];

            if (!map.isInBounds(next_location)) continue;
            if (d == node.direction and node.travelled == travel_max) continue;
            if (d != node.direction and node.travelled < travel_min) continue;

            const next = Node{
                .location = next_location,
                .weight = node.weight + map.get(next_location).?,
                .direction = d,
                .travelled = if (d == node.direction) node.travelled + 1 else 1,
            };
            if (!weights.contains(hash(next))) {
                try weights.put(allocator, hash(next), {});
                try queue.push(allocator, next);
            }
        }
    }
    return std.math.maxInt(u64);
}

const Node = struct {
    location: grid.Vec2,
    weight: u32,
    direction: u2,
    travelled: u8,
};

fn hash(node: Node) u64 {
    const x: u8 = @intCast(node.location[0]);
    const y: u8 = @intCast(node.location[1]);
    return (((((@as(u64, x) << 8) + y) << 2) + node.direction) << 8) + node.travelled;
}

fn orderNodes(context: void, a: Node, b: Node) std.math.Order {
    _ = context;
    return std.math.order(a.weight, b.weight);
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(102, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(94, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\2413432311323
    \\3215453535623
    \\3255245654254
    \\3446585845452
    \\4546657867536
    \\1438598798454
    \\4457876987766
    \\3637877979653
    \\4654967986887
    \\4564679986453
    \\1224686865563
    \\2546548887735
    \\4322674655533
    \\
;
