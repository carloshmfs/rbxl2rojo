const std = @import("std");

pub const StrVal = struct {
    len: u32, 
    bytes: []u8,
};

pub const SSRValue = struct {
    hash: u8[16],
    value: StrVal,
};

pub const SSRPayload = struct {
    version: i32,
    length: u32,
    strings: []SSRValue = undefined,

    pub fn mount_from_raw_pl(payload: []u8) SSRPayload {
        const length = std.mem.readInt(u32, payload[4..8], .little);

        var strings: []SSRValue = undefined;
        // todo...
        for (0..length) |i| {
            const str = StrVal {
                
            };

            strings[i] = .{
                .hash = hash,
                .value = str,
            };
        }

        return .{
            .version = std.mem.readInt(i32, payload[0..4], .little),
            .length = length,
        };
    }
};
