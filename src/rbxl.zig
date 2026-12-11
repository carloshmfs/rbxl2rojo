const std = @import("std");
const chunk = @import("chunk.zig");
const sstr = @import("sstr.zig");

const Chunk = chunk.Chunk;
const ChunkIter = chunk.ChunkIter;
const ChunkSignature = chunk.ChunkSignature;
const SSTRReader = sstr.SSTRReader;
const SSTRValueIter = sstr.SSTRValueIter;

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

pub const RbxlError = error {
    InvalidSignature,
    InvalidVersion,
};

pub const RbxlReader = struct {
    file_reader: *std.Io.File.Reader,
    allocator: std.mem.Allocator,

    header: Header = undefined,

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

        var chunk_it = ChunkIter.init(self.file_reader, self.allocator);
        while (try chunk_it.next()) |chunk_value| {
            defer chunk_value.deinit_raw_pl(self.allocator);

            chunk_value.dump();

            if (chunk_value.header.compressed_length != 0) {
                try handle_compressed_payload(self, &chunk_value);
            }
        }
    }

    fn handle_compressed_payload(self: *RbxlReader, chunk_value: *const Chunk) !void {
        var mutable_chunk = chunk_value.*;

        try mutable_chunk.decompress(self.allocator);
        defer mutable_chunk.deinit_decompressed_pl(self.allocator);

        if (mutable_chunk.type == ChunkSignature.SSTR) {
            try parse_sstr(self, mutable_chunk.decompressed_payload);
        }
    }

    fn parse_sstr(self: *RbxlReader, payload: []const u8) !void {
        const sstr_r = SSTRReader.init(payload);
        const sstr_it = SSTRValueIter.init(&sstr_r, self.allocator);

        while (try sstr_it.next()) |sstr_val| {
            defer sstr_val.deinit(self.allocator);
            sstr_val.dump();
        }
    }
};
