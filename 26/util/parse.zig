//! Parsing numbers out of puzzle input.

const std = @import("std");
const mem = std.mem;
const fmt = std.fmt;

/// Value of an ASCII decimal digit, null for any other char.
pub fn digit(char: u8) ?u4 {
    return switch (char) {
        '0'...'9' => @intCast(char - '0'),
        else => null,
    };
}

/// Parses `delimiter`-separated numbers. Caller owns the returned slice.
pub fn numbersScalar(allocator: mem.Allocator, comptime T: type, base: u8, string: []const u8, delimiter: u8) ![]T {
    var result: std.ArrayList(T) = .empty;
    errdefer result.deinit(allocator);
    var iterator = mem.tokenizeScalar(u8, string, delimiter);
    while (iterator.next()) |num_str| {
        try result.append(allocator, try fmt.parseInt(T, num_str, base));
    }
    return result.toOwnedSlice(allocator);
}

/// Parses space-separated numbers. Caller owns the returned slice.
pub fn numbers(allocator: mem.Allocator, comptime T: type, string: []const u8, base: u8) ![]T {
    return numbersScalar(allocator, T, base, string, ' ');
}

/// Iterates over all unsigned decimal numbers in `buffer`, skipping anything in between.
pub fn tokenizeNumbers(comptime T: type, buffer: []const u8) NumberIterator(T) {
    std.debug.assert(buffer.len > 0);
    return .{
        .index = 0,
        .buffer = buffer,
    };
}

pub fn NumberIterator(comptime T: type) type {
    return struct {
        index: usize,
        buffer: []const u8,

        const Self = @This();

        pub fn next(self: *Self) ?T {
            // Move to start of number or end of buffer
            while (self.index < self.buffer.len and digit(self.buffer[self.index]) == null) {
                self.index += 1;
            }
            if (self.index == self.buffer.len) return null;

            var acc: T = 0;
            while (self.index < self.buffer.len) : (self.index += 1) {
                const d = digit(self.buffer[self.index]) orelse break;
                acc = acc * 10 + @as(T, d);
            }
            return acc;
        }
    };
}

test digit {
    try std.testing.expectEqual(7, digit('7'));
    try std.testing.expectEqual(null, digit('A'));
}

test numbers {
    const result = try numbers(std.testing.allocator, u32, "1 20  300", 10);
    defer std.testing.allocator.free(result);
    try std.testing.expectEqualSlices(u32, &.{ 1, 20, 300 }, result);
}

test tokenizeNumbers {
    var it = tokenizeNumbers(u32, "x=12, y=345;");
    try std.testing.expectEqual(12, it.next());
    try std.testing.expectEqual(345, it.next());
    try std.testing.expectEqual(null, it.next());
}
