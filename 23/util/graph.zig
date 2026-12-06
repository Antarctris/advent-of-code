const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const AutoHashMap = std.AutoHashMapUnmanaged;
const PriorityQueue = std.PriorityQueue;

pub const ResultType = enum {
    cost,
    route,
    routes,
    all_routes,
};

pub fn Graph(
    comptime T: type,
    comptime Context: type,
    comptime adjacencyFn: fn (context: Context, adjacency_buf: []struct { T, u64 }, a: T) []struct { T, u64 },
) type {
    return struct {
        const Self = @This();
        const Edge = struct { T, u64 };

        /// Used for internal bookkeeping during a search.
        allocator: Allocator,
        context: Context,

        pub fn init(allocator: Allocator, context: Context) Self {
            return Self{
                .allocator = allocator,
                .context = context,
            };
        }

        pub fn deinit(self: *Self) void {
            _ = self;
        }

        /// Routes are stored end → start. Free with `Result.deinit` using the allocator passed to the search.
        /// - `cost`: cost of the cheapest route
        /// - `route`: one cheapest route
        /// - `routes`: all cheapest routes
        /// - `all_routes`: every loop-free route, regardless of cost. Only returned by `allRoutes`;
        ///   `a_star`/`dijkstra` reject it at compile time.
        pub const Result = union(ResultType) {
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
        };

        const Visit = struct {
            cost: u64 = std.math.maxInt(u64),
            prev: ?[]T = null,
            len: usize = 0,

            fn appendPrev(self: *Visit, allocator: Allocator, a: T) !void {
                if (self.prev == null) {
                    self.prev = try allocator.alloc(T, 5);
                } else if (self.len >= self.prev.?.len) {
                    self.prev = try allocator.realloc(self.prev.?, self.prev.?.len + 5);
                }
                self.prev.?[self.len] = a;
                self.len += 1;
            }

            fn containsPrev(self: Visit, a: T) bool {
                const prev = self.prev orelse return false;
                for (prev[0..self.len]) |p| {
                    if (std.meta.eql(a, p)) return true;
                }
                return false;
            }
        };

        const Visited = AutoHashMap(T, Visit);

        fn Queue(comptime heuristicFn: ?fn (context: Context, a: T) u64) type {
            return PriorityQueue(Node, Context, struct {
                fn order(context: Context, a: Node, b: Node) std.math.Order {
                    if (heuristicFn) |h| {
                        return std.math.order(a.cost + h(context, a.t), b.cost + h(context, b.t));
                    } else {
                        return std.math.order(a.cost, b.cost);
                    }
                }
            }.order);
        }

        /// A-Star algorithm
        /// Without a `heuristicFn` falls back to Dijkstra's algorithm.
        pub fn a_star(
            self: Self,
            allocator: Allocator,
            adjacency_buffer_size: usize,
            comptime heuristicFn: ?fn (context: Context, a: T) u64,
            comptime resultType: ResultType,
            starts: []const T,
            end: End,
        ) !Result {
            return self.search(allocator, adjacency_buffer_size, heuristicFn, resultType, starts, end);
        }

        /// Classic Dijkstra algorithm (without heuristic)
        pub fn dijkstra(
            self: Self,
            allocator: Allocator,
            adjacency_buffer_size: usize,
            comptime resultType: ResultType,
            starts: []const T,
            end: End,
        ) !Result {
            return self.search(allocator, adjacency_buffer_size, null, resultType, starts, end);
        }

        fn search(
            self: Self,
            result_allocator: Allocator,
            adjacency_buffer_size: usize,
            comptime heuristicFn: ?fn (context: Context, a: T) u64,
            comptime resultType: ResultType,
            starts: []const T,
            end: End,
        ) !Result {
            if (resultType == .all_routes) @compileError("a_star/dijkstra do not support .all_routes, use allRoutes instead");
            const allocator = self.allocator;

            var visited: Visited = .empty;
            defer {
                var visited_it = visited.valueIterator();
                while (visited_it.next()) |visit| {
                    if (visit.prev) |prev| allocator.free(prev);
                }
                visited.deinit(allocator);
            }

            var queue: Queue(heuristicFn) = .initContext(self.context);
            defer queue.deinit(allocator);

            for (starts) |start| {
                try queue.push(allocator, Node{ .t = start, .cost = 0 });
                try visited.put(allocator, start, Visit{ .cost = 0 });
            }

            var ends: std.array_hash_map.Auto(Node, void) = .empty;
            defer ends.deinit(allocator);

            const adjacency_buf = try allocator.alloc(struct { T, u64 }, adjacency_buffer_size);
            defer allocator.free(adjacency_buf);

            while (queue.pop()) |node| {
                if (ends.count() > 0 and ends.keys()[0].cost < node.cost) break;
                if (end.reached(self.context, node.t)) {
                    try ends.put(allocator, node, {});
                    switch (resultType) {
                        .cost, .route => break,
                        .routes => continue,
                        .all_routes => unreachable,
                    }
                }

                const current_record = visited.get(node.t) orelse Visit{};
                if (node.cost > current_record.cost) continue;

                for (adjacencyFn(self.context, adjacency_buf, node.t)) |neighbor| {
                    const next = Node{ .t = neighbor.@"0", .cost = node.cost + neighbor.@"1" };

                    const gop = try visited.getOrPut(allocator, next.t);
                    if (!gop.found_existing) gop.value_ptr.* = .{};
                    const neighbor_record = gop.value_ptr;

                    if (next.cost < neighbor_record.cost) {
                        neighbor_record.cost = next.cost;
                        neighbor_record.len = 0;
                        try neighbor_record.appendPrev(allocator, node.t);
                        try queue.push(allocator, next);
                    } else if (next.cost == neighbor_record.cost and !neighbor_record.containsPrev(node.t)) {
                        try neighbor_record.appendPrev(allocator, node.t);
                    }
                }
            }

            switch (resultType) {
                .cost => return .{ .cost = if (ends.count() > 0) ends.keys()[0].cost else std.math.maxInt(u64) },
                .route => {
                    var route: ArrayList(T) = .empty;
                    errdefer route.deinit(result_allocator);
                    if (ends.count() > 0) {
                        var t = ends.keys()[0].t;
                        try route.append(result_allocator, t);
                        var visit = visited.get(t).?;
                        while (visit.len > 0) {
                            t = visit.prev.?[0];
                            try route.append(result_allocator, t);
                            visit = visited.get(t).?;
                        }
                    }
                    return .{ .route = route };
                },
                .routes => {
                    var routes: ArrayList(ArrayList(T)) = .empty;
                    errdefer freeRoutes(result_allocator, &routes);
                    for (ends.keys()) |node| {
                        try routes.append(result_allocator, .empty);
                        try buildRoutesRecursive(result_allocator, visited, &routes, routes.items.len - 1, node.t);
                    }
                    return .{ .routes = routes };
                },
                .all_routes => unreachable,
            }
        }

        fn freeRoutes(allocator: Allocator, routes: *ArrayList(ArrayList(T))) void {
            for (routes.items) |*route| route.deinit(allocator);
            routes.deinit(allocator);
        }

        /// Exhaustive depth-first search for every loop-free route from any start to an end node,
        /// regardless of cost (exponential!). A route stops at the first end node it reaches.
        /// Returns a `Result` with the `.all_routes` tag.
        pub fn allRoutes(self: Self, result_allocator: Allocator, adjacency_buf_size: usize, starts: []const T, end: End) !Result {
            const allocator = self.allocator;
            var dfs: Dfs = .{
                .graph = self,
                .allocator = allocator,
                .result_allocator = result_allocator,
                .adjacency_buf = try allocator.alloc(Edge, adjacency_buf_size),
            };
            defer allocator.free(dfs.adjacency_buf);
            defer dfs.path.deinit(allocator);
            defer dfs.on_path.deinit(allocator);
            errdefer freeRoutes(result_allocator, &dfs.routes);

            for (starts) |start| try dfs.visit(start, end);
            return .{ .all_routes = dfs.routes };
        }

        const Dfs = struct {
            graph: Self,
            allocator: Allocator,
            result_allocator: Allocator,
            adjacency_buf: []Edge,
            path: ArrayList(T) = .empty,
            on_path: AutoHashMap(T, void) = .empty,
            routes: ArrayList(ArrayList(T)) = .empty,

            fn visit(dfs: *Dfs, t: T, end: End) !void {
                try dfs.path.append(dfs.allocator, t);
                defer _ = dfs.path.pop();
                try dfs.on_path.put(dfs.allocator, t, {});
                defer _ = dfs.on_path.remove(t);

                if (end.reached(dfs.graph.context, t)) {
                    var route = try dfs.path.clone(dfs.result_allocator);
                    errdefer route.deinit(dfs.result_allocator);
                    std.mem.reverse(T, route.items); // end → start, like the other results
                    try dfs.routes.append(dfs.result_allocator, route);
                    return;
                }

                // Deeper calls reuse adjacency_buf, so keep a copy of this level's neighbors.
                const neighbors = try dfs.allocator.dupe(Edge, adjacencyFn(dfs.graph.context, dfs.adjacency_buf, t));
                defer dfs.allocator.free(neighbors);
                for (neighbors) |neighbor| {
                    if (!dfs.on_path.contains(neighbor.@"0")) try dfs.visit(neighbor.@"0", end);
                }
            }
        };

        fn buildRoutesRecursive(
            allocator: Allocator,
            visited: Visited,
            routes: *ArrayList(ArrayList(T)),
            route_index: usize,
            t: T,
        ) !void {
            try routes.items[route_index].append(allocator, t);
            const visit = visited.get(t).?;
            if (visit.len == 0) return;
            for (1..visit.len) |i| {
                var new_route = try routes.items[route_index].clone(allocator);
                errdefer new_route.deinit(allocator);
                try routes.append(allocator, new_route);
                try buildRoutesRecursive(allocator, visited, routes, routes.items.len - 1, visit.prev.?[i]);
            }
            try buildRoutesRecursive(allocator, visited, routes, route_index, visit.prev.?[0]);
        }
    };
}

