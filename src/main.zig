const std = @import("std");
const builtin = @import("builtin");
const rbxl = @import("rbxl.zig");

const RbxlReader = rbxl.RbxlReader;
const RbxlError = rbxl.RbxlError;

fn display_help() void {
    const help_msg =
        \\Usage
        \\  bxl2rojo [path to .rbxl file]
        \\
    ;
    std.debug.print(help_msg, .{});
}

pub fn main(init: std.process.Init) !void {
    var args_it = if (comptime builtin.os.tag == .windows)
        try init.minimal.args.iterateAllocator(std.heap.page_allocator)
    else
        init.minimal.args.iterate();
    _ = args_it.next();

    const filepath = args_it.next() orelse {
        std.debug.print("[ERROR] no arguments provided.\n", .{});
        display_help();
        std.process.exit(1);
        return;
    };

    std.debug.print("[INFO] Attempting to open {s}\n", .{filepath});
    const io = std.Io.Threaded.global_single_threaded.io();
    const file = std.Io.Dir.cwd().openFile(io, filepath, .{ .mode = .read_only }) catch |err| {
        std.debug.print("[ERROR] Could not open file {s}\n", .{filepath});
        return err;
    };
    defer file.close(io);

    var rbxl_file_buf: [4096]u8 = undefined;
    var rbxl_file_reader = file.reader(io, &rbxl_file_buf);

    var rbxl_reader = RbxlReader.init(&rbxl_file_reader, std.heap.page_allocator);
    defer rbxl_reader.deinit();

    rbxl_reader.parse() catch |err| {
        switch (err) {
            error.InvalidSignature => {
                std.debug.print("[ERROR] Invalid signature from the file {s}\n", .{ filepath });
            },
            error.InvalidVersion => {
                std.debug.print("[ERROR] Invalid version\n", .{});
            },
            error.UnknownChunkSignature => {
                std.debug.print("[ERROR] Unknown chunk signature found\n", .{});
            },
            else => {
                std.debug.print("[ERROR] Unknown error occurred\n", .{});
            },
        }

        std.process.exit(1);
        return err;
    };
}
