const std = @import("std");
const mem = std.mem;
const Allocator = mem.Allocator;
const ArrayList = std.ArrayList;
const AutoHashMap = std.AutoHashMapUnmanaged;
const PriorityQueue = std.PriorityQueue;

pub const Query = enum {
    cost,
    route,
    routes,
    all_routes,
};
const all_routes_not_supported = "aStar/dijkstra do not support .all_routes, use allRoutes instead";

pub fn Implicit(
    comptime T: type,
    comptime Context: type,
    comptime adjacencyFn: fn (context: Context, adjacency_buf: []struct { T, u64 }, a: T) []struct { T, u64 },
) type {
    return struct {
        const Self = @This();
        const Edge = struct { T, u64 };

        /// Unmanaged: holds no allocator and owns no memory, so there is nothing to deinit.
        /// Each search takes one allocator for both its bookkeeping and the returned `Result`.
        context: Context,

        pub fn init(context: Context) Self {
            return .{ .context = context };
        }

        /// Routes are stored end → start. Free with `Result.deinit` using the allocator passed to the search.
        /// - `cost`: cost of the cheapest route
        /// - `route`: one cheapest route
        /// - `routes`: all cheapest routes
        /// - `all_routes`: every loop-free route, regardless of cost. Only returned by `allRoutes`;
        ///   `aStar`/`dijkstra` reject it at compile time.
        pub const Result = union(Query) {
            cost: u64,
            route: ArrayList(T),
            routes: ArrayList(ArrayList(T)),
            all_routes: ArrayList(ArrayList(T)),

            pub fn deinit(self: *Result, allocator: Allocator) void {
                switch (self.*) {
                    .cost => {},
                    .route => |*route| route.deinit(allocator),
                    .routes, .all_routes => |*routes| {
                        for (routes.items) |*route| route.deinit(allocator);
                        routes.deinit(allocator);
                    },
                }
            }
        };

        /// Two options for ends: Either a list of KNOWN end points, or a function checking
        /// for the context of a node to determine if it is an end.
        pub const End = union(enum) {
            ends: []const T,
            isEndFn: *const fn (context: Context, a: T) bool,

            fn reached(self: End, context: Context, a: T) bool {
                return switch (self) {
                    .ends => |ends| for (ends) |e| {
                        if (std.meta.eql(e, a)) break true;
                    } else false,
                    .isEndFn => |f| f(context, a),
                };
            }
        };

        const Node = struct {
            t: T,
            cost: u64,
            cost_est: u64,
        };

        fn Visit(comptime query: Query) type {
            return switch (query) {
                .cost => struct {
                    cost: u64 = std.math.maxInt(u64),
                },
                .route => struct {
                    cost: u64 = std.math.maxInt(u64),
                    prev: ?T = null,
                },
                .routes => struct {
                    cost: u64 = std.math.maxInt(u64),
                    prev: std.ArrayListUnmanaged(T) = .empty,

                    fn containsPrev(self: @This(), a: T) bool {
                        for (self.prev.items) |p| {
                            if (std.meta.eql(a, p)) return true;
                        }
                        return false;
                    }
                },
                .all_routes => @compileError(all_routes_not_supported),
            };
        }

        fn Visited(comptime query: Query) type {
            return AutoHashMap(T, Visit(query));
        }

        // b and a swapped for tie break: larger cost is closer to goal
        const Queue = PriorityQueue(Node, Context, struct {
            fn order(_: Context, a: Node, b: Node) std.math.Order {
                const primary = std.math.order(a.cost_est, b.cost_est);
                return if (primary != .eq) primary else std.math.order(b.cost, a.cost);
            }
        }.order);

        /// A-Star algorithm
        /// Without a `heuristicFn` falls back to Dijkstra's algorithm.
        pub fn aStar(
            self: Self,
            allocator: Allocator,
            adjacency_buffer_size: usize,
            comptime heuristicFn: ?fn (context: Context, a: T) u64,
            comptime query: Query,
            starts: []const T,
            end: End,
        ) !Result {
            return self.search(allocator, adjacency_buffer_size, heuristicFn orelse noHeuristic, query, starts, end);
        }

        /// Classic Dijkstra algorithm (without heuristic)
        pub fn dijkstra(
            self: Self,
            allocator: Allocator,
            adjacency_buffer_size: usize,
            comptime query: Query,
            starts: []const T,
            end: End,
        ) !Result {
            return self.search(allocator, adjacency_buffer_size, noHeuristic, query, starts, end);
        }

        fn noHeuristic(_: Context, _: T) u64 {
            return 0;
        }

        fn search(
            self: Self,
            allocator: Allocator,
            adjacency_buffer_size: usize,
            comptime heuristicFn: fn (context: Context, a: T) u64,
            comptime query: Query,
            starts: []const T,
            end: End,
        ) !Result {
            if (query == .all_routes) @compileError(all_routes_not_supported);

            // Setup / Preparation

            var visited: Visited(query) = .empty;
            defer {
                if (query == .routes) {
                    var it = visited.valueIterator();
                    while (it.next()) |v| v.prev.deinit(allocator);
                }
                visited.deinit(allocator);
            }

            var queue = Queue.initContext(self.context);
            defer queue.deinit(allocator);

            for (starts) |start| {
                try queue.push(allocator, Node{ .t = start, .cost = 0, .cost_est = heuristicFn(self.context, start) });
                try visited.put(allocator, start, .{ .cost = 0 });
            }

            var ends: std.array_hash_map.Auto(Node, void) = .empty;
            defer ends.deinit(allocator);

            const adjacency_buf = try allocator.alloc(struct { T, u64 }, adjacency_buffer_size);
            defer allocator.free(adjacency_buf);

            // Run

            while (queue.pop()) |node| {
                // Skip if we discovered this node already on a faster path
                if (visited.getPtr(node.t)) |current_record| if (node.cost > current_record.cost) continue;

                // Note: A heuristic function must be admissible, meaning it should never
                // overestimate the remaining costs (meaning being pessimistic).
                // Otherwise it might give the wrong result here, since comparison is with
                // heuristic included for early exit
                if (ends.count() > 0 and ends.keys()[0].cost_est < node.cost_est) break;
                if (end.reached(self.context, node.t)) {
                    try ends.put(allocator, node, {});
                    switch (query) {
                        .cost, .route => break,
                        .routes => continue,
                        .all_routes => unreachable,
                    }
                }

                for (adjacencyFn(self.context, adjacency_buf, node.t)) |neighbor| {
                    const n_t = neighbor.@"0";
                    const n_c = neighbor.@"1";
                    const next = Node{ .t = n_t, .cost = node.cost + n_c, .cost_est = node.cost + n_c + heuristicFn(self.context, n_t) };

                    const gop = try visited.getOrPut(allocator, next.t);
                    if (!gop.found_existing) gop.value_ptr.* = .{};
                    const rec = gop.value_ptr;

                    if (next.cost < rec.cost) {
                        rec.cost = next.cost;
                        switch (query) {
                            .cost => {},
                            .route => rec.prev = node.t,
                            .routes => {
                                rec.prev.clearRetainingCapacity();
                                try rec.prev.append(allocator, node.t);
                            },
                            .all_routes => unreachable,
                        }
                        try queue.push(allocator, next);
                    } else if (query == .routes) {
                        if (next.cost == rec.cost and !rec.containsPrev(node.t)) {
                            try rec.prev.append(allocator, node.t);
                        }
                    }
                }
            }

            switch (query) {
                .cost => return .{ .cost = if (ends.count() > 0) ends.keys()[0].cost else std.math.maxInt(u64) },
                .route => {
                    var route: ArrayList(T) = .empty;
                    errdefer route.deinit(allocator);
                    if (ends.count() > 0) {
                        var t = ends.keys()[0].t;
                        try route.append(allocator, t);
                        while (visited.getPtr(t).?.prev) |p| {
                            t = p;
                            try route.append(allocator, t);
                        }
                    }
                    return .{ .route = route };
                },
                .routes => {
                    var routes: ArrayList(ArrayList(T)) = .empty;
                    errdefer freeRoutes(allocator, &routes);
                    for (ends.keys()) |node| {
                        try routes.append(allocator, .empty);
                        try buildRoutesRecursive(allocator, visited, &routes, routes.items.len - 1, node.t);
                    }
                    return .{ .routes = routes };
                },
                .all_routes => unreachable,
            }
        }

        fn buildRoutesRecursive(
            allocator: Allocator,
            visited: Visited(.routes),
            routes: *ArrayList(ArrayList(T)),
            route_index: usize,
            t: T,
        ) !void {
            try routes.items[route_index].append(allocator, t);
            const prev = visited.get(t).?.prev.items;
            if (prev.len == 0) return;
            for (prev[1..]) |p| {
                var new_route = try routes.items[route_index].clone(allocator);
                errdefer new_route.deinit(allocator);
                try routes.append(allocator, new_route);
                try buildRoutesRecursive(allocator, visited, routes, routes.items.len - 1, p);
            }
            try buildRoutesRecursive(allocator, visited, routes, route_index, prev[0]);
        }

        fn freeRoutes(allocator: Allocator, routes: *ArrayList(ArrayList(T))) void {
            for (routes.items) |*route| route.deinit(allocator);
            routes.deinit(allocator);
        }

        /// Exhaustive depth-first search for every loop-free route from any start to an end node,
        /// regardless of cost (exponential!). A route stops at the first end node it reaches.
        /// Returns a `Result` with the `.all_routes` tag.
        pub fn allRoutes(self: Self, allocator: Allocator, adjacency_buf_size: usize, starts: []const T, end: End) !Result {
            var dfs: Dfs = .{
                .graph = self,
                .adjacency_buf = try allocator.alloc(Edge, adjacency_buf_size),
            };
            defer allocator.free(dfs.adjacency_buf);
            defer dfs.path.deinit(allocator);
            defer dfs.on_path.deinit(allocator);
            errdefer freeRoutes(allocator, &dfs.routes);

            for (starts) |start| try dfs.visit(allocator, start, end);
            return .{ .all_routes = dfs.routes };
        }

        const Dfs = struct {
            graph: Self,
            adjacency_buf: []Edge,
            path: ArrayList(T) = .empty,
            on_path: AutoHashMap(T, void) = .empty,
            routes: ArrayList(ArrayList(T)) = .empty,

            fn visit(dfs: *Dfs, allocator: Allocator, t: T, end: End) !void {
                try dfs.path.append(allocator, t);
                defer _ = dfs.path.pop();
                try dfs.on_path.put(allocator, t, {});
                defer _ = dfs.on_path.remove(t);

                if (end.reached(dfs.graph.context, t)) {
                    var route = try dfs.path.clone(allocator);
                    errdefer route.deinit(allocator);
                    mem.reverse(T, route.items); // end → start, like the other results
                    try dfs.routes.append(allocator, route);
                    return;
                }

                // Deeper calls reuse adjacency_buf, so keep a copy of this level's neighbors.
                const neighbors = try allocator.dupe(Edge, adjacencyFn(dfs.graph.context, dfs.adjacency_buf, t));
                defer allocator.free(neighbors);
                for (neighbors) |neighbor| {
                    if (!dfs.on_path.contains(neighbor.@"0")) try dfs.visit(allocator, neighbor.@"0", end);
                }
            }
        };
    };
}

