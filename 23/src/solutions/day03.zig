// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var engine_schematic = try EngineSchematic.init(allocator, input);
    defer engine_schematic.deinit();
    return .number(engine_schematic.partSum());
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var engine_schematic = try EngineSchematic.init(allocator, input);
    defer engine_schematic.deinit();
    return .number(try engine_schematic.gearSum());
}

// shared

const EngineSchematic = struct {
    allocator: Allocator,
    schematic: []const u8,
    width: usize,
    height: usize,
    parts: []Part,

    const Number = struct { i: usize, len: usize };
    const Part = struct { value: u32, symbol: usize };

    pub fn init(allocator: Allocator, input: []const u8) !EngineSchematic {
        var es = EngineSchematic{
            .allocator = allocator,
            .schematic = input,
            .width = mem.indexOfScalar(u8, input, '\n') orelse unreachable,
            .height = mem.count(u8, input, "\n"),
            .parts = &.{},
        };
        try es.initParts();
        return es;
    }

    pub fn deinit(self: *EngineSchematic) void {
        self.allocator.free(self.parts);
    }

    pub fn partSum(self: EngineSchematic) u32 {
        var sum: u32 = 0;
        for (self.parts) |part| {
            sum += part.value;
        }
        return sum;
    }

    pub fn gearSum(self: EngineSchematic) !u32 {
        var sum: u32 = 0;
        const GearEntry = struct { count: u8, ratio: u32 };
        var gearMap: std.array_hash_map.Auto(usize, GearEntry) = .empty;
        defer gearMap.deinit(self.allocator);

        for (self.parts) |part| {
            if (self.schematic[part.symbol] == '*') {
                if (gearMap.get(part.symbol)) |entry| {
                    try gearMap.put(self.allocator, part.symbol, GearEntry{ .count = entry.count + 1, .ratio = entry.ratio * part.value });
                } else {
                    try gearMap.put(self.allocator, part.symbol, GearEntry{ .count = 1, .ratio = part.value });
                }
            }
        }
        for (gearMap.values()) |gear| {
            if (gear.count == 2) {
                sum += gear.ratio;
            }
        }
        return sum;
    }

    fn initParts(self: *EngineSchematic) !void {
        var partList: std.ArrayList(Part) = .empty;
        var current: ?usize = null;
        for (self.schematic, 0..) |char, index| {
            if (std.ascii.isDigit(char) and current == null) {
                current = index;
            }
            if (!std.ascii.isDigit(char) and current != null) {
                const number = Number{ .i = current.?, .len = index - current.? };
                if (self.isPart(number)) |symbol| {
                    const value = try std.fmt.parseInt(u32, self.schematic[number.i .. number.i + number.len], 10);
                    try partList.append(self.allocator, Part{ .value = value, .symbol = symbol });
                }
                current = null;
            }
        }
        self.parts = try partList.toOwnedSlice(self.allocator);
    }

    fn isPart(self: EngineSchematic, number: Number) ?usize {
        const offset: usize = self.width + 1;
        // Left/right
        const left = if (number.i > 0) number.i - 1 else 0;
        if (isSymbol(self.schematic[left])) return left;
        const right = if (number.i + number.len < self.schematic.len) number.i + number.len else self.schematic.len - 1;
        if (isSymbol(self.schematic[right])) return right;
        // Top row
        if (left >= offset) {
            const topleft: usize = left - offset;
            const topright: usize = right - offset;
            for (topleft..topright + 1) |i| {
                if (isSymbol(self.schematic[i])) return i;
            }
        }
        // Bottom row
        if (right + offset < self.schematic.len) {
            const botleft: usize = left + offset;
            const botright: usize = right + offset;
            for (botleft..botright + 1) |i| {
                if (isSymbol(self.schematic[i])) return i;
            }
        }

        return null;
    }

    fn isSymbol(char: u8) bool {
        return (!std.ascii.isDigit(char) and char != '.' and char != '\n');
    }
};

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(4361, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(467835, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\467..114..
    \\...*......
    \\..35..633.
    \\......#...
    \\617*......
    \\.....+.58.
    \\..592.....
    \\......755.
    \\...$.*....
    \\.664.598..
    \\
;
