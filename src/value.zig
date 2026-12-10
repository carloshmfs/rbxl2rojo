const std = @import("std");

pub const StrVal = struct {
    len: u32, 
    bytes: []const u8,
};

pub const SSRValue = struct {
    hash: *const [16]u8,
    value: StrVal,
};

pub const SSRPayload = struct {
    version: i32,
    length: u32,
    strings: []SSRValue = undefined,

    pub fn denit(self: *SSRPayload, allocator: std.mem.Allocator) void {
        allocator.free(self.strings);
    }
};

pub const SSRPayloadIter = struct {
    allocator: std.mem.Allocator,
    raw_pl: []const u8,

    pub fn init(raw_pl: []const u8, allocator: std.mem.Allocator) SSRPayloadIter {
        return .{
            .allocator = allocator,
            .raw_pl = raw_pl,
        };
    }

    pub fn next(self: *const SSRPayloadIter) !?SSRPayload {
        // todo: check minimum payload size
        const version = std.mem.readInt(i32, self.raw_pl[0..4], .little);
        const length = std.mem.readInt(u32, self.raw_pl[4..8], .little);

        const strings: []SSRValue = try self.allocator.alloc(SSRValue, length);

        var cursor: usize = 8; // offset after the version and length
        for (strings) |*str| {
            const hash: *const [16]u8 = self.raw_pl[cursor..][0..16];
            const str_val_len = std.mem.readInt(u32, self.raw_pl[cursor..][16..20], .little);

            str.* = .{
                .hash = hash,
                .value = .{
                    .len = str_val_len,
                    // .bytes = std.mem.readInt(u32, self.raw_pl[cursor..][20..str_val_len], .little), 
                    .bytes = self.raw_pl[cursor..][20..str_val_len], 
                },
            };

            cursor += 20 + str.value.len;
        }

        return .{
            .version = version,
            .length = length,
            .strings = strings,
        };
    }
};
