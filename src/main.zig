const std = @import("std");
const builtin = @import("builtin");

const Header = struct {
    class_count: u32,
    instance_count: u32,
    reserved: [8]u8,
};

const Chunk = struct {
    signature: [4]u8,
    compressed_length: u32,
    uncompressed_length: u32,
    reserved: [4]u8,
    // payload: []u8,
};

const rbxl_signature = [_]u8 {
    '<', 'r', 'o', 'b', 'l', 'o', 'x', '!',
    0x89, 0xFF,
    0x0D, 0x0A,
    0x1A,
    0x0A
};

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

    var rbxl_buf: [4096]u8 = undefined;
    var rbxl_reader = file.reader(io, &rbxl_buf);

    const signature_buf = try rbxl_reader.interface.readAlloc(std.heap.page_allocator, rbxl_signature.len);
    defer std.heap.page_allocator.free(signature_buf);

    if (! std.mem.eql(u8, &rbxl_signature, signature_buf)) {
        std.debug.print("[ERROR] Invalid signature from the file {s}\n", .{filepath});
        std.process.exit(1);
        return;
    }

    std.debug.print("[INFO] rbxl found and valid ", .{});
    for (signature_buf) |byte| {
        std.debug.print("0x{X:02} ", .{byte});
    }
    std.debug.print("\n", .{});

    const version_buf = try rbxl_reader.interface.readAlloc(std.heap.page_allocator, 2);
    defer std.heap.page_allocator.free(version_buf);

    const version: u16 = std.mem.readInt(u16, @ptrCast(version_buf.ptr), .little);

    const allowed_version: u16 = 0;
    if (version != allowed_version) {
      std.debug.print("[ERROR] Invalid version: {X}\n", .{version});
      std.process.exit(1);
    }
    std.debug.print("[INFO] Version: {X}\n", .{version});

    const header_buf = try rbxl_reader.interface.readAlloc(std.heap.page_allocator, @sizeOf(Header));
    defer std.heap.page_allocator.free(header_buf);

    const header = Header {
        .class_count = std.mem.readInt(u32, header_buf.ptr[0..4], .little),
        .instance_count = std.mem.readInt(u32, header_buf.ptr[4..8], .little),
        .reserved = header_buf.ptr[8..16].*,
    };

    std.debug.print("[INFO] class_count: {d} - instance_count: {d}\n", .{ header.class_count, header.instance_count });

    const chunk_buf = try rbxl_reader.interface.readAlloc(std.heap.page_allocator, @sizeOf(Chunk));
    defer std.heap.page_allocator.free(chunk_buf);

    const chunk = Chunk {
        .signature = chunk_buf.ptr[0..4].*,
        .compressed_length = std.mem.readInt(u32, chunk_buf[4..8], .little),
        .uncompressed_length = std.mem.readInt(u32, chunk_buf[8..12], .little),
        .reserved = chunk_buf[12..16].*,
    };

    std.debug.print("[INFO] First chunk signature: ", .{});
    for (chunk.signature) |byte| {
        std.debug.print("0x{X:02} ", .{ byte });
    }
    std.debug.print("\n", .{});
    std.debug.print("[INFO] First chunk size: compressed_length {d} bytes - uncompressed_length {d} bytes\n", .{ chunk.compressed_length, chunk.uncompressed_length });
}
