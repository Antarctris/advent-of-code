const std = @import("std");

pub const graph = @import("graph.zig");
pub const grid = @import("grid.zig");
pub const math = @import("math.zig");
pub const mem = @import("mem.zig");
pub const parse = @import("parse.zig");
pub const sort = @import("sort.zig");
pub const testing = @import("testing.zig");
pub const vec = @import("vec.zig");

pub const Result = @import("result.zig").Result;

// Common method to test the other files as well
test {
    std.testing.refAllDecls(@This());
    inline for (.{ graph, grid, math, mem, parse, sort, testing, vec, @import("result.zig") }) |file| std.testing.refAllDecls(file);
}
