// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    const limit = CubeSet{ .red = 12, .green = 13, .blue = 14 };
    var total_possible_game_ids: u32 = 0;
    var line_iterator = mem.splitScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        if (line.len == 0) continue;
        const colon_index = mem.indexOfScalar(u8, line, ':').?;
        var draw_iterator = mem.splitSequence(u8, line[colon_index + 2 ..], "; "); // 2: colon and whitespace
        var draw_contained = true;
        var minimumGameCubeSet = CubeSet{ .red = 0, .green = 0, .blue = 0 };
        while (draw_iterator.next()) |draw_str| {
            const draw = try CubeSet.fromDraw(draw_str);
            draw_contained = draw_contained and limit.contains(draw);
            minimumGameCubeSet = minimumGameCubeSet.maximum(draw);
        }
        if (draw_contained) {
            total_possible_game_ids += try std.fmt.parseInt(u8, line[5..colon_index], 10);
        }
    }
    return .number(total_possible_game_ids);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    const limit = CubeSet{ .red = 12, .green = 13, .blue = 14 };
    var total_minimum_power: u32 = 0;
    var line_iterator = mem.splitScalar(u8, input, '\n');
    while (line_iterator.next()) |line| {
        if (line.len == 0) continue;
        const colon_index = mem.indexOfScalar(u8, line, ':').?;
        var draw_iterator = mem.splitSequence(u8, line[colon_index + 2 ..], "; "); // 2: colon and whitespace
        var draw_contained = true;
        var minimumGameCubeSet = CubeSet{ .red = 0, .green = 0, .blue = 0 };
        while (draw_iterator.next()) |draw_str| {
            const draw = try CubeSet.fromDraw(draw_str);
            draw_contained = draw_contained and limit.contains(draw);
            minimumGameCubeSet = minimumGameCubeSet.maximum(draw);
        }
        total_minimum_power += minimumGameCubeSet.power();
    }
    return .number(total_minimum_power);
}

// shared

const CubeSet = struct {
    red: u32,
    green: u32,
    blue: u32,

    pub fn fromDraw(draw: []const u8) !CubeSet {
        var color_iterator = mem.splitSequence(u8, draw, ", ");
        var red: u32 = 0;
        var green: u32 = 0;
        var blue: u32 = 0;
        while (color_iterator.next()) |color| {
            if (mem.eql(u8, color[color.len - 3 ..], "red")) {
                red = try std.fmt.parseInt(u8, color[0 .. color.len - 4], 10);
            } else if (mem.eql(u8, color[color.len - 5 ..], "green")) {
                green = try std.fmt.parseInt(u8, color[0 .. color.len - 6], 10);
            } else if (mem.eql(u8, color[color.len - 4 ..], "blue")) {
                blue = try std.fmt.parseInt(u8, color[0 .. color.len - 5], 10);
            }
        }
        return CubeSet{
            .red = red,
            .green = green,
            .blue = blue,
        };
    }

    pub fn contains(self: CubeSet, other: CubeSet) bool {
        return other.red <= self.red and other.green <= self.green and other.blue <= self.blue;
    }

    pub fn maximum(self: CubeSet, other: CubeSet) CubeSet {
        return CubeSet{
            .red = @max(self.red, other.red),
            .green = @max(self.green, other.green),
            .blue = @max(self.blue, other.blue),
        };
    }

    pub fn power(self: CubeSet) u32 {
        return self.red * self.green * self.blue;
    }
};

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

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(2286, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\Game 1: 3 blue, 4 red; 1 red, 2 green, 6 blue; 2 green
    \\Game 2: 1 blue, 2 green; 3 green, 4 blue, 1 red; 1 green, 1 blue
    \\Game 3: 8 green, 6 blue, 20 red; 5 blue, 4 red, 13 green; 5 green, 1 red
    \\Game 4: 1 green, 3 red, 6 blue; 3 green, 6 red; 3 green, 15 blue, 14 red
    \\Game 5: 6 red, 1 blue, 3 green; 2 blue, 1 red, 2 green
    \\
;
