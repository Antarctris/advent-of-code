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

    var energized = std.AutoHashMap(grid.Vec2, [4]bool).init(allocator);
    defer energized.deinit();

    cast_ray(map, &energized, .{ 0, 0 }, 1);

    const default_energy = energized.count();
    return .number(default_energy);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var map = try grid.Bytes.parse(allocator, input);
    defer map.deinit();

    var energized = std.AutoHashMap(grid.Vec2, [4]bool).init(allocator);
    defer energized.deinit();

    cast_ray(map, &energized, .{ 0, 0 }, 1);

    const default_energy = energized.count();
    var max_energy = default_energy;

    for (0..map.height) |row| {
        energized.clearRetainingCapacity();
        cast_ray(map, &energized, .{ 0, @intCast(row) }, 1);
        max_energy = @max(max_energy, energized.count());

        energized.clearRetainingCapacity();
        cast_ray(map, &energized, .{ @intCast(map.width - 1), @intCast(row) }, 3);
        max_energy = @max(max_energy, energized.count());
    }

    for (0..map.width) |col| {
        energized.clearRetainingCapacity();
        cast_ray(map, &energized, .{ @intCast(col), 0 }, 2);
        max_energy = @max(max_energy, energized.count());

        energized.clearRetainingCapacity();
        cast_ray(map, &energized, .{ @intCast(col), @intCast(map.height - 1) }, 0);
        max_energy = @max(max_energy, energized.count());
    }

    return .number(max_energy);
}

// shared

fn cast_ray(map: grid.Bytes, energized: *std.AutoHashMap(grid.Vec2, [4]bool), start: grid.Vec2, initial_direction: u2) void {
    var position = start;
    var direction_index: u2 = initial_direction;
    while (map.isInBounds(position)) : (position += grid.CardinalDirections[direction_index]) {
        const directions = energized.get(position) orelse .{ false, false, false, false };
        if (directions[direction_index]) break;
        energized.put(position, .{
            direction_index == 0 or directions[0],
            direction_index == 1 or directions[1],
            direction_index == 2 or directions[2],
            direction_index == 3 or directions[3],
        }) catch unreachable;

        if (map.get(position).? == '.') continue;
        if (map.get(position).? == '/') direction_index +%= if (@mod(direction_index, 2) == 0) 1 else 3;
        if (map.get(position).? == '\\') direction_index +%= if (@mod(direction_index, 2) == 1) 1 else 3;

        if ((map.get(position).? == '-' and @mod(direction_index, 2) == 0) or
            (map.get(position).? == '|' and @mod(direction_index, 2) == 1))
        {
            cast_ray(map, energized, position, direction_index +% 1);
            cast_ray(map, energized, position, direction_index +% 3);
            break;
        }
    }
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(46, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(51, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\.|...\....
    \\|.-.\.....
    \\.....|-...
    \\........|.
    \\..........
    \\.........\
    \\..../.\\..
    \\.-.-/..|..
    \\.|....-|.\
    \\..//.|....
    \\
;