// ---------------------------------------------------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------------------------------------------------

/// Open 3x3 grid, all edges cost 1. Nodes are indices:
/// 0 1 2
/// 3 4 5
/// 6 7 8
const test_grid = struct {
    const G = Implicit(u8, void, adjacent);
    const adjacency_buffer_size = 4;

    fn graph() G {
        return .init({});
    }

    fn adjacent(_: void, buf: []struct { u8, u64 }, a: u8) []struct { u8, u64 } {
        var n: usize = 0;
        const x = a % 3;
        const y = a / 3;
        if (x > 0) buf[n] = .{ a - 1, 1 };
        n += @intFromBool(x > 0);
        if (x < 2) buf[n] = .{ a + 1, 1 };
        n += @intFromBool(x < 2);
        if (y > 0) buf[n] = .{ a - 3, 1 };
        n += @intFromBool(y > 0);
        if (y < 2) buf[n] = .{ a + 3, 1 };
        n += @intFromBool(y < 2);
        return buf[0..n];
    }

    /// Manhattan distance to node 8.
    fn heuristic(_: void, a: u8) u64 {
        return (2 - a % 3) + (2 - a / 3);
    }

    fn isEnd(_: void, a: u8) bool {
        return a == 8;
    }

    /// `route` is stored end → start: checks its endpoints, length and that each step is a grid edge.
    fn expectRoute(route: []const u8, end: u8, start: u8, len: usize) !void {
        try std.testing.expectEqual(len, route.len);
        try std.testing.expectEqual(end, route[0]);
        try std.testing.expectEqual(start, route[route.len - 1]);
        for (route[0 .. route.len - 1], route[1..]) |a, b| {
            const dx = @max(a % 3, b % 3) - @min(a % 3, b % 3);
            const dy = @max(a / 3, b / 3) - @min(a / 3, b / 3);
            try std.testing.expectEqual(1, dx + dy);
        }
    }

    fn expectDistinctRoutes(routes: []const ArrayList(u8)) !void {
        for (routes, 0..) |a, i| {
            for (routes[i + 1 ..]) |b| {
                try std.testing.expect(!mem.eql(u8, a.items, b.items));
            }
        }
    }
};

