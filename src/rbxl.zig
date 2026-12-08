const std = @import("std");
const zstd = @import("zstd");

const rbxl_signature = [_]u8 {
    '<', 'r', 'o', 'b', 'l', 'o', 'x', '!',
    0x89, 0xFF,
    0x0D, 0x0A,
    0x1A,
    0x0A
};

const end_chunk_payload = [_]u8 {
    '<', '/', 'r', 'o', 'b', 'l', 'o', 'x', '>',
};

const ChunkSignature = enum {
    META,
    SSTR,
    INST,
    PROP,
    PRNT,
    END,
};

pub const Header = struct {
    class_count: u32,
    instance_count: u32,
    reserved: [8]u8,
};

pub const RbxlError = error {
    InvalidSignature,
    InvalidVersion,
    UnknownChunkSignature,
    UnknownChunkCompression,
};

pub const Chunk = struct {
    type: ChunkSignature,

    header: struct {
        signature: [4]u8,
        compressed_length: u32,
        uncompressed_length: u32,
        reserved: [4]u8,
    },

    payload: []u8,
    decompressed_payload: []u8 = undefined,

    fn sig_to_str(signature: ChunkSignature) []const u8 {
        return switch (signature) {
            ChunkSignature.META => "Metadata",
            ChunkSignature.SSTR => "SharedStrings",
            ChunkSignature.INST => "Istances",
            ChunkSignature.PROP => "Properties",
            ChunkSignature.PRNT => "Parent",
            ChunkSignature.END => "End",
        };
    }

    fn hexdump_payload(self: *const Chunk) void {
        for (self.payload, 0..) |byte, i| {
            std.debug.print("0x{X:02} ", .{ byte });

            if (i % 16 == 0) {
                std.debug.print("\n", .{});
            }
        }
        std.debug.print("\n", .{});
    }

    pub fn decompress(self: *Chunk, allocator: std.mem.Allocator) !void {
        const zstd_signature = [_]u8 { 0x28, 0xB5, 0x2F, 0xFD, };
        if (! std.mem.eql(u8, self.payload[0..4], &zstd_signature)) {
            return RbxlError.UnknownChunkCompression;
        }

        std.debug.print("[INFO] decompressing chunk {s}\n", .{ sig_to_str(self.type) });
        self.decompressed_payload = try zstd.decompress(allocator, self.payload);
        std.debug.print("[INFO] decompressed {d} bytes for chunk {s}\n", .{ self.decompressed_payload.len, sig_to_str(self.type) });
    }

    pub fn deinit_raw_pl(self: *const Chunk, allocator: std.mem.Allocator) void {
        allocator.free(self.payload);
    }

    pub fn deinit_decompressed_pl(self: *Chunk, allocator: std.mem.Allocator) void {
        allocator.free(self.decompressed_payload);
    }

    pub fn dump(self: *const Chunk) void {
        std.debug.print("[INFO] CHUNK TYPE: {s} - size: compressed_length: {d} bytes - uncompressed_length: {d} bytes\n", .{
            sig_to_str(self.type),
            self.header.compressed_length,
            self.header.uncompressed_length,
        });
    }
};

pub const ChunkIter = struct {
    file_reader: *std.Io.File.Reader,
    allocator: std.mem.Allocator,

    fn get_type(signature: [4]u8) !ChunkSignature {
        const meta_sig = [_]u8 { 0x4D, 0x45, 0x54, 0x41, };
        const ssr_sig = [_]u8 { 0x53, 0x53, 0x54, 0x52, };
        const inst_sig = [_]u8 { 0x49, 0x4E, 0x53, 0x54, };
        const prop_sig = [_]u8 { 0x50, 0x52, 0x4F, 0x50, };
        const prnt_sig = [_]u8 { 0x50, 0x52, 0x4E, 0x54, };
        const end_sig = [_]u8 { 0x45, 0x4E, 0x44, 0x00, };

        if (std.mem.eql(u8, &signature, &meta_sig)) {
            return ChunkSignature.META;
        } else if (std.mem.eql(u8, &signature, &ssr_sig)) {
            return ChunkSignature.SSTR;
        } else if (std.mem.eql(u8, &signature, &inst_sig)) {
            return ChunkSignature.INST;
        } else if (std.mem.eql(u8, &signature, &prop_sig)) {
            return ChunkSignature.PROP;
        } else if (std.mem.eql(u8, &signature, &prnt_sig)) {
            return ChunkSignature.PRNT;
        } else if (std.mem.eql(u8, &signature, &end_sig)) {
            return ChunkSignature.END;
        } else {
           return RbxlError.UnknownChunkSignature;
        }
    }

    pub fn init(file_reader: *std.Io.File.Reader, allocator: std.mem.Allocator) ChunkIter {
        return .{
            .file_reader = file_reader,
            .allocator = allocator,
        };
    }

    pub fn next(self: *ChunkIter) !?Chunk {
        const header_size = 16;
        const header_buf = try self.file_reader.interface.readAlloc(self.allocator, header_size);
        defer self.allocator.free(header_buf);

        const signature = header_buf.ptr[0..4].*;
        const chunk_type = try get_type(signature);

        const compressed_length = std.mem.readInt(u32, header_buf[4..8], .little);
        const uncompressed_length = std.mem.readInt(u32, header_buf[8..12], .little);

        const payload_length = if (compressed_length == 0) uncompressed_length else compressed_length;
        const payload_buf = try self.file_reader.interface.readAlloc(self.allocator, payload_length);

        return .{
            .type = chunk_type,
            .header = .{
                .signature = signature,
                .compressed_length = compressed_length,
                .uncompressed_length = uncompressed_length,
                .reserved = header_buf[12..16].*,
            },
            .payload = payload_buf,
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
        while (try chunk_it.next()) |chunk| {
            defer chunk.deinit_raw_pl(self.allocator);

            chunk.dump();

            if (chunk.header.compressed_length != 0) {
                var decompressed_chunk = chunk;

                try decompressed_chunk.decompress(self.allocator);
                defer decompressed_chunk.deinit_decompressed_pl(self.allocator);
            }

            if (chunk.type == ChunkSignature.END) {
                break;
            }
        }
    }
};
