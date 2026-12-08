const std = @import("std");
const assert = std.debug.assert;

pub fn eqlTolerance(comptime T: type, a: []const T, b: []const T, tolerance: usize) ?usize {
    if (@sizeOf(T) == 0) return 0;
    if (a.len != b.len) return null;
    if (a.len == 0 or a.ptr == b.ptr) return 0;
    var deviations: usize = 0;
    for (a, b) |a_elem, b_elem| {
        if (a_elem != b_elem) deviations += 1;
        if (deviations > tolerance) return null;
    }
    return deviations;
}

pub fn indexOfAnySeries(
    comptime T: type,
    slice: []const T,
    values: []const T,
    series_len: usize,
) ?usize {
    return indexOfAnySeriesPos(T, slice, 0, values, series_len);
}

pub fn indexOfAnySeriesPos(
    comptime T: type,
    slice: []const T,
    start_index: usize,
    values: []const T,
    series_len: usize,
) ?usize {
    if (series_len > slice.len) return null;
    if (start_index > slice.len - series_len) return null;
    slice: for (start_index..slice.len - series_len + 1) |i| {
        series: for (i..i + series_len) |si| {
            for (values) |value| {
                if (slice[si] == value) continue :series;
            }
            continue :slice;
        }
        return i;
    }
    return null;
}

pub fn indexAfterAnySeries(
    comptime T: type,
    slice: []const T,
    values: []const T,
    series_len: usize,
) ?usize {
    return indexAfterAnySeriesPos(T, slice, 0, values, series_len);
}

pub fn indexAfterAnySeriesPos(
    comptime T: type,
    slice: []const T,
    start_index: usize,
    values: []const T,
    series_len: usize,
) ?usize {
    if (indexOfAnySeriesPos(T, slice, start_index, values, series_len)) |result| {
        return result + series_len;
    }
    return null;
}

pub fn countAnySeries(
    comptime T: type,
    slice: []const T,
    values: []const T,
    series_len: usize,
) usize {
    assert(series_len > 0);
    var i: usize = 0;
    var found: usize = 0;

    while (indexOfAnySeriesPos(T, slice, i, values, series_len)) |idx| {
        i = idx + series_len;
        found += 1;
    }
    return found;
}

pub fn sum(comptime T: type, slice: []const T) T {
    if (slice.len == 0) return 0;
    if (slice.len == 1) return slice[0];
    var accumulator: T = slice[0];
    for (1..slice.len) |i| {
        accumulator += slice[i];
    }
    return accumulator;
}

test "series" {
    const slice = "aab.bba..ab";
    try std.testing.expectEqual(0, indexOfAnySeries(u8, slice, "ab", 3));
    try std.testing.expectEqual(3, indexAfterAnySeries(u8, slice, "ab", 3));
    try std.testing.expectEqual(3, countAnySeries(u8, slice, "ab", 2));
    try std.testing.expectEqual(1, eqlTolerance(u8, "abc", "abd", 1));
    try std.testing.expectEqual(null, eqlTolerance(u8, "abc", "xyz", 1));
    try std.testing.expectEqual(6, sum(u8, &.{ 1, 2, 3 }));
}
