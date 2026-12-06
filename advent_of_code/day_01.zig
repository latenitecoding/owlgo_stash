const std = @import("std");
const aoc = @import("advent_of_code");

pub fn main(init: std.process.Init) !void {
    var stdin: aoc.Scanner(64 * 1024) = undefined;
    stdin.init(init.io);

    var stdout: aoc.Printer(8 * 1024) = undefined;
    stdout.init(init.io);
    defer stdout.flush() catch {};

    var map: std.AutoHashMap(u16, u16) = .init(init.gpa);
    defer map.deinit();

    while (try stdin.next(u16)) |num| {
        const gop = try map.getOrPut(num);
        gop.value_ptr.* = if (gop.found_existing) gop.value_ptr.* + 1 else 1;
    }

    var things: std.ArrayList(Thing) = .empty;
    defer things.deinit(init.gpa);

    var map_it = map.iterator();
    while (map_it.next()) |entry| {
        try things.append(init.gpa, .{ .id = entry.key_ptr.*, .count = entry.value_ptr.* });
    }

    if (things.items.len < 3) return error.NotEnoughThings;

    std.mem.sort(Thing, things.items, {}, Thing.moreFrequent);

    const best_prod: u32 = prod3(things.items[0..3]);
    const worst_prod: u32 = prod3(things.items[things.items.len - 3 ..][0..3]);

    try stdout.println("Prod(Best) = {}", .{best_prod});
    try stdout.println("Prod(Worst)= {}", .{worst_prod});
}

const Thing = struct {
    id: u16,
    count: u16,

    fn moreFrequent(_: void, a: Thing, b: Thing) bool {
        return a.count > b.count;
    }
};

fn prod3(things: *const [3]Thing) u32 {
    var p: u32 = 1;
    for (things) |t| p *= t.id; // ids are 3 digits, so 999^3 < 2^32
    return p;
}
