//! Shared helpers for Advent of Code solutions.
//!
//! Imported by each day's solution as:
//!
//!     const aoc = @import("advent_of_code");
//!
//! Run `zig build test` after changing anything here; the tests below call
//! every helper, so API changes are caught even if no solution uses them yet.
const std = @import("std");
const Io = std.Io;

/// Buffered writer for stdout.
///
/// Output is held in an internal buffer of `buffer_len` bytes and written out
/// when the buffer fills or `flush` is called. Call `flush` before exiting
/// (e.g. `defer stdout.flush() catch {};`) or buffered output is lost.
///
/// The writer points into the struct's own buffer, so initialize it in place
/// and never copy or move it afterwards:
///
///     var stdout: Printer(8 * 1024) = undefined;
///     stdout.init(init.io);
///     defer stdout.flush() catch {};
pub fn Printer(comptime buffer_len: usize) type {
    return struct {
        buffer: [buffer_len]u8,
        writer: Io.File.Writer,
        /// When true, `print` and `println` flush after every call. Useful
        /// for debugging output that must appear even if the program crashes.
        /// Defaults to false.
        auto_flush: bool,

        /// Initializes the printer in place. Must be called on the variable's
        /// final location; the struct must not be copied or moved afterwards.
        pub fn init(self: *@This(), io: Io) void {
            self.writer = .init(.stdout(), io, &self.buffer);
            self.auto_flush = false;
        }

        /// Writes all buffered output to stdout.
        pub fn flush(self: *@This()) !void {
            try self.writer.interface.flush();
        }

        /// Formats `args` according to `fmt` (see `std.Io.Writer.print`).
        pub fn print(self: *@This(), comptime fmt: []const u8, args: anytype) !void {
            try self.writer.interface.print(fmt, args);

            if (self.auto_flush) try self.flush();
        }

        /// Like `print`, followed by a newline.
        pub fn println(self: *@This(), comptime fmt: []const u8, args: anytype) !void {
            try self.writer.interface.print(fmt ++ "\n", args);

            if (self.auto_flush) try self.flush();
        }
    };
}