// ---------------------------------------------------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------------------------------------------------

/// Open 3x3 grid, all edges cost 1. Nodes are indices:
/// 0 1 2
/// 3 4 5
/// 6 7 8
const TestGrid = struct {
    const G = Graph(u8, void, adjacent);
    const adjacency_buffer_size = 4;

    fn graph() G {
        return .init(std.testing.allocator, {});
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
                try std.testing.expect(!std.mem.eql(u8, a.items, b.items));
            }
        }
    }
};

/// Directed weighted graph where the cheapest route is not the one with the fewest edges:
/// 0 →(10) 1, 0 →(1) 2, 2 →(1) 1, 1 →(1) 3. Cheapest 0 → 3 is 0, 2, 1, 3 with cost 3.
const TestWeighted = struct {
    const G = Graph(u8, void, adjacent);
    const adjacency_buffer_size = 2;

    fn graph() G {
        return .init(std.testing.allocator, {});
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
    var result = try TestGrid.graph().dijkstra(gpa, TestGrid.adjacency_buffer_size, .cost, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try std.testing.expectEqual(4, result.cost);
}

test "dijkstra .ends: route" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().dijkstra(gpa, TestGrid.adjacency_buffer_size, .route, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try TestGrid.expectRoute(result.route.items, 8, 0, 5);
}

test "dijkstra .ends: routes" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().dijkstra(gpa, TestGrid.adjacency_buffer_size, .routes, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    // Shortest monotone paths through a 3x3 grid: C(4, 2) = 6.
    try std.testing.expectEqual(6, result.routes.items.len);
    for (result.routes.items) |route| try TestGrid.expectRoute(route.items, 8, 0, 5);
    try TestGrid.expectDistinctRoutes(result.routes.items);
}

test "dijkstra .ends: multiple ends, routes reach each nearest end" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().dijkstra(gpa, TestGrid.adjacency_buffer_size, .routes, &.{0}, .{ .ends = &.{ 2, 6, 8 } });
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
    var result = try TestGrid.graph().dijkstra(gpa, TestGrid.adjacency_buffer_size, .route, &.{ 0, 7 }, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try TestGrid.expectRoute(result.route.items, 8, 7, 2);
}

test "dijkstra .ends: unreachable end" {
    const gpa = std.testing.allocator;
    const graph = TestGrid.graph();
    const no_end: TestGrid.G.End = .{ .ends = &.{} };

    var cost = try graph.dijkstra(gpa, TestGrid.adjacency_buffer_size, .cost, &.{0}, no_end);
    defer cost.deinit(gpa);
    try std.testing.expectEqual(std.math.maxInt(u64), cost.cost);

    var route = try graph.dijkstra(gpa, TestGrid.adjacency_buffer_size, .route, &.{0}, no_end);
    defer route.deinit(gpa);
    try std.testing.expectEqual(0, route.route.items.len);

    var routes = try graph.dijkstra(gpa, TestGrid.adjacency_buffer_size, .routes, &.{0}, no_end);
    defer routes.deinit(gpa);
    try std.testing.expectEqual(0, routes.routes.items.len);
}

test "dijkstra .ends: weighted graph prefers cheaper over shorter" {
    const gpa = std.testing.allocator;
    var result = try TestWeighted.graph().dijkstra(gpa, TestWeighted.adjacency_buffer_size, .route, &.{0}, .{ .ends = &.{3} });
    defer result.deinit(gpa);
    try std.testing.expectEqualSlices(u8, &.{ 3, 1, 2, 0 }, result.route.items);
}

// --- dijkstra, End.isEndFn ---

test "dijkstra .isEndFn: cost" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().dijkstra(gpa, TestGrid.adjacency_buffer_size, .cost, &.{0}, .{ .isEndFn = &TestGrid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(4, result.cost);
}

test "dijkstra .isEndFn: route" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().dijkstra(gpa, TestGrid.adjacency_buffer_size, .route, &.{0}, .{ .isEndFn = &TestGrid.isEnd });
    defer result.deinit(gpa);
    try TestGrid.expectRoute(result.route.items, 8, 0, 5);
}

test "dijkstra .isEndFn: routes" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().dijkstra(gpa, TestGrid.adjacency_buffer_size, .routes, &.{0}, .{ .isEndFn = &TestGrid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(6, result.routes.items.len);
    for (result.routes.items) |route| try TestGrid.expectRoute(route.items, 8, 0, 5);
    try TestGrid.expectDistinctRoutes(result.routes.items);
}

// --- a_star, End.ends ---

test "a_star .ends: cost" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().a_star(gpa, TestGrid.adjacency_buffer_size, TestGrid.heuristic, .cost, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try std.testing.expectEqual(4, result.cost);
}

test "a_star .ends: route" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().a_star(gpa, TestGrid.adjacency_buffer_size, TestGrid.heuristic, .route, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try TestGrid.expectRoute(result.route.items, 8, 0, 5);
}

test "a_star .ends: routes" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().a_star(gpa, TestGrid.adjacency_buffer_size, TestGrid.heuristic, .routes, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    try std.testing.expectEqual(6, result.routes.items.len);
    for (result.routes.items) |route| try TestGrid.expectRoute(route.items, 8, 0, 5);
    try TestGrid.expectDistinctRoutes(result.routes.items);
}

test "a_star .ends: weighted graph prefers cheaper over shorter" {
    const gpa = std.testing.allocator;
    var result = try TestWeighted.graph().a_star(gpa, TestWeighted.adjacency_buffer_size, TestWeighted.heuristic, .route, &.{0}, .{ .ends = &.{3} });
    defer result.deinit(gpa);
    try std.testing.expectEqualSlices(u8, &.{ 3, 1, 2, 0 }, result.route.items);
}

test "a_star .ends: null heuristic behaves like dijkstra" {
    const gpa = std.testing.allocator;
    const graph = TestGrid.graph();

    var cost = try graph.a_star(gpa, TestGrid.adjacency_buffer_size, null, .cost, &.{0}, .{ .ends = &.{8} });
    defer cost.deinit(gpa);
    try std.testing.expectEqual(4, cost.cost);

    var routes = try graph.a_star(gpa, TestGrid.adjacency_buffer_size, null, .routes, &.{0}, .{ .ends = &.{8} });
    defer routes.deinit(gpa);
    try std.testing.expectEqual(6, routes.routes.items.len);
}

// --- a_star, End.isEndFn ---

test "a_star .isEndFn: cost" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().a_star(gpa, TestGrid.adjacency_buffer_size, TestGrid.heuristic, .cost, &.{0}, .{ .isEndFn = &TestGrid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(4, result.cost);
}

test "a_star .isEndFn: route" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().a_star(gpa, TestGrid.adjacency_buffer_size, TestGrid.heuristic, .route, &.{0}, .{ .isEndFn = &TestGrid.isEnd });
    defer result.deinit(gpa);
    try TestGrid.expectRoute(result.route.items, 8, 0, 5);
}

test "a_star .isEndFn: routes" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().a_star(gpa, TestGrid.adjacency_buffer_size, TestGrid.heuristic, .routes, &.{0}, .{ .isEndFn = &TestGrid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(6, result.routes.items.len);
    for (result.routes.items) |route| try TestGrid.expectRoute(route.items, 8, 0, 5);
    try TestGrid.expectDistinctRoutes(result.routes.items);
}

// --- reuse ---

test "graph is reusable across searches with different ends" {
    const gpa = std.testing.allocator;
    const graph = TestGrid.graph();
    inline for (.{ .{ 8, 4 }, .{ 4, 2 }, .{ 0, 0 } }) |case| {
        var result = try graph.dijkstra(gpa, TestGrid.adjacency_buffer_size, .cost, &.{0}, .{ .ends = &.{case[0]} });
        defer result.deinit(gpa);
        try std.testing.expectEqual(case[1], result.cost);
    }
}

// --- allRoutes ---

test "allRoutes .ends" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().allRoutes(gpa, TestGrid.adjacency_buffer_size, &.{0}, .{ .ends = &.{8} });
    defer result.deinit(gpa);
    // Self-avoiding corner-to-corner paths in a 3x3 grid (OEIS A007764): 12.
    try std.testing.expectEqual(12, result.all_routes.items.len);
    for (result.all_routes.items) |route| {
        try std.testing.expectEqual(8, route.items[0]);
        try std.testing.expectEqual(0, route.items[route.items.len - 1]);
    }
    try TestGrid.expectDistinctRoutes(result.all_routes.items);
}

test "allRoutes .isEndFn" {
    const gpa = std.testing.allocator;
    var result = try TestGrid.graph().allRoutes(gpa, TestGrid.adjacency_buffer_size, &.{0}, .{ .isEndFn = &TestGrid.isEnd });
    defer result.deinit(gpa);
    try std.testing.expectEqual(12, result.all_routes.items.len);
    try TestGrid.expectDistinctRoutes(result.all_routes.items);
}

test "allRoutes includes non-cheapest routes" {
    const gpa = std.testing.allocator;
    var result = try TestWeighted.graph().allRoutes(gpa, TestWeighted.adjacency_buffer_size, &.{0}, .{ .ends = &.{3} });
    defer result.deinit(gpa);
    // 0→1→3 (cost 11) and 0→2→1→3 (cost 3).
    try std.testing.expectEqual(2, result.all_routes.items.len);
}

test "allRoutes stops at the first end reached" {
    const gpa = std.testing.allocator;
    // With both 1 and 3 as ends, no route may continue past 1.
    var result = try TestWeighted.graph().allRoutes(gpa, TestWeighted.adjacency_buffer_size, &.{0}, .{ .ends = &.{ 1, 3 } });
    defer result.deinit(gpa);
    try std.testing.expectEqual(2, result.all_routes.items.len);
    for (result.all_routes.items) |route| try std.testing.expectEqual(1, route.items[0]);
}
