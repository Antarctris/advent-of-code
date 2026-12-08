const std = @import("std");
const builtin = @import("builtin");

/// std.debug.print that only prints in test builds.
pub fn print(comptime fmt: []const u8, args: anytype) void {
    if (!builtin.is_test) return;
    std.debug.print(fmt, args);
}