/// Directed weighted graph where the cheapest route is not the one with the fewest edges:
/// 0 →(10) 1, 0 →(1) 2, 2 →(1) 1, 1 →(1) 3. Cheapest 0 → 3 is 0, 2, 1, 3 with cost 3.
const test_weighted = struct {
    const G = Implicit(u8, void, adjacent);
    const adjacency_buffer_size = 2;

    fn graph() G {
        return .init({});
    }

    fn adjacent(_: void, buf: []struct { u8, u64 }, a: u8) []struct { u8, u64 } {
        const edges: []const struct { u8, u64 } = switch (a) {
            0 => &.{ .{ 1, 10 }, .{ 2, 1 } },
            1 => &.{.{ 3, 1 }},
            2 => &.{.{ 1, 1 }},
            else => &.{},
        };
        @memcpy(buf[0..edges.len], edges);
        return buf[0..edges.len];
    }

    /// Admissible: remaining cheapest cost to node 3.
    fn heuristic(_: void, a: u8) u64 {
        return switch (a) {
            0 => 3,
            1 => 1,
            2 => 2,
            else => 0,
        };
    }
};

// --- dijkstra, End.ends ---

test "dijkstra .ends: cost" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().dijkstra(gpa, test_grid.adjacency_buffer_size, .cost, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try std.testing.expectEqual(4, result.cost);
}

