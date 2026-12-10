//! Result type returned by the partOne/partTwo functions of every day. Import via @import("util").Result.
//! Unmanaged: a `.string` owns its bytes, free them with `deinit` using the allocator passed to `str`.

const std = @import("std");
const mem = std.mem;
const Allocator = mem.Allocator;

pub const Result = union(enum) {
    empty,
    number: u64,
    string: []u8,

    pub fn num(n: u64) Result {
        return .{ .number = n };
    }

    /// Copies `msg`, so the caller may free its own buffer afterwards.
    pub fn str(allocator: Allocator, msg: []const u8) !Result {
        return .{ .string = try allocator.dupe(u8, msg) };
    }

    pub fn deinit(self: *Result, allocator: Allocator) void {
        switch (self.*) {
            .string => |s| allocator.free(s),
            else => {},
        }
        self.* = .empty;
    }
};
