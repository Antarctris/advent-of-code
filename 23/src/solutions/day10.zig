// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const grid = util.grid;
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    // Init map
    var map = try grid.Bytes.parse(allocator, input);
    defer map.deinit();

    // Find start, assuming start is always a corner (meaning there is at least south or north)
    var corner = map.locationOfScalar('S').?;
    var direction: grid.Vec2 = switch (map.get(corner + grid.N) orelse 0) {
        '|', 'F', '7' => grid.N,
        else => grid.S,
    };
    var current = corner + direction;
    var steps: u64 = 1;
    loop: while (true) {
        while (mem.indexOfScalar(u8, "-|", map.get(current).?)) |_| {
            current += direction;
            steps += 1;
            continue;
        }

        direction = switch (map.get(current).?) {
            '7' => if (grid.vec2.eql(direction, grid.N)) grid.W else grid.S,
            'J' => if (grid.vec2.eql(direction, grid.S)) grid.W else grid.N,
            'L' => if (grid.vec2.eql(direction, grid.S)) grid.E else grid.N,
            'F' => if (grid.vec2.eql(direction, grid.N)) grid.E else grid.S,
            else => {
                break :loop;
            },
        };

        corner = current;
        current += direction;
        steps += 1;
    }
    return .number(steps / 2);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var map = try grid.Bytes.parse(allocator, input);
    defer map.deinit();
    var corner = map.locationOfScalar('S').?;
    var direction: grid.Vec2 = switch (map.get(corner + grid.N) orelse 0) {
        '|', 'F', '7' => grid.N,
        else => grid.S,
    };
    var current = corner + direction;
    var steps: u64 = 1;
    var area: i64 = 0;
    loop: while (true) {
        while (mem.indexOfScalar(u8, "-|", map.get(current).?)) |_| {
            current += direction;
            steps += 1;
            continue;
        }

        direction = switch (map.get(current).?) {
            '7' => if (grid.vec2.eql(direction, grid.N)) grid.W else grid.S,
            'J' => if (grid.vec2.eql(direction, grid.S)) grid.W else grid.N,
            'L' => if (grid.vec2.eql(direction, grid.S)) grid.E else grid.N,
            'F' => if (grid.vec2.eql(direction, grid.N)) grid.E else grid.S,
            else => {
                area += grid.vec2.determinant(corner, current);
                break :loop;
            },
        };

        area += grid.vec2.determinant(corner, current);
        corner = current;
        current += direction;
        steps += 1;
    }
    area = @divFloor(area, 2); // https://en.wikipedia.org/wiki/Shoelace_formula#Other_formulas_2
    const enclosed = @abs(area) - steps / 2 + 1; // https://en.wikipedia.org/wiki/Pick%27s_theorem
    return .number(enclosed);
}

// shared

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(8, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_2" {
    var result = try part_two(std.testing.allocator, sample_2);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(10, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}
const sample_1: []const u8 =
    \\..F7.
    \\.FJ|.
    \\SJ.L7
    \\|F--J
    \\LJ...
    \\
;

const sample_2: []const u8 =
    \\FF7FSF7F7F7F7F7F---7
    \\L|LJ||||||||||||F--J
    \\FL-7LJLJ||||||LJL-77
    \\F--JF--7||LJLJ7F7FJ-
    \\L---JF-JLJ.||-FJLJJ7
    \\|F|F-JF---7F7-L7L|7|
    \\|FFJF7L7F-JF7|JL---7
    \\7-L-JL7||F7|L7F-7F7|
    \\L.L7LFJ|||||FJL7||LJ
    \\L7JLJL-JLJLJL--JLJ.L
    \\
;
