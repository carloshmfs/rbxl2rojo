const std = @import("std");

pub const StrVal = struct {
    len: u32, 
    bytes: []const u8,
};

pub const SSTRValue = struct {
    hash: *const [16]u8,
    value: StrVal,

    pub fn deinit(self: *const SSTRValue, allocator: std.mem.Allocator) void {
        allocator.free(self.value.bytes);
    }

    pub fn dump(self: *const SSTRValue) void {
        std.debug.print("{d}\n", .{ self.value.len });
    }
};

pub const SSTRReader = struct {
    payload: []const u8,

    version: ?i32 = null,
    length: ?u32 = null,

    cursor: usize = @sizeOf(i32) + @sizeOf(u32),

    pub fn init(payload: []const u8) SSTRReader {
        return .{
            .payload = payload,
        };
    }

    pub fn read(self: *const SSTRReader, offset: usize, size: usize) []const u8 {
        return self.payload[self.cursor + offset..][0..size];
    }

    pub fn get_version(self: *SSTRReader) i32 {
        if (self.version) |version| {
            return version;
        }

        self.version = std.mem.readInt(i32, self.payload[0..4], .little);

        return self.version;
    }

    pub fn get_length(self: *SSTRReader) u32 {
        if (self.length) |length| {
            return length;
        }

        self.length = std.mem.readInt(u32, self.payload[4..8], .little);

        return self.length;
    }
};

pub const SSTRValueIter = struct {
    sstr_r: *const SSTRReader,
    allocator: std.mem.Allocator,

    pub fn init(sstr_r: *const SSTRReader, allocator: std.mem.Allocator) SSTRValueIter {
        return .{
            .sstr_r = sstr_r,
            .allocator = allocator,
        };
    }

    pub fn next(self: *const SSTRValueIter) !?SSTRValue {
        // const hash: *const [16]u8 = self.sstr_r.payload[self.sstr_r.cursor..][0..16];
        // const str_val_len = std.mem.readInt(u32, self.sstr_r.payload[8..][16..20], .little);

        // const str_buf: []const u8 = try self.allocator.alloc(u8, str_val_len);
        // std.debug.print("buf size: {d}   str len: {d}\n", .{ str_buf.len, str_val_len });
        // std.debug.print("length: {d} version: {d}\n", .{ self.sstr_r.get_length(), self.sstr_r.get_version() });
        // std.process.exit(1);
        // str_buf = self.sstr_r.read(20, str_val_len);

        // str.* = .{
        //     .hash = hash,
        //     .value = .{
        //         .len = str_val_len,
        //         // .bytes = std.mem.readInt(u32, self.raw_pl[cursor..][20..str_val_len], .little), 
        //         .bytes = self.raw_pl[cursor..][20..str_val_len], 
        //     },
        // };

        // self.sstr_r.cursor += 20 + str_val_len;

        return .{
            .hash = undefined,
            .value = .{
                .len = undefined,
                .bytes = undefined,
            },
        };
    }
};
