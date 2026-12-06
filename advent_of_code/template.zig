const std = @import("std");
const aoc = @import("advent_of_code");

pub fn main(init: std.process.Init) !void {
    var stdin: aoc.Scanner(64 * 1024) = undefined;
    stdin.init(init.io);

    var stdout: aoc.Printer(8 * 1024) = undefined;
    stdout.init(init.io);
    defer stdout.flush() catch {};

    while (try stdin.next(u32)) |n| {
        try stdout.println("{}", .{n});
    }
}
