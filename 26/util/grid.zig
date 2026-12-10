const std = @import("std");
const mem = std.mem;
const vec = @import("vec.zig");

const Allocator = mem.Allocator;

/// Position or direction on a grid, x grows east, y grows south.
/// Use builtin arithmetic (+, -, @min, @max, ...) and `vec2` for the rest.
pub const Vec2 = @Vector(2, i64);
pub const vec2 = vec.Extensions(Vec2);

pub const n: Vec2 = .{ 0, -1 };
pub const e: Vec2 = .{ 1, 0 };
pub const s: Vec2 = .{ 0, 1 };
pub const w: Vec2 = .{ -1, 0 };
pub const cardinal_directions: [4]Vec2 = .{ n, e, s, w };
pub const ne = n + e;
pub const se = s + e;
pub const sw = s + w;
pub const nw = n + w;
pub const ordinal_directions: [4]Vec2 = .{ ne, se, sw, nw };
pub const octagonal_directions: [8]Vec2 = .{ n, ne, e, se, s, sw, w, nw };

/// Rectangular grid of bytes, typically parsed from puzzle input.
pub const Bytes = struct {
    width: u64,
    height: u64,
    bytes: []u8,

    pub fn init(allocator: Allocator, width: u64, height: u64, initial: ?u8) !Bytes {
        const bytes = try allocator.alloc(u8, width * height);
        if (initial) |value| @memset(bytes, value);
        return .{
            .width = width,
            .height = height,
            .bytes = bytes,
        };
    }

    pub fn parse(allocator: Allocator, input: []const u8) !Bytes {
        // Files usually end with a final \n and therefore an additional empty line, meaning every
        // meaningful line is terminated with \n and this can be used to count meaningful lines.
        const height = mem.count(u8, input, "\n") + @intFromBool(input[input.len - 1] != '\n');
        const width = mem.indexOf(u8, input, "\n").?;
        var bytes = try allocator.alloc(u8, height * width);

        var line_iterator = mem.splitScalar(u8, input, '\n');
        var index: usize = 0;
        while (line_iterator.next()) |line| : (index += width) {
            if (line.len == 0) continue;
            mem.copyForwards(u8, bytes[index .. index + width], line);
        }

        return .{
            .height = @intCast(height),
            .width = @intCast(width),
            .bytes = bytes,
        };
    }

    pub fn dupe(self: Bytes, allocator: Allocator) !Bytes {
        return .{
            .height = self.height,
            .width = self.width,
            .bytes = try allocator.dupe(u8, self.bytes),
        };
    }

    /// Swaps rows and columns of the grid
    pub fn transpose(self: Bytes, allocator: Allocator) !Bytes {
        var bytes = try allocator.alloc(u8, self.height * self.width);
        for (0..self.height) |y| {
            for (0..self.width) |x| {
                bytes[x * self.height + y] = self.bytes[self.byteIndexOf(x, y)];
            }
        }
        return .{
            .height = self.width,
            .width = self.height,
            .bytes = bytes,
        };
    }

    pub fn deinit(self: Bytes, allocator: Allocator) void {
        allocator.free(self.bytes);
    }

    pub fn hash(self: Bytes) u64 {
        return std.hash.Wyhash.hash(0, self.bytes);
    }

    pub fn mutateBytes(self: Bytes, comptime transform: fn (u8) u8) void {
        for (0..self.bytes.len) |i| {
            self.bytes[i] = transform(self.bytes[i]);
        }
    }

    pub fn mutateBytesContext(self: Bytes, comptime Ctx: type, comptime transform: fn (Ctx, u8) u8, context: Ctx) void {
        for (0..self.bytes.len) |i| {
            self.bytes[i] = transform(context, self.bytes[i]);
        }
    }

    pub fn byteIndexOf(self: Bytes, x: u64, y: u64) u64 {
        return y * self.width + x;
    }

    pub fn byteIndexOfVec(self: Bytes, p: Vec2) u64 {
        return self.byteIndexOf(@intCast(p[0]), @intCast(p[1]));
    }

    pub fn locationFromByteIndex(self: Bytes, i: usize) Vec2 {
        return .{ @intCast(i % self.width), @intCast(i / self.width) };
    }

    pub fn isInBounds(self: Bytes, p: Vec2) bool {
        return p[0] >= 0 and p[1] >= 0 and p[0] < self.width and p[1] < self.height;
    }

    /// Corner of the grid in direction d, e.g. `corner(SE)` is (width, height).
    pub fn corner(self: Bytes, d: Vec2) Vec2 {
        return @max(d, vec2.zero) * vec2.from(.{ self.width, self.height });
    }

    pub fn scalars(self: Bytes, allocator: Allocator) ![]u8 {
        var elements: std.array_hash_map.Auto(u8, void) = .empty;
        defer elements.deinit(allocator);

        for (self.bytes) |b| {
            try elements.put(allocator, b, {});
        }

        return try allocator.dupe(u8, elements.keys());
    }

    pub fn locationOf(self: Bytes, needle: []const u8) ?Vec2 {
        var y: u64 = 0;
        while (y < self.height) : (y += 1) {
            if (mem.indexOf(u8, self.bytes[y * self.width .. (y + 1) * self.width], needle)) |x| {
                return vec2.from(.{ x, y });
            }
        }
        return null;
    }

    pub fn locationOfScalar(self: Bytes, scalar: u8) ?Vec2 {
        return self.locationOf(&.{scalar});
    }

    pub fn locationsOf(self: Bytes, allocator: Allocator, needle: []const u8) ![]Vec2 {
        var points: std.ArrayList(Vec2) = .empty;
        if (self.width >= needle.len) {
            errdefer points.deinit(allocator);
            var y: u64 = 0;
            while (y < self.height) : (y += 1) {
                var x: u64 = 0;
                while (x <= self.width - needle.len) : (x += 1) {
                    const index = self.byteIndexOf(x, y);
                    if (mem.eql(u8, self.bytes[index .. index + needle.len], needle)) {
                        try points.append(allocator, vec2.from(.{ x, y }));
                    }
                }
            }
        }
        return points.toOwnedSlice(allocator);
    }

    pub fn locationsOfScalar(self: Bytes, allocator: Allocator, scalar: u8) ![]Vec2 {
        return try self.locationsOf(allocator, &.{scalar});
    }

    pub fn neighborsOfRect(self: Bytes, allocator: Allocator, a: Vec2, b: Vec2) ![]Vec2 {
        const one: Vec2 = @splat(1);
        return try self.borderOfRect(allocator, @min(a, b) - one, @max(a, b) + one);
    }

    pub fn borderOfRect(self: Bytes, allocator: Allocator, a: Vec2, b: Vec2) ![]Vec2 {
        var locations: std.ArrayList(Vec2) = .empty;
        errdefer locations.deinit(allocator);
        const nw_corner = @min(a, b);
        const size = @max(a, b) - nw_corner;

        var x: i64 = 0;
        var y: i64 = 0;

        while (x < size[0]) : (x += 1) {
            if (self.isInBounds(nw_corner + Vec2{ x, y })) try locations.append(allocator, nw_corner + Vec2{ x, y });
        }
        while (y < size[1]) : (y += 1) {
            if (self.isInBounds(nw_corner + Vec2{ x, y })) try locations.append(allocator, nw_corner + Vec2{ x, y });
        }
        while (x > 0) : (x -= 1) {
            if (self.isInBounds(nw_corner + Vec2{ x, y })) try locations.append(allocator, nw_corner + Vec2{ x, y });
        }
        while (y > 0) : (y -= 1) {
            if (self.isInBounds(nw_corner + Vec2{ x, y })) try locations.append(allocator, nw_corner + Vec2{ x, y });
        }

        return locations.toOwnedSlice(allocator);
    }

    pub fn count(self: Bytes, needle: []const u8) u64 {
        var sum: u64 = 0;
        var y: u64 = 0;
        while (y < self.height) : (y += 1) {
            sum += mem.count(u8, self.bytes[y * self.width .. (y + 1) * self.width], needle);
        }
        return sum;
    }

    pub fn countScalar(self: Bytes, scalar: u8) u64 {
        return self.count(&.{scalar});
    }

    pub fn get(self: Bytes, p: Vec2) ?u8 {
        if (!self.isInBounds(p)) return null;
        return self.bytes[self.byteIndexOfVec(p)];
    }

    pub fn set(self: Bytes, p: Vec2, value: u8) void {
        if (!self.isInBounds(p)) return;
        self.bytes[self.byteIndexOfVec(p)] = value;
    }

    pub fn swapValues(self: Bytes, a: Vec2, b: Vec2) void {
        if (self.isInBounds(a) and self.isInBounds(b)) {
            mem.swap(u8, &self.bytes[self.byteIndexOfVec(a)], &self.bytes[self.byteIndexOfVec(b)]);
        }
    }

    pub fn row(self: Bytes, index: usize) []u8 {
        return self.bytes[index * self.width .. (index + 1) * self.width];
    }

    pub fn print(self: Bytes) void {
        std.debug.print("\n", .{});
        for (0..self.height) |r| {
            std.debug.print("{s}\n", .{self.row(r)});
        }
    }

    /// Print rectangle from a to b (both inclusive).
    pub fn printRect(self: Bytes, a: Vec2, b: Vec2) void {
        if (!self.isInBounds(a) or !self.isInBounds(b)) return;
        const nw_corner = @min(a, b);
        const se_corner = @max(a, b);
        const width: u64 = @intCast(se_corner[0] - nw_corner[0] + 1);
        const height: u64 = @intCast(se_corner[1] - nw_corner[1] + 1);

        const x: u64 = @intCast(nw_corner[0]);
        const t: u64 = @intCast(nw_corner[1]);
        std.debug.print("\n", .{});
        for (t..t + height) |y| {
            std.debug.print("{s}\n", .{self.bytes[self.byteIndexOf(x, y)..self.byteIndexOf(x + width, y)]});
        }
    }
};

