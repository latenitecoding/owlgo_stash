const std = @import("std");
const aoc = @import("advent_of_code");

pub fn main(init: std.process.Init) !void {
    var stdin: aoc.Scanner(64 * 1024) = undefined;
    stdin.init(init.io);

    var stdout: aoc.Printer(8 * 1024) = undefined;
    stdout.init(init.io);
    defer stdout.flush() catch {};

    var curr_color: Color = .red;
    var total_dist: u64 = 0;

    if (try stdin.nextLine()) |line| {
        for (line) |c| {
            if (Color.fromChar(c)) |next_color| {
                total_dist += Color.distBetween(curr_color, next_color);
                curr_color = next_color;
            }
        }

        try stdout.println("{}", .{total_dist});

        var counts: [6]u16 = @splat(0);
        for (line) |c| {
            if (Color.fromChar(c)) |color| {
                counts[@as(usize, @intFromEnum(color))] += 1;
            }
        }

        curr_color = .red;
        total_dist = 6 * counts[0];

        var c: usize = 5;
        while (c > 0) : (c -= 1) {
            if (counts[c] == 0) continue;

            const next_color: Color = @enumFromInt(c);

            total_dist += Color.distBetween(curr_color, next_color);
            total_dist += 6 * (counts[c] - 1);

            curr_color = next_color;
        }

        try stdout.println("{}", .{total_dist});
    }
}

const Color = enum {
    red,
    orange,
    yellow,
    green,
    blue,
    violet,

    const dist: [36]u8 = blk: {
        var color_dist: [36]u8 = undefined;

        for (0..6) |i| {
            // the row is the current color
            for (0..6) |j| {
                // the column is the target color
                color_dist[6 * i + j] = ((5 - i) + j) % 6 + 1; // r -> r is 6
            }
        }

        break :blk color_dist;
    };

    pub fn distBetween(a: Color, b: Color) u32 {
        const idx = 6 * @as(usize, @intFromEnum(a)) + @as(usize, @intFromEnum(b));
        return dist[idx];
    }

    pub fn fromChar(c: u8) ?Color {
        return switch (c) {
            'r' => .red,
            'o' => .orange,
            'y' => .yellow,
            'g' => .green,
            'b' => .blue,
            'v' => .violet,
            else => null,
        };
    }
};
