// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var buttons = try parseButtons(allocator, input);
    defer buttons.deinit(allocator);

    var times: std.array_hash_map.Auto(u64, void) = .empty;
    defer times.deinit(allocator);

    for (buttons.items) |b1| {
        for (buttons.items) |b2| {
            for (buttons.items) |b3| {
                try times.put(allocator, b3.press(b2.press(b1.press(0))), {});
            }
        }
    }

    var total_times: u64 = 0;
    for (times.keys()) |time| {
        total_times += time;
    }

    return .number(total_times);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var buttons = try parseButtons(allocator, input);
    defer buttons.deinit(allocator);

    var times: std.array_hash_map.Auto(u64, void) = .empty;
    defer times.deinit(allocator);
    try times.put(allocator, 0, {});

    var todo: usize = 0;
    while (todo < times.count()) : (todo += 1) {
        const current = times.keys()[todo];
        for (buttons.items) |b| {
            const n = b.press(current);
            if (util.math.numeralLength10(u64, n) <= 4) {
                try times.put(allocator, n, {});
            }
        }
    }

    var total_times: u64 = 0;
    for (times.keys()) |time| {
        total_times += time;
    }

    return .number(total_times);
}

// shared

fn parseButtons(allocator: Allocator, input: []const u8) !std.ArrayList(Button) {
    var button_iterator = std.mem.tokenizeAny(u8, input, " \n");
    var buttons: std.ArrayList(Button) = .empty;

    while (button_iterator.next()) |button_str| {
        if (std.mem.eql(u8, button_str, "[oct]")) {
            try buttons.append(allocator, .{ .unary = oct });
        } else if (std.mem.eql(u8, button_str, "[bksp]")) {
            try buttons.append(allocator, .{ .unary = bksp });
        } else if (button_str.len == 3) {
            if (util.parse.digit(button_str[1])) |value| {
                try buttons.append(allocator, .{ .binary = .{
                    .op = append,
                    .value = value,
                } });
            }
        } else if (button_str.len == 4 and button_str[1] == '*') {
            if (util.parse.digit(button_str[2])) |value| {
                try buttons.append(allocator, .{ .binary = .{
                    .op = mult,
                    .value = value,
                } });
            }
        } else if (button_str.len == 4 and button_str[1] == '/') {
            if (util.parse.digit(button_str[2])) |value| {
                try buttons.append(allocator, .{ .binary = .{
                    .op = div,
                    .value = value,
                } });
            }
        } else if (button_str.len == 6) {
            try buttons.append(allocator, .{ .ternary = .{
                .op = replace,
                .a = util.parse.digit(button_str[1]).?,
                .b = util.parse.digit(button_str[4]).?,
            } });
        }
    }

    return buttons;
}

const Button = union(enum) {
    unary: *const fn (u64) u64,
    binary: struct { op: *const fn (u64, u64) u64, value: u64 },
    ternary: struct { op: *const fn (u64, u64, u64) u64, a: u64, b: u64 },

    fn press(self: Button, num: u64) u64 {
        return switch (self) {
            .unary => |op| op(num),
            .binary => |b| b.op(num, b.value),
            .ternary => |t| t.op(num, t.a, t.b),
        };
    }
};

fn append(num: u64, value: u64) u64 {
    return num * 10 + value;
}

fn mult(num: u64, value: u64) u64 {
    return num * value;
}

fn div(num: u64, value: u64) u64 {
    return num / value;
}

fn replace(num: u64, a: u64, b: u64) u64 {
    if (num == 0) return if (a == 0) b else 0;
    var current: u64 = num;
    var result: u64 = 0;
    var pos: u64 = 1;
    while (current > 0) {
        var digit: u64 = current % 10;
        if (digit == a) digit = b;
        result = result + digit * pos;
        current /= 10;
        if (current > 0) pos *= 10;
    }
    return result;
}

fn oct(num: u64) u64 {
    var current: u64 = num;
    var result: u64 = 0;
    var pos: u64 = 1;
    while (current > 0) {
        const digit: u64 = current % 8;
        result = result + digit * pos;
        pos *= 10;
        current /= 8;
    }
    return result;
}

fn bksp(num: u64) u64 {
    return div(num, 10);
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(4268, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(35332647, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\[9] [*9] [/2] [1->9] [oct] [bksp]
;