test Bytes {
    const gpa = std.testing.allocator;
    const grid = try Bytes.parse(gpa, "#.#\n.S.\n#.#\n");
    defer grid.deinit(gpa);

    try std.testing.expectEqual(3, grid.width);
    try std.testing.expectEqual(3, grid.height);
    try std.testing.expectEqual(Vec2{ 1, 1 }, grid.locationOfScalar('S').?);
    try std.testing.expectEqual(4, grid.countScalar('#'));
    try std.testing.expectEqual('#', grid.get(vec2.zero).?);
    try std.testing.expectEqual(null, grid.get(w));
    try std.testing.expectEqual(Vec2{ 3, 3 }, grid.corner(se));
    try std.testing.expectEqual(Vec2{ 3, 0 }, grid.corner(e));

    const scalars = try grid.scalars(gpa);
    defer gpa.free(scalars);
    try std.testing.expectEqualSlices(u8, "#.S", scalars);

    const hashes = try grid.locationsOfScalar(gpa, '#');
    defer gpa.free(hashes);
    try std.testing.expectEqual(4, hashes.len);

    const border = try grid.neighborsOfRect(gpa, .{ 1, 1 }, .{ 1, 1 });
    defer gpa.free(border);
    try std.testing.expectEqual(8, border.len);

    const transposed = try grid.transpose(gpa);
    defer transposed.deinit(gpa);
    try std.testing.expectEqualSlices(u8, grid.bytes, transposed.bytes);
}

test Vec2 {
    const a: Vec2 = vec2.zero;
    const b: Vec2 = .{ 3, -4 };
    try std.testing.expectEqual(7, vec2.manhattanDistance(a, b));
    try std.testing.expectEqual(4, vec2.chebyshevDistance(a, b));
    try std.testing.expectEqual(5.0, vec2.euclideanDistance(a, b));
    try std.testing.expectEqual(e, -vec2.perpendicular(n));
    try std.testing.expectEqual(Vec2{ 1, -1 }, ne);
}
