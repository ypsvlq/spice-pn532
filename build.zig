const std = @import("std");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const libnfc = b.dependency("libnfc", .{});

    const translate_c = b.addTranslateC(.{
        .root_source_file = b.addWriteFiles().add("cimport.c", "#include <nfc/nfc.h>"),
        .target = target,
        .optimize = optimize,
    });
    translate_c.addIncludePath(libnfc.path("include"));

    const module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .single_threaded = true,
        .imports = &.{
            .{ .name = "c", .module = translate_c.createModule() },
        },
    });
    module.addCSourceFiles(.{
        .root = libnfc.path("libnfc"),
        .files = &.{
            "nfc.c",
            "nfc-device.c",
            "nfc-internal.c",
            "iso14443-subr.c",
            "mirror-subr.c",
            "target-subr.c",
            "chips/pn53x.c",
        },
    });
    module.addCSourceFile(.{ .file = b.path("src/libnfc/libnfc/drivers/pn532_uart.c") });
    module.addIncludePath(libnfc.path("include"));
    module.addIncludePath(libnfc.path("libnfc"));
    module.addIncludePath(libnfc.path("libnfc/buses"));
    module.addCMacro("PACKAGE_VERSION", "\"1.8.0\"");
    module.addCMacro("DRIVER_PN532_UART_ENABLED", "");
    if (target.result.os.tag == .windows) {
        module.addCSourceFile(.{ .file = b.path("src/libnfc/contrib/win32/libnfc/buses/uart.c") });
        module.addIncludePath(libnfc.path("."));
        module.addIncludePath(libnfc.path("contrib/win32"));
        module.addCMacro("_WINDLL", "");
    } else {
        module.addCSourceFile(.{ .file = libnfc.path("libnfc/buses/uart.c") });
    }

    const exe = b.addExecutable(.{ .name = "pn532", .root_module = module });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);
}
