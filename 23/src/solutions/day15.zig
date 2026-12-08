// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    _ = allocator;
    var sum: u64 = 0;
    var step_iterator = mem.tokenizeAny(u8, input, ",\n");
    while (step_iterator.next()) |step| {
        sum += hash256(step);
    }
    return .number(sum);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var sum: u64 = 0;

    var boxes: [256]std.array_hash_map.Auto(u64, u4) = undefined;
    for (0..boxes.len) |i| {
        boxes[i] = .empty;
    }
    defer for (0..boxes.len) |i| {
        boxes[i].deinit(allocator);
    };

    var step_iterator = mem.tokenizeAny(u8, input, ",\n");
    while (step_iterator.next()) |step| {
        if (util.parse.digit(step[step.len - 1])) |d| {
            const key0 = hash256(step[0 .. step.len - 2]);
            const key1 = hashBig(step[0 .. step.len - 2]);
            try boxes[key0].put(allocator, key1, d);
        } else {
            const key0 = hash256(step[0 .. step.len - 1]);
            const key1 = hashBig(step[0 .. step.len - 1]);
            _ = boxes[key0].orderedRemove(key1);
        }
    }
    for (boxes, 1..) |box, box_number| {
        for (box.keys(), 1..) |lens_key, lens_number| {
            sum += box_number * lens_number * box.get(lens_key).?;
        }
    }

    return .number(sum);
}

fn hashBig(string: []const u8) u64 {
    return std.hash.Wyhash.hash(0, string);
}

// shared

fn hash256(string: []const u8) u8 {
    var accumulator: u64 = 0;
    for (string) |c| {
        accumulator = @mod((accumulator + c) * 17, 256);
    }
    return @intCast(accumulator);
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(1320, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(145, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\rn=1,cm-,qp=3,cm=2,qp-,pc=4,ot=9,ab=5,pc-,pc=6,ot=7
    \\
;