/// Line-based tokenizing reader for stdin.
///
/// Input is read one line at a time; tokens are separated by any run of
/// spaces, tabs, or carriage returns, and blank lines are skipped by `next`.
/// CRLF line endings and a missing final newline are handled.
///
/// `buffer_len` limits line length: a line plus its "\n" must fit, so the
/// longest line is `buffer_len - 1` bytes. Longer lines return
/// `error.StreamTooLong`.
///
/// End of input is reported as `null`, never as an error, so every `!?`
/// function returns errors only for real failures (bad tokens, I/O errors).
/// Once end of input is reached, every later call returns `null`.
///
/// Returned strings (`nextLine`, and tokens read as `[]const u8`) point into
/// the internal buffer and are invalidated by the next read. Copy them if
/// they need to outlive that.
///
/// The reader points into the struct's own buffer, so initialize it in place
/// and never copy or move it afterwards:
///
///     var stdin: Scanner(64 * 1024) = undefined;
///     stdin.init(init.io);
///     while (try stdin.next(u32)) |n| { ... }
pub fn Scanner(comptime buffer_len: usize) type {
    return struct {
        buffer: [buffer_len]u8,
        reader: Io.File.Reader,
        /// Unread tokens of the current line.
        tokens: std.mem.TokenIterator(u8, .any),
        /// Set once end of input is reached so later reads return `null`
        /// without asking the OS again.
        eof: bool,

        const delimiters = " \t\r";

        /// Initializes the scanner in place. Must be called on the variable's
        /// final location; the struct must not be copied or moved afterwards.
        pub fn init(self: *@This(), io: Io) void {
            self.reader = .init(.stdin(), io, &self.buffer);
            self.tokens = std.mem.tokenizeAny(u8, "", delimiters);
            self.eof = false;
        }

        /// Reads the next raw line without its trailing "\n" or "\r\n".
        /// Returns `null` at end of input. Does not touch `tokens`.
        fn loadLine(self: *@This()) !?[]const u8 {
            if (self.eof) return null;

            const line = try self.reader.interface.takeDelimiter('\n') orelse {
                self.eof = true;
                return null;
            };

            return std.mem.trimEnd(u8, line, "\r");
        }

        /// Converts a token to `T`. Supported types:
        /// - any integer type (base 10; `error.Overflow` if it does not fit)
        /// - any float type
        /// - `bool` ("true" or "false", otherwise `error.InvalidBool`)
        /// - any enum, by field name (otherwise `error.InvalidEnum`)
        /// - `[]const u8`, returned as-is
        /// Any other type is a compile error.
        fn parse(comptime T: type, token: []const u8) !T {
            if (T == []const u8) return token;

            return switch (@typeInfo(T)) {
                .int => std.fmt.parseInt(T, token, 10),
                .float => std.fmt.parseFloat(T, token),
                .bool => if (std.mem.eql(u8, token, "true"))
                    true
                else if (std.mem.eql(u8, token, "false"))
                    false
                else
                    error.InvalidBool,
                .@"enum" => std.meta.stringToEnum(T, token) orelse error.InvalidEnum,
                else => @compileError("Scanner.parse: unsupported type " ++ @typeName(T)),
            };
        }

        /// Returns the next token parsed as `T`, moving to following lines as
        /// needed and skipping blank lines. Returns `null` at end of input.
        /// See `parse` for supported types.
        pub fn next(self: *@This(), comptime T: type) !?T {
            while (true) {
                if (self.tokens.next()) |token| return try parse(T, token);
                const line = try self.loadLine() orelse return null;
                self.tokens = std.mem.tokenizeAny(u8, line, delimiters);
            }
        }

        /// Returns the rest of the current line if `next` left unread tokens
        /// on it, otherwise the next whole line (which may be empty).
        /// The trailing "\n" or "\r\n" is removed; spaces and tabs are not
        /// trimmed. Returns `null` at end of input. The slice is invalidated
        /// by the next read.
        pub fn nextLine(self: *@This()) !?[]const u8 {
            const rest = self.tokens.rest();
            self.tokens = std.mem.tokenizeAny(u8, "", delimiters);

            if (rest.len > 0) return rest;

            return self.loadLine();
        }

        /// Like `nextListPos` with `start = 0`: parses the next line into
        /// `list` from the beginning.
        pub fn nextList(self: *@This(), comptime T: type, list: []T) !?[]T {
            return self.nextListPos(T, list, 0);
        }

        /// Parses every token of the next line (see `nextLine`) as `T` and
        /// stores them in `list` beginning at index `start`. Returns the
        /// newly written items, `list[start..start + count]`; a blank line
        /// returns an empty slice. Returns `null` at end of input.
        ///
        /// To combine several lines into one buffer, pass the running total
        /// as `start` and add the length of each returned slice to it.
        ///
        /// Returns `error.ListTooSmall` if `start > list.len` (nothing is
        /// read), or if the line has more items than fit in `list[start..]`.
        /// In the second case the line is consumed and `list[start..]` may be
        /// partly overwritten.
        pub fn nextListPos(self: *@This(), comptime T: type, list: []T, start: usize) !?[]T {
            if (start > list.len) return error.ListTooSmall;

            const line = try self.nextLine() orelse return null;
            var it = std.mem.tokenizeAny(u8, line, delimiters);

            var i: usize = start;
            while (it.next()) |token| : (i += 1) {
                if (i == list.len) return error.ListTooSmall;
                list[i] = try parse(T, token);
            }

            return list[start..i];
        }

        /// Parses every token of the next line (see `nextLine`) as `T` and
        /// appends them to `list`, keeping its existing items. Returns the
        /// newly appended items; a blank line returns an empty slice. Returns
        /// `null` at end of input.
        ///
        /// The returned slice points into `list.items` and is invalidated by
        /// the next append to `list`; read `list.items` to keep the data.
        /// If a token fails to parse, the items appended before it remain.
        pub fn nextListAlloc(
            self: *@This(),
            gpa: std.mem.Allocator,
            comptime T: type,
            list: *std.ArrayList(T),
        ) !?[]T {
            const line = try self.nextLine() orelse return null;
            var it = std.mem.tokenizeAny(u8, line, delimiters);

            const old_len = list.items.len;

            while (it.next()) |token| try list.append(gpa, try parse(T, token));

            return list.items[old_len..];
        }
    };
}

//==============================================================================
// TESTS
//==============================================================================

// The test runner uses the process's stdin and stdout to talk to `zig build`,
// so these tests swap the reader/writer interface for fixed in-memory buffers
// after `init`. Only the interface is used by the helpers, so this exercises
// the same code paths as real stdin/stdout.

const testing = std.testing;

fn testScanner(s: anytype, input: []const u8) void {
    s.init(testing.io);
    s.reader.interface = .fixed(input);
}

