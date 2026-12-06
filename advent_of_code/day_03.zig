const std = @import("std");
const aoc = @import("advent_of_code");

pub fn main(init: std.process.Init) !void {
    var stdin: aoc.Scanner(64 * 1024) = undefined;
    stdin.init(init.io);

    var stdout: aoc.Printer(8 * 1024) = undefined;
    stdout.init(init.io);
    defer stdout.flush() catch {};

    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(init.gpa);

    // it is guaranteed that all lines are same length
    // but the grid shape can be a rectangle
    while (try stdin.nextLine()) |line| {
        try lines.append(init.gpa, line);
    }

    var squares_count: u32 = 0;

    for (lines.items, 0..) |line, i| {
        for (line, 0..) |char, j| {
            if (char != '#') continue;

            for (j+1 .. line.len) |k| {
                const side_len = k - j; // side length

                if (i + side_len >= lines.items.len) break;

                if (checkSquare(lines, i, j, k)) squares_count += 1;

                for (i+1 .. lines.items.len) |l| {
                    if (l + side_len >= lines.items.len) break;

                    if (checkDiamond(lines, i, j, k, l)) squares_count += 1;
                }
            }
        }
    }

    try stdout.println("{}", .{squares_count});
}

fn checkSquare(lines: std.ArrayList([]const u8), i: usize, j: usize, k: usize) bool {
    const side_len = k - j;

    if (i + side_len >= lines.items.len) return false;
    if (lines.items[i][j] != '#') return false;
    if (lines.items[i][k] != '#') return false;
    if (lines.items[i + side_len][j] != '#') return false;
    if (lines.items[i + side_len][k] != '#') return false;

    return true;
}

fn checkDiamond(lines: std.ArrayList([]const u8), i: usize, j: usize, k: usize, l: usize) bool {
    const side_len = k - j;
    const rot_deg = l - i;

    if (l + side_len >= lines.items.len) return false;
    if (rot_deg > j) return false;
    if (lines.items[i][j] != '#') return false;
    if (lines.items[l][k] != '#') return false;
    if (lines.items[l + side_len][k - rot_deg] != '#') return false;
    if (lines.items[i + side_len][j - rot_deg] != '#') return false;

    return true;
}
