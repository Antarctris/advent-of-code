// imports
const std = @import("std");
const mem = std.mem;
const Allocator = std.mem.Allocator;

const util = @import("util");
const Result = util.Result;

// part 1
pub fn part_one(allocator: Allocator, input: []const u8) !Result {
    var line_iterator = std.mem.splitScalar(u8, input, '\n');
    var seed_iterator = std.mem.splitScalar(u8, line_iterator.next().?, ' ');

    _ = line_iterator.next();
    var maps = try parseAlmanachMaps(allocator, &line_iterator);
    defer for (0..maps.len) |index| {
        maps[index].deinit();
    };

    var seeds: std.ArrayList(u64) = .empty;
    defer seeds.deinit(allocator);
    var seed_ranges: std.ArrayList(AlmanachRange) = .empty;
    defer seed_ranges.deinit(allocator);

    _ = seed_iterator.next();
    var seed_range_start: ?u64 = null;
    while (seed_iterator.next()) |seed_str| {
        const number = try std.fmt.parseInt(u64, seed_str, 10);
        try seeds.append(allocator, number);
        if (seed_range_start) |seed| {
            try seed_ranges.append(allocator, AlmanachRange{ .start = seed, .len = number });
            seed_range_start = null;
        } else {
            seed_range_start = number;
        }
    }
    _ = line_iterator.next();

    for (maps) |map| {
        for (seeds.items, 0..) |item, index| {
            seeds.items[index] = map.translate(item);
        }
    }
    var location: u64 = std.math.maxInt(u64);
    for (seeds.items) |item| {
        location = @min(location, item);
    }

    return .number(location);
}

// part 2
pub fn part_two(allocator: Allocator, input: []const u8) !Result {
    var line_iterator = std.mem.splitScalar(u8, input, '\n');
    var seed_iterator = std.mem.splitScalar(u8, line_iterator.next().?, ' ');

    _ = line_iterator.next();
    var maps = try parseAlmanachMaps(allocator, &line_iterator);
    defer for (0..maps.len) |index| {
        maps[index].deinit();
    };

    var seeds: std.ArrayList(u64) = .empty;
    defer seeds.deinit(allocator);
    var seed_ranges: std.ArrayList(AlmanachRange) = .empty;
    defer seed_ranges.deinit(allocator);

    _ = seed_iterator.next();
    var seed_range_start: ?u64 = null;
    while (seed_iterator.next()) |seed_str| {
        const number = try std.fmt.parseInt(u64, seed_str, 10);
        try seeds.append(allocator, number);
        if (seed_range_start) |seed| {
            try seed_ranges.append(allocator, AlmanachRange{ .start = seed, .len = number });
            seed_range_start = null;
        } else {
            seed_range_start = number;
        }
    }
    _ = line_iterator.next();

    var ranges: []AlmanachRange = try allocator.dupe(AlmanachRange, seed_ranges.items);
    defer allocator.free(ranges);
    for (maps) |map| {
        const translated = try map.translateRanges(allocator, ranges);
        allocator.free(ranges);
        ranges = translated;
    }
    var location: u64 = std.math.maxInt(u64);
    for (ranges) |range| {
        location = @min(location, range.start);
    }

    return .number(location);
}

// shared

const AlmanachRange = struct {
    start: u64,
    len: u64,
};

const AlmanachMapEntry = struct {
    dest: u64,
    source: u64,
    len: u64,

    pub fn FromSlice(input: []const u8) !AlmanachMapEntry {
        var value_iterator = mem.splitScalar(u8, input, ' ');
        const dest = try std.fmt.parseInt(u64, value_iterator.next().?, 10);
        const source = try std.fmt.parseInt(u64, value_iterator.next().?, 10);
        const range = try std.fmt.parseInt(u64, value_iterator.next().?, 10);
        return .{
            .dest = dest,
            .source = source,
            .len = range,
        };
    }
};

