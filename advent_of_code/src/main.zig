const std = @import("std");
const aoc = @import("advent_of_code");

pub fn main(init: std.process.Init) !void {
    var stdin: aoc.Scanner(64 * 1024) = undefined;
    stdin.init(init.io);

    var stdout: aoc.Printer(8 * 1024) = undefined;
    stdout.init(init.io);
    defer stdout.flush() catch {};

    var min_instructions: usize = 0;
    var scratch: [64 * 1024]u8 = undefined;

    // guaranteed that the total input is under 64KiB
    var buffer: [64 * 1024]u8 = undefined;
    var bytes: usize = 0;

    while (try stdin.nextLine()) |line| {
        if (bytes + line.len > buffer.len) return error.InputTooLarge;

        @memcpy(buffer[bytes .. bytes+line.len], line);
        bytes += line.len;

        min_instructions += minPeriod(line, scratch[0..line.len]);
    }

    try stdout.println("{}", .{min_instructions});

    min_instructions = minPeriod(buffer[0..bytes], scratch[0..bytes]);

    try stdout.println("{}", .{min_instructions});
}

fn matchAndFill(prefix: []u8, window: []const u8) bool {
    if (prefix.len < window.len) return false;

    for (window, 0..) |char, i| {
        if (char == '?') continue;
        if (prefix[i] == '?') prefix[i] = char;
        if (prefix[i] != char) return false;
    }

    return true;
}

fn minPeriod(str: []const u8, scratch: []u8) usize {
    for (1 .. str.len+1) |window_size| {
        const mut_prefix = scratch[0 .. window_size];
        @memcpy(mut_prefix, str[0..window_size]);

        var start = window_size;

        while (start < str.len) : (start += window_size) {
            const stop = @min(start + window_size, str.len);
            if (!matchAndFill(mut_prefix, str[start..stop])) break;
        } else return window_size;
    }

    return 0;
}
