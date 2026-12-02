const std = @import("std");

fn display_help() void {
    const help_msg =
        \\Usage
        \\  bxl2rojo [path to .rbxl file]
        \\
    ;
    std.debug.print(help_msg, .{});
}

pub fn main(init: std.process.Init) !void {
    var args_it = init.minimal.args.iterate();
    _ = args_it.next();

    const filepath = args_it.next() orelse {
        std.debug.print("ERROR: no arguments provided.\n", .{});
        display_help();
        std.process.exit(1);
        return;
    };

    const io = std.Io.Threaded.global_single_threaded.io();
    const file = std.Io.Dir.cwd().openFile(io, filepath, .{ .mode = .read_only }) catch |err| {
        std.debug.print("ERROR: could not open file {s}\n", .{filepath});
        return err;
    };
    defer file.close(io);

    std.debug.print("Hello World.\n", .{});
    std.debug.print("filepath: {s}\n", .{filepath});
}