test "dijkstra .ends: route" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().dijkstra(gpa, test_grid.adjacency_buffer_size, .route, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try test_grid.expectRoute(result.route.items, 8, 0, 5);
}

test "dijkstra .ends: routes" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().dijkstra(gpa, test_grid.adjacency_buffer_size, .routes, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    // Shortest monotone paths through a 3x3 grid: C(4, 2) = 6.
    try std.testing.expectEqual(6, result.routes.items.len);
    for (result.routes.items) |route| try test_grid.expectRoute(route.items, 8, 0, 5);
    try test_grid.expectDistinctRoutes(result.routes.items);
}

test "dijkstra .ends: multiple ends, routes reach each nearest end" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().dijkstra(gpa, test_grid.adjacency_buffer_size, .routes, &.{0}, .{ .ends = &.{ 2, 6, 8 } });
    defer result.deinit(gpa);
    // 2 and 6 are both at distance 2, 8 is farther and must not show up.
    try std.testing.expectEqual(2, result.routes.items.len);
    var reached: [9]bool = @splat(false);
    for (result.routes.items) |route| {
        try std.testing.expectEqual(3, route.items.len);
        reached[route.items[0]] = true;
    }
    try std.testing.expect(reached[2] and reached[6] and !reached[8]);
}

test "dijkstra .ends: multiple starts" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().dijkstra(gpa, test_grid.adjacency_buffer_size, .route, &.{ 0, 7 }, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try test_grid.expectRoute(result.route.items, 8, 7, 2);
}

