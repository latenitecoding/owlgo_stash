const std = @import("std");
const aoc = @import("advent_of_code");

pub fn main(init: std.process.Init) !void {
    var stdin: aoc.Scanner(64 * 1024) = undefined;
    stdin.init(init.io);

    var stdout: aoc.Printer(8 * 1024) = undefined;
    stdout.init(init.io);
    defer stdout.flush() catch {};

    var nums = std.AutoHashMap(u32, void).init(init.gpa);
    defer nums.deinit();

    var op_stack: std.ArrayList(Op) = .empty;
    defer op_stack.deinit(init.gpa);

    try op_stack.append(init.gpa, Op{ .append = .{ .num = 0, .res = 0 } });

    while (op_stack.pop()) |op| {
        try nums.put(op.res, {});

        try op_stack.append(init.gpa, op);

        switch (op) {
            .append => {
                try op_stack.append(init.gpa, Op{ .mult = .{ .num = 0, .res = 0 } });
            },
            .mult => |args| {
                try op_stack.append(init.gpa, Op{ .divide = .{ .num = 1, .res = args.res } });
            },
            .divide => |args| {
                try op_stack.append(init.gpa, Op{ .replace = .{ .ant = 1, .cons = 1, .res = args.res } });
            }
        }
    }
}

const Op = union(enum) {
    append: struct { num: u8, res: u32 },
    mult: struct { num: u8, res: u32 },
    divide: struct { num: u8, res: u32 },
    replace: struct { ant: u8, cons: u8, res: u32 },
    octal: struct { res: u32 },
    backspace: struct { res: u32 },
};
