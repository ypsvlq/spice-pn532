const std = @import("std");
const c = @import("c");

pub fn main(init: std.process.Init.Minimal) !void {
    const args = try init.args.toSlice(std.heap.c_allocator);
    if (args.len < 4 or args.len > 6) {
        std.log.err("usage: {s} <ip> <port> <password> [device] [device2]", .{args[0]});
        return;
    }
    const address = try std.Io.net.IpAddress.parseIp4(std.mem.sliceTo(args[1], 0), try std.fmt.parseUnsigned(u16, std.mem.sliceTo(args[2], 0), 10));
    const password = std.mem.sliceTo(args[3], 0);

    var threaded: std.Io.Threaded = .init_single_threaded;
    const io = threaded.io();

    var nfc: ?*c.nfc_context = undefined;
    c.nfc_init(&nfc);
    if (nfc == null) return error.Unexpected;
    defer c.nfc_exit(nfc);

    const device = c.nfc_open(nfc, if (args.len >= 5) args[4] else null) orelse return error.DeviceNotFound;
    defer c.nfc_close(device);
    if (c.nfc_initiator_init(device) < 0) return error.Unexpected;

    const device2 = if (args.len >= 6) c.nfc_open(nfc, args[5]) orelse return error.DeviceNotFound else null;
    if (device2 != null and c.nfc_initiator_init(device2) < 0) return error.Unexpected;

    while (true) {
        var target: c.nfc_target = undefined;
        if (c.nfc_initiator_list_passive_targets(device, .{ .nmt = c.NMT_FELICA, .nbr = c.NBR_212 }, &target, 1) > 0) {
            try cardInsert(io, address, password, 0, target);
        }
        if (device2 != null and c.nfc_initiator_list_passive_targets(device2, .{ .nmt = c.NMT_FELICA, .nbr = c.NBR_212 }, &target, 1) > 0) {
            try cardInsert(io, address, password, 1, target);
        }
        io.sleep(.fromMilliseconds(250), .awake) catch {};
    }
}

fn cardInsert(io: std.Io, address: std.Io.net.IpAddress, password: []const u8, index: u8, target: c.nfc_target) !void {
    if (address.connect(io, .{ .mode = .stream })) |stream| {
        const json =
            "{\"id\":1,\"module\":\"card\",\"function\":\"insert\",\"params\":[" ++
            .{'0' + index} ++
            ",\"" ++
            std.fmt.bytesToHex(target.nti.nfi.abtId, .lower) ++
            "\"]}";

        var request = json[0 .. json.len + 1].*; // array including null terminator
        if (password.len > 0) {
            var rc4: Rc4 = .init(password);
            rc4.xor(&request);
        }

        var writer = stream.writer(io, &.{});
        try writer.interface.writeAll(&request);
    } else |err| {
        std.log.err("{s}", .{@errorName(err)});
    }
}

const Rc4 = struct {
    s: [256]u8,
    i: u8 = 0,
    j: u8 = 0,

    fn init(key: []const u8) Rc4 {
        var self: Rc4 = .{ .s = undefined };
        for (&self.s, 0..) |*p, i| p.* = @intCast(i);

        var j: u8 = 0;
        for (&self.s, 0..) |*p, i| {
            j +%= p.* +% key[i % key.len];
            std.mem.swap(u8, p, &self.s[j]);
        }

        return self;
    }

    fn xor(self: *Rc4, data: []u8) void {
        for (data) |*p| {
            self.i +%= 1;
            self.j +%= self.s[self.i];
            std.mem.swap(u8, &self.s[self.i], &self.s[self.j]);
            p.* ^= self.s[self.s[self.i] +% self.s[self.j]];
        }
    }
};