test "Printer: print, println, flush" {
    var out_buf: [64]u8 = undefined;
    var p: Printer(64) = undefined;
    p.init(testing.io);
    p.writer.interface = .fixed(&out_buf);

    try p.print("{}-{s}", .{ 1, "a" });
    try p.println(" {}", .{true});
    try p.flush();
    try testing.expectEqualStrings("1-a true\n", p.writer.interface.buffered());
}

test "Scanner.next: whitespace, blank lines, CRLF, no final newline" {
    var s: Scanner(64) = undefined;
    testScanner(&s, "\n1  2\r\n\t3 \n\n4");

    for ([_]u32{ 1, 2, 3, 4 }) |want| try testing.expectEqual(want, (try s.next(u32)).?);
    try testing.expectEqual(null, try s.next(u32));
    try testing.expectEqual(null, try s.next(u32)); // end of input is sticky
}

test "Scanner.next: supported types" {
    const Dir = enum { up, down };
    var s: Scanner(64) = undefined;
    testScanner(&s, "255 -5 1.5 true false down abc");

    try testing.expectEqual(@as(u8, 255), (try s.next(u8)).?);
    try testing.expectEqual(@as(i7, -5), (try s.next(i7)).?);
    try testing.expectEqual(@as(f64, 1.5), (try s.next(f64)).?);
    try testing.expectEqual(true, (try s.next(bool)).?);
    try testing.expectEqual(false, (try s.next(bool)).?);
    try testing.expectEqual(Dir.down, (try s.next(Dir)).?);
    try testing.expectEqualStrings("abc", (try s.next([]const u8)).?);
}

test "Scanner.next: parse errors" {
    const Dir = enum { up, down };
    var s: Scanner(64) = undefined;
    testScanner(&s, "256 x yes north");

    try testing.expectError(error.Overflow, s.next(u8));
    try testing.expectError(error.InvalidCharacter, s.next(u8));
    try testing.expectError(error.InvalidBool, s.next(bool));
    try testing.expectError(error.InvalidEnum, s.next(Dir));
}

test "Scanner.nextLine: rest of line, whole lines, end of input" {
    var s: Scanner(64) = undefined;
    testScanner(&s, "1 a  b \n\nc d\r\n");

    try testing.expectEqual(@as(u32, 1), (try s.next(u32)).?);
    try testing.expectEqualStrings("a  b ", (try s.nextLine()).?);
    try testing.expectEqualStrings("", (try s.nextLine()).?);
    try testing.expectEqualStrings("c d", (try s.nextLine()).?);
    try testing.expectEqual(null, try s.nextLine());
}

test "Scanner.nextList and nextListPos" {
    var s: Scanner(64) = undefined;
    testScanner(&s, "1 2\n3\n\n4 5\n6 7 8 9\n");

    var buf: [4]i32 = undefined;
    try testing.expectEqualSlices(i32, &.{ 1, 2 }, (try s.nextList(i32, &buf)).?);

    var n: usize = 0;
    n += (try s.nextListPos(i32, &buf, n)).?.len; // "3"
    n += (try s.nextListPos(i32, &buf, n)).?.len; // blank line
    n += (try s.nextListPos(i32, &buf, n)).?.len; // "4 5"
    try testing.expectEqualSlices(i32, &.{ 3, 4, 5 }, buf[0..n]);

    try testing.expectError(error.ListTooSmall, s.nextListPos(i32, &buf, 5));
    try testing.expectError(error.ListTooSmall, s.nextListPos(i32, &buf, n)); // "6 7 8 9"
    try testing.expectEqual(null, try s.nextList(i32, &buf));
    try testing.expectEqual(null, try s.nextListPos(i32, &buf, buf.len)); // full buffer at end
}

test "Scanner.nextListAlloc" {
    var s: Scanner(64) = undefined;
    testScanner(&s, "1 2\n\n3\n");

    var list: std.ArrayList(i32) = .empty;
    defer list.deinit(testing.allocator);

    try testing.expectEqualSlices(i32, &.{ 1, 2 }, (try s.nextListAlloc(testing.allocator, i32, &list)).?);
    try testing.expectEqualSlices(i32, &.{}, (try s.nextListAlloc(testing.allocator, i32, &list)).?);
    try testing.expectEqualSlices(i32, &.{3}, (try s.nextListAlloc(testing.allocator, i32, &list)).?);
    try testing.expectEqualSlices(i32, &.{ 1, 2, 3 }, list.items);
    try testing.expectEqual(null, try s.nextListAlloc(testing.allocator, i32, &list));
}
