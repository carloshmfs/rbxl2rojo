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

    std.debug.print("Hello World.\n", .{});
    std.debug.print("filepath: {s}\n", .{filepath});
}
