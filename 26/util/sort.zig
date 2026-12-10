const std = @import("std");
const mem = std.mem;

/// Unstable in-place sort, see https://ziglang.org/documentation/0.13.0/std/#std.sort.heapContext
pub fn heapOrder(
    comptime T: type,
    items: []T,
    context: anytype,
    comptime lessThanFn: fn (@TypeOf(context), lhs: T, rhs: T) std.math.Order,
) void {
    const Context = struct {
        items: []T,
        sub_ctx: @TypeOf(context),

        pub fn lessThan(ctx: @This(), a: usize, b: usize) bool {
            return lessThanFn(ctx.sub_ctx, ctx.items[a], ctx.items[b]) == std.math.Order.lt;
        }

        pub fn swap(ctx: @This(), a: usize, b: usize) void {
            return mem.swap(T, &ctx.items[a], &ctx.items[b]);
        }
    };
    std.sort.heapContext(0, items.len, Context{ .items = items, .sub_ctx = context });
}

test heapOrder {
    var items = [_]u8{ 3, 1, 2 };
    heapOrder(u8, &items, {}, struct {
        fn order(_: void, a: u8, b: u8) std.math.Order {
            return std.math.order(a, b);
        }
    }.order);
    try std.testing.expectEqualSlices(u8, &.{ 1, 2, 3 }, &items);
}