const AlmanachMap = struct {
    allocator: Allocator,
    name: []const u8,
    entries: std.ArrayList(AlmanachMapEntry),

    pub fn init(allocator: Allocator, name: []const u8) AlmanachMap {
        return .{
            .allocator = allocator,
            .name = name,
            .entries = .empty,
        };
    }

    pub fn deinit(self: *AlmanachMap) void {
        self.entries.deinit(self.allocator);
    }

    pub fn append(self: *AlmanachMap, entry: AlmanachMapEntry) !void {
        try self.entries.append(self.allocator, entry);
    }

    pub fn translate(self: AlmanachMap, value: u64) u64 {
        for (self.entries.items) |entry| {
            if (value >= entry.source and value <= entry.source + entry.len) {
                return entry.dest + value - entry.source;
            }
        }
        return value;
    }

    pub fn translateRanges(self: AlmanachMap, allocator: Allocator, sources: []AlmanachRange) ![]AlmanachRange {
        var destination: std.ArrayList(AlmanachRange) = .empty;
        errdefer destination.deinit(allocator);
        for (sources) |source| {
            var workload: std.ArrayList(AlmanachRange) = .empty;
            defer workload.deinit(self.allocator);
            try workload.append(self.allocator, source);
            workloop: while (workload.pop()) |range| {
                for (self.entries.items) |translation| {
                    if (range.start + range.len < translation.source or translation.source + translation.len < range.start) {
                        // Complete miss, continue for-loop
                        continue;
                    }
                    if (range.start >= translation.source and range.start + range.len <= translation.source + translation.len) {
                        // Range is contained and translated
                        try destination.append(allocator, AlmanachRange{ .start = range.start + translation.dest - translation.source, .len = range.len });
                        continue :workloop;
                    }
                    if (range.start < translation.source and range.start + range.len > translation.source + translation.len) {
                        // Range contains translation and needs to be split in 3
                        try workload.append(self.allocator, AlmanachRange{ .start = range.start, .len = translation.source - range.start });
                        try destination.append(allocator, AlmanachRange{ .start = translation.dest, .len = translation.len });
                        try workload.append(self.allocator, AlmanachRange{ .start = translation.source + translation.len, .len = range.start + range.len - translation.source - translation.len });
                        continue :workloop;
                    }
                    if (range.start < translation.source and range.start + range.len > translation.source) {
                        // Start of range is not contained
                        try workload.append(self.allocator, AlmanachRange{ .start = range.start, .len = translation.source - range.start });
                        try destination.append(allocator, AlmanachRange{ .start = translation.dest, .len = range.len + range.start - translation.source });
                        continue :workloop;
                    }
                    if (range.start < translation.source + translation.len and range.start + range.len > translation.source + translation.len) {
                        try destination.append(allocator, AlmanachRange{ .start = translation.dest + range.start - translation.source, .len = translation.source + translation.len - range.start });
                        try workload.append(self.allocator, AlmanachRange{ .start = translation.source + translation.len, .len = range.start + range.len - translation.source - translation.len });
                        continue :workloop;
                    }
                }
                try destination.append(allocator, range);
            }
        }
        return destination.toOwnedSlice(allocator);
    }
};

fn parseAlmanachMaps(allocator: Allocator, line_iterator: *mem.SplitIterator(u8, .scalar)) ![7]AlmanachMap {
    var maps: [7]AlmanachMap = undefined;
    var init_index: usize = 0;
    var current: ?AlmanachMap = null;
    while (line_iterator.next()) |line| {
        if (line.len == 0) {
            if (current) |map| {
                maps[init_index] = map;
                current = null;
                init_index += 1;
            }
        } else if (!std.ascii.isDigit(line[0]) and current == null) {
            current = AlmanachMap.init(allocator, line);
        } else if (std.ascii.isDigit(line[0]) and current != null) {
            try current.?.append(try AlmanachMapEntry.FromSlice(line));
        } else {
            std.debug.print("Couldn't parse line:\n{s}\n", .{line});
            unreachable;
        }
    }
    return maps;
}

// tests ----------------------------------------------------------------------------------

test "part_1.sample_1" {
    var result = try part_one(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(35, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

test "part_2.sample_1" {
    var result = try part_two(std.testing.allocator, sample_1);
    defer result.deinit();
    switch (result) {
        .Empty => return error.SkipZigTest,
        .Number => |n| try std.testing.expectEqual(46, n),
        .String => |s| try std.testing.expectEqualStrings("", s.bytes),
    }
}

const sample_1: []const u8 =
    \\seeds: 79 14 55 13
    \\
    \\seed-to-soil map:
    \\50 98 2
    \\52 50 48
    \\
    \\soil-to-fertilizer map:
    \\0 15 37
    \\37 52 2
    \\39 0 15
    \\
    \\fertilizer-to-water map:
    \\49 53 8
    \\0 11 42
    \\42 0 7
    \\57 7 4
    \\
    \\water-to-light map:
    \\88 18 7
    \\18 25 70
    \\
    \\light-to-temperature map:
    \\45 77 23
    \\81 45 19
    \\68 64 13
    \\
    \\temperature-to-humidity map:
    \\0 69 1
    \\1 0 69
    \\
    \\humidity-to-location map:
    \\60 56 37
    \\56 93 4
    \\
;
