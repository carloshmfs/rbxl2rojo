const std = @import("std");

const rbxl_signature = [_]u8 {
    '<', 'r', 'o', 'b', 'l', 'o', 'x', '!',
    0x89, 0xFF,
    0x0D, 0x0A,
    0x1A,
    0x0A
};

pub const Header = struct {
    class_count: u32,
    instance_count: u32,
    reserved: [8]u8,
};

pub const Chunk = struct {
    signature: [4]u8,
    compressed_length: u32,
    uncompressed_length: u32,
    reserved: [4]u8,
    // payload: []u8,
};

pub const RbxlError = error {
    InvalidSignature,
    InvalidVersion,
};

pub const ChunkIterator = struct {
    file_reader: *std.Io.File.Reader,
    allocator: std.mem.Allocator,

    pub fn init(file_reader: *std.Io.File.Reader, allocator: std.mem.Allocator) ChunkIterator {
        return .{
            .file_reader = file_reader,
            .allocator = allocator,
        };
    }

    pub fn next(self: *ChunkIterator) !Chunk {
        _ = self;
        return .{
            .uncompressed_length = undefined,
            .compressed_length = undefined,
            .signature = undefined,
            .reserved = undefined,
        };
    }
};

pub const RbxlReader = struct {
    file_reader: *std.Io.File.Reader,
    allocator: std.mem.Allocator,

    header: Header = undefined,
    first_chunk: Chunk = undefined,

    fn validate_signature(self: *RbxlReader) !void {
        const signature_buf = try self.file_reader.interface.readAlloc(self.allocator, rbxl_signature.len);
        defer self.allocator.free(signature_buf);

        if (! std.mem.eql(u8, &rbxl_signature, signature_buf)) {
            return RbxlError.InvalidSignature;
        }

        std.debug.print("[INFO] rbxl found and valid ", .{});
        for (signature_buf) |byte| {
            std.debug.print("0x{X:02} ", .{ byte });
        }
        std.debug.print("\n", .{});
    }

    fn read_header(self: *RbxlReader) !Header {
        const header_buf = try self.file_reader.interface.readAlloc(self.allocator, @sizeOf(Header));
        defer self.allocator.free(header_buf);

        return .{
            .class_count = std.mem.readInt(u32, header_buf.ptr[0..4], .little),
            .instance_count = std.mem.readInt(u32, header_buf.ptr[4..8], .little),
            .reserved = header_buf.ptr[8..16].*,
        };
    }

    // fn read_first_chunk(self: *RbxlReader) !Chunk {
    //     const chunk_buf = try self.file_reader.interface.readAlloc(self.allocator, @sizeOf(Chunk));
    //     defer self.allocator.free(chunk_buf);
    //
    //     return .{
    //         .signature = chunk_buf.ptr[0..4].*,
    //         .compressed_length = std.mem.readInt(u32, chunk_buf[4..8], .little),
    //         .uncompressed_length = std.mem.readInt(u32, chunk_buf[8..12], .little),
    //         .reserved = chunk_buf[12..16].*,
    //     };
    // }

    pub fn init(file_reader: *std.Io.File.Reader, allocator: std.mem.Allocator) RbxlReader {
        return .{
            .file_reader = file_reader,
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *RbxlReader) void {
        _ = self;
    }

    pub fn parse(self: *RbxlReader) !void {
        try validate_signature(self);
        
        const version_buf = try self.file_reader.interface.readAlloc(self.allocator, 2);
        defer self.allocator.free(version_buf);

        const version: u16 = std.mem.readInt(u16, @ptrCast(version_buf.ptr), .little);

        const allowed_version: u16 = 0;
        if (version != allowed_version) {
            return RbxlError.InvalidVersion;
        }

        self.header = try read_header(self);
        std.debug.print("[INFO] class_count: {d} - instance_count: {d}\n", .{
            self.header.class_count,
            self.header.instance_count,
        });

        var chunk_it = ChunkIterator.init(self.file_reader, self.allocator);
        while (chunk_it.next()) |chunk| {
            _ = chunk;
        }

        // self.first_chunk = try read_first_chunk(self);
        //
        // std.debug.print("[INFO] First chunk signature: ", .{});
        // for (self.first_chunk.signature) |byte| {
        //     std.debug.print("0x{X:02} ", .{ byte });
        // }
        // std.debug.print("\n", .{});
        // std.debug.print("[INFO] First chunk size: compressed_length {d} bytes - uncompressed_length {d} bytes\n", .{
        //     self.first_chunk.compressed_length,
        //     self.first_chunk.uncompressed_length
        // });
    }
};
