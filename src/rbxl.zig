const std = @import("std");
const chunk = @import("chunk.zig");
const value_types = @import("value.zig");

const Chunk = chunk.Chunk;
const ChunkIter = chunk.ChunkIter;
const ChunkSignature = chunk.ChunkSignature;
const SSRPayload = value_types.SSRPayload;
const SSRPayloadIter = value_types.SSRPayloadIter;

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
        while (try chunk_it.next()) |value| {
            defer value.deinit_raw_pl(self.allocator);

            value.dump();

            if (value.header.compressed_length != 0) {
                var decompressed_value = value;

                try decompressed_value.decompress(self.allocator);
                defer decompressed_value.deinit_decompressed_pl(self.allocator);

                if (decompressed_value.type == ChunkSignature.SSTR) {
                    const sstr_it = SSRPayloadIter.init(decompressed_value.decompressed_payload, self.allocator);
                    while (try sstr_it.next()) |sstr_value| {
                        defer sstr_value.deinit(self.allocator);
                    }
                }
            }

            if (value.type == ChunkSignature.END) {
                break;
            }
        }
    }
};
