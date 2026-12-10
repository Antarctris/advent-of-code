const std = @import("std");

/// Calculates the amount of digits needed to render this number in base 'base'
/// Don't use for very big numbers (15 digits or more), as rounding breaks this from then on.
pub fn numeralLength(comptime T: type, n: T, base: T) T {
    if (n == 0) return 1;
    const log_n: T = @intFromFloat(std.math.log(f64, @floatFromInt(base), @floatFromInt(n)));
    return log_n + 1;
}

/// Calculates the amount of digits needed to render this number in base 10
pub fn numeralLength10(comptime T: type, n: T) T {
    if (n == 0) return 1;
    return std.math.log10_int(n) + 1;
}

pub fn sumTo(comptime T: type, n: T) T {
    return sumRange(T, 0, n);
}

/// Calculates the sum of consecutive numbers from i (inclusive) to n (exclusive).
pub fn sumRange(comptime T: type, i: T, n: T) T {
    return (i + n - 1) * (n - i) / 2;
}

test "numerals and sums" {
    try std.testing.expectEqual(3, numeralLength(u64, 255, 10));
    try std.testing.expectEqual(8, numeralLength(u64, 255, 2));
    try std.testing.expectEqual(4, numeralLength10(u64, 1000));
    try std.testing.expectEqual(10, sumTo(u64, 5));
    try std.testing.expectEqual(9, sumRange(u64, 2, 5));
}