test "dijkstra .ends: unreachable end" {
    const gpa = std.testing.allocator;
    const graph = test_grid.graph();
    const no_end: test_grid.G.End = .{ .ends = &.{} };

    var cost = try graph.dijkstra(gpa, test_grid.adjacency_buffer_size, .cost, &.{0}, no_end);
    defer cost.deinit(gpa);
    try std.testing.expectEqual(std.math.maxInt(u64), cost.cost);

    var route = try graph.dijkstra(gpa, test_grid.adjacency_buffer_size, .route, &.{0}, no_end);
    defer route.deinit(gpa);
    try std.testing.expectEqual(0, route.route.items.len);

    var routes = try graph.dijkstra(gpa, test_grid.adjacency_buffer_size, .routes, &.{0}, no_end);
    defer routes.deinit(gpa);
    try std.testing.expectEqual(0, routes.routes.items.len);
}

test "dijkstra .ends: weighted graph prefers cheaper over shorter" {
    const gpa = std.testing.allocator;
    var result = try test_weighted.graph().dijkstra(gpa, test_weighted.adjacency_buffer_size, .route, &.{0}, .{ .ends = &.{3} });
    defer result.deinit(gpa);
    try std.testing.expectEqualSlices(u8, &.{ 3, 1, 2, 0 }, result.route.items);
}

// --- dijkstra, End.isEndFn ---

test "dijkstra .isEndFn: cost" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().dijkstra(gpa, test_grid.adjacency_buffer_size, .cost, &.{0}, .{ .isEndFn = &test_grid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(4, result.cost);
}

test "dijkstra .isEndFn: route" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().dijkstra(gpa, test_grid.adjacency_buffer_size, .route, &.{0}, .{ .isEndFn = &test_grid.isEnd });
    defer result.deinit(gpa);
    try test_grid.expectRoute(result.route.items, 8, 0, 5);
}

