// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const grid = util.grid;
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var platform = try grid.Bytes.parse(allocator, input);
    defer platform.deinit();
    tilt(platform, grid.N);
    const weigth = getNorthWeight(platform);

    return .number(weigth);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var platform = try grid.Bytes.parse(allocator, input);
    defer platform.deinit();
    var history: std.AutoHashMapUnmanaged(u64, u64) = .empty;
    defer history.deinit(allocator);
    var steps: u64 = 0;
    while (!history.contains(platform.hash())) : (steps += 1) {
        try history.put(allocator, platform.hash(), steps);
        tiltCircle(platform);
    }
    const cycle_start = history.get(platform.hash()).?;
    const cycle_len = steps - cycle_start;
    const end = @mod(1000000000 - cycle_start, cycle_len);
    for (0..end) |_| {
        tiltCircle(platform);
    }
    const weight = getNorthWeight(platform);

    return .number(weight);
}

fn tiltCircle(map: grid.Bytes) void {
    for (0..4) |i| {
        tilt(map, grid.CardinalDirections[@mod(4 - i, 4)]);
    }
}

// shared

fn tilt(map: grid.Bytes, direction: grid.Vec2) void {
    // Calculate major direction and start position from tilt
    const vec2 = grid.vec2;
    const major = vec2.abs(vec2.perpendicular(direction));
    const extent = vec2.dot(vec2.abs(direction), vec2.from(.{ map.width, map.height }));
    var current_major: grid.Vec2 = @max(vec2.scale(direction, extent - 1), vec2.zero);

    while (map.isInBounds(current_major)) : (current_major += major) {
        var last_swap = current_major;
        var current_tilt = current_major;
        while (map.isInBounds(current_tilt)) : (current_tilt -= direction) {
            if (map.get(current_tilt) == 'O') {
                map.swapValues(current_tilt, last_swap);
                last_swap -= direction;
            }
            if (map.get(current_tilt) == '#') {
                last_swap = current_tilt - direction;
            }
        }
    }
}

fn getNorthWeight(map: grid.Bytes) u64 {
    var count: u64 = 0;
    for (0..map.height) |ri| {
        count += mem.count(u8, map.row(ri), "O") * (map.height - ri);
    }
    return count;
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(136, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(64, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\O....#....
    \\O.OO#....#
    \\.....##...
    \\OO.#O....O
    \\.O.....O#.
    \\O.#..O.#.#
    \\..O..#O..O
    \\.......O..
    \\#....###..
    \\#OO..#....
    \\
;
