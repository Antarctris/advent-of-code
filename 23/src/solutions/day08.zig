// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var line_iterator = mem.splitScalar(u8, input, '\n');
    const instructions = line_iterator.next().?;

    var map: std.StringHashMapUnmanaged(Node) = .empty;
    defer map.deinit(allocator);

    while (line_iterator.next()) |line| {
        if (line.len == 0) continue;
        try map.put(allocator, line[0..3], Node{ .left = line[7..10], .right = line[12..15] });
    }

    var current_one: *const [3]u8 = "AAA";
    var total_steps: u64 = 0;
    while (!mem.eql(u8, current_one, "ZZZ")) : (total_steps += 1) {
        current_one = map.get(current_one).?.n(instructions[@mod(total_steps, instructions.len)]);
    }

    return .number(total_steps);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var line_iterator = mem.splitScalar(u8, input, '\n');
    const instructions = line_iterator.next().?;

    var map: std.StringHashMapUnmanaged(Node) = .empty;
    defer map.deinit(allocator);
    var nodes: std.ArrayListUnmanaged(*const [3]u8) = .empty;
    defer nodes.deinit(allocator);

    while (line_iterator.next()) |line| {
        if (line.len == 0) continue;
        try map.put(allocator, line[0..3], Node{ .left = line[7..10], .right = line[12..15] });
        if (line[2] == 'A') {
            try nodes.append(allocator, line[0..3]);
        }
    }

    var total_steps: u64 = 1;
    for (0..nodes.items.len) |node| {
        var z: ?*const [3]u8 = null;
        var zs: u64 = 0;
        var zi: u64 = std.math.maxInt(u64);
        var current: *const [3]u8 = nodes.items[node];
        var i: u64 = 0;
        var s: u64 = 0;
        while (z == null or !(std.mem.eql(u8, current, z.?) and zi == @mod(s, instructions.len))) : ({
            current = map.get(current).?.n(instructions[i]);
            s += 1;
        }) {
            i = @mod(s, instructions.len);
            if (current[2] == 'Z' and zs == 0) {
                z = current;
                zs = s;
                zi = i;
            }
        }
        total_steps = lcm(total_steps, zs);
    }

    return .number(total_steps);
}

fn wholeListEndingScalar(list: []*const [3]u8, scalar: u8) bool {
    for (list) |entry| {
        if (entry[2] != scalar) return false;
    }
    return true;
}

fn lcm(a: u64, b: u64) u64 {
    return @abs(a) * (@abs(b) / std.math.gcd(a, b));
}

// shared

const Node = struct {
    left: *const [3]u8,
    right: *const [3]u8,

    fn n(self: Node, instruction: u8) *const [3]u8 {
        return switch (instruction) {
            'L' => self.left,
            'R' => self.right,
            else => unreachable,
        };
    }
};

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(2, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_1.sample_2" {
    var result = try part_one(std.testing.allocator, sample_2);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(6, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_3" {
    var result = try part_two(std.testing.allocator, sample_3);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(6, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\RL
    \\
    \\AAA = (BBB, CCC)
    \\BBB = (DDD, EEE)
    \\CCC = (ZZZ, GGG)
    \\DDD = (DDD, DDD)
    \\EEE = (EEE, EEE)
    \\GGG = (GGG, GGG)
    \\ZZZ = (ZZZ, ZZZ)
    \\
;

const sample_2: []const u8 =
    \\LLR
    \\
    \\AAA = (BBB, BBB)
    \\BBB = (AAA, ZZZ)
    \\ZZZ = (ZZZ, ZZZ)
    \\
;

const sample_3: []const u8 =
    \\LR
    \\
    \\AAA = (11B, XXX)
    \\11B = (XXX, ZZZ)
    \\ZZZ = (11B, XXX)
    \\22A = (22B, XXX)
    \\22B = (22C, 22C)
    \\22C = (22Z, 22Z)
    \\22Z = (22B, 22B)
    \\XXX = (XXX, XXX)
    \\
;