test "dijkstra .isEndFn: routes" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().dijkstra(gpa, test_grid.adjacency_buffer_size, .routes, &.{0}, .{ .isEndFn = &test_grid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(6, result.routes.items.len);
    for (result.routes.items) |route| try test_grid.expectRoute(route.items, 8, 0, 5);
    try test_grid.expectDistinctRoutes(result.routes.items);
}

// --- aStar, End.ends ---

test "aStar .ends: cost" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().aStar(gpa, test_grid.adjacency_buffer_size, test_grid.heuristic, .cost, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try std.testing.expectEqual(4, result.cost);
}

test "aStar .ends: route" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().aStar(gpa, test_grid.adjacency_buffer_size, test_grid.heuristic, .route, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try test_grid.expectRoute(result.route.items, 8, 0, 5);
}

test "aStar .ends: routes" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().aStar(gpa, test_grid.adjacency_buffer_size, test_grid.heuristic, .routes, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try std.testing.expectEqual(6, result.routes.items.len);
    for (result.routes.items) |route| try test_grid.expectRoute(route.items, 8, 0, 5);
    try test_grid.expectDistinctRoutes(result.routes.items);
}

test "aStar .ends: weighted graph prefers cheaper over shorter" {
    const gpa = std.testing.allocator;
    var result = try test_weighted.graph().aStar(gpa, test_weighted.adjacency_buffer_size, test_weighted.heuristic, .route, &.{0}, .{ .ends = &.{3} });
    defer result.deinit(gpa);
    try std.testing.expectEqualSlices(u8, &.{ 3, 1, 2, 0 }, result.route.items);
}

test "aStar .ends: null heuristic behaves like dijkstra" {
    const gpa = std.testing.allocator;
    const graph = test_grid.graph();

    var cost = try graph.aStar(gpa, test_grid.adjacency_buffer_size, null, .cost, &.{0}, .{ .ends = &.{8} });
    defer cost.deinit(gpa);
    try std.testing.expectEqual(4, cost.cost);

    var routes = try graph.aStar(gpa, test_grid.adjacency_buffer_size, null, .routes, &.{0}, .{ .ends = &.{8} });
    defer routes.deinit(gpa);
    try std.testing.expectEqual(6, routes.routes.items.len);
}

// --- aStar, End.isEndFn ---

test "aStar .isEndFn: cost" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().aStar(gpa, test_grid.adjacency_buffer_size, test_grid.heuristic, .cost, &.{0}, .{ .isEndFn = &test_grid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(4, result.cost);
}

test "aStar .isEndFn: route" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().aStar(gpa, test_grid.adjacency_buffer_size, test_grid.heuristic, .route, &.{0}, .{ .isEndFn = &test_grid.isEnd });
    defer result.deinit(gpa);
    try test_grid.expectRoute(result.route.items, 8, 0, 5);
}

test "aStar .isEndFn: routes" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().aStar(gpa, test_grid.adjacency_buffer_size, test_grid.heuristic, .routes, &.{0}, .{ .isEndFn = &test_grid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(6, result.routes.items.len);
    for (result.routes.items) |route| try test_grid.expectRoute(route.items, 8, 0, 5);
    try test_grid.expectDistinctRoutes(result.routes.items);
}

// --- reuse ---

test "graph is reusable across searches with different ends" {
    const gpa = std.testing.allocator;
    const graph = test_grid.graph();
    inline for (.{ .{ 8, 4 }, .{ 4, 2 }, .{ 0, 0 } }) |case| {
        var result = try graph.dijkstra(gpa, test_grid.adjacency_buffer_size, .cost, &.{0}, .{ .ends = &.{case[0]} });
        defer result.deinit(gpa);
        try std.testing.expectEqual(case[1], result.cost);
    }
}

// --- allRoutes ---

test "allRoutes .ends" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().allRoutes(gpa, test_grid.adjacency_buffer_size, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    // Self-avoiding corner-to-corner paths in a 3x3 grid (OEIS A007764): 12.
    try std.testing.expectEqual(12, result.all_routes.items.len);
    for (result.all_routes.items) |route| {
        try std.testing.expectEqual(8, route.items[0]);
        try std.testing.expectEqual(0, route.items[route.items.len - 1]);
    }
    try test_grid.expectDistinctRoutes(result.all_routes.items);
}

test "allRoutes .isEndFn" {
    const gpa = std.testing.allocator;
    var result = try test_grid.graph().allRoutes(gpa, test_grid.adjacency_buffer_size, &.{0}, .{ .isEndFn = &test_grid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(12, result.all_routes.items.len);
    try test_grid.expectDistinctRoutes(result.all_routes.items);
}

test "allRoutes includes non-cheapest routes" {
    const gpa = std.testing.allocator;
    var result = try test_weighted.graph().allRoutes(gpa, test_weighted.adjacency_buffer_size, &.{0}, .{ .ends = &.{3} });
    defer result.deinit(gpa);
    // 0→1→3 (cost 11) and 0→2→1→3 (cost 3).
    try std.testing.expectEqual(2, result.all_routes.items.len);
}

test "allRoutes stops at the first end reached" {
    const gpa = std.testing.allocator;
    // With both 1 and 3 as ends, no route may continue past 1.
    var result = try test_weighted.graph().allRoutes(gpa, test_weighted.adjacency_buffer_size, &.{0}, .{ .ends = &.{ 1, 3 } });
    defer result.deinit(gpa);
    try std.testing.expectEqual(2, result.all_routes.items.len);
    for (result.all_routes.items) |route| try std.testing.expectEqual(1, route.items[0]);
}
