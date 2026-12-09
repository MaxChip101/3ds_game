const std = @import("std");

pub fn build(b: *std.Build) void {
    const io = b.graph.io;
    const target = b.standardTargetOptions(.{
        .default_target = .{
            .os_tag = .@"3ds",
            .cpu_arch = .arm,
            .cpu_model = .{ .explicit = &std.Target.arm.cpu.mpcore },
            .abi = .eabihf,
        },
    });
    const optimize = b.standardOptimizeOption(.{});

    const dkp: std.Build.LazyPath = blk: {
        const path = b.graph.environ_map.get("DEVKITPRO") orelse "/opt/devkitpro";
        break :blk .{ .cwd_relative = path };
    };

    const arm_root = dkp.path(b, "devkitARM/arm-none-eabi");
    const ctru_root = dkp.path(b, "libctru");

    const gcc_ver_path = resolveGccMultilibDir(b, io, dkp);

    const newlib_inc = arm_root.path(b, "include");
    const newlib_lib = arm_root.path(b, "lib/armv6k/fpu");
    const ctru_inc = ctru_root.path(b, "include");
    const ctru_lib = ctru_root.path(b, "lib");

    const libc_a = newlib_lib.path(b, "libc.a");

    const libctru_mod = blk: {
        const translate_c = b.addTranslateC(.{
            .root_source_file = b.path("src/c/ctru_impl.h"),
            .target = target,
            .optimize = optimize,
            .link_libc = false,
        });
        translate_c.defineCMacro("__3DS__", null);
        translate_c.defineCMacro("ARM11", null);
        translate_c.addSystemIncludePath(newlib_inc);
        translate_c.addSystemIncludePath(ctru_inc);
        break :blk translate_c.createModule();
    };

    const exe = b.addExecutable(.{
        .name = "3ds_game",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .link_libc = false,
            .imports = &.{
                .{ .name = "ctru", .module = libctru_mod },
            },
        }),
        .linkage = .static,
    });

    exe.root_module.addSystemIncludePath(ctru_inc);
    exe.root_module.addSystemIncludePath(newlib_inc);

    exe.root_module.addLibraryPath(ctru_lib);
    exe.root_module.addLibraryPath(newlib_lib);
    exe.root_module.addLibraryPath(arm_root.path(b, "lib"));
    exe.root_module.addLibraryPath(gcc_ver_path);

    const static: std.Build.Module.LinkSystemLibraryOptions = .{
        .preferred_link_mode = .static,
        .use_pkg_config = .no,
    };

    exe.root_module.linkSystemLibrary("ctru", static);
    exe.root_module.linkSystemLibrary("m", static);
    exe.root_module.linkSystemLibrary("sysbase", static);
    exe.root_module.linkSystemLibrary("gcc", static);

    exe.root_module.addObjectFile(gcc_ver_path.path(b, "crti.o"));
    exe.root_module.addObjectFile(libc_a);
    exe.root_module.addObjectFile(arm_root.path(b, "lib/armv6k/fpu/3dsx_crt0.o"));
    exe.root_module.addObjectFile(gcc_ver_path.path(b, "crtn.o"));
    exe.setLinkerScript(b.path("3dsx.ld"));

    const install_exe = b.addInstallArtifact(exe, .{
        .dest_dir = .{ .override = .{ .custom = "../bin" } },
    });
    b.getInstallStep().dependOn(&install_exe.step);

    const to_3dsx = b.addSystemCommand(&.{"3dsxtool"});
    to_3dsx.addArtifactArg(exe);
    const out_3dsx = to_3dsx.addOutputFileArg("ds_daw.3dsx");

    const install_3dsx = b.addInstallFile(out_3dsx, "../bin/ds_daw.3dsx");
    b.getInstallStep().dependOn(&install_3dsx.step);

    const run_cmd = b.addSystemCommand(&.{"azahar"});
    run_cmd.addFileArg(out_3dsx);
    run_cmd.step.dependOn(&install_3dsx.step);

    const run_step = b.step("run", "Run binary in Azahar");
    run_step.dependOn(&run_cmd.step);
}

fn resolveGccMultilibDir(b: *std.Build, io: std.Io, dkp: std.Build.LazyPath) std.Build.LazyPath {
    const gcc_base = dkp.path(b, "devkitARM/lib/gcc/arm-none-eabi");
    const base_abs = gcc_base.getPath(b);

    var dir = std.Io.Dir.openDirAbsolute(io, base_abs, .{ .iterate = true }) catch {
        return gcc_base.path(b, "15.1.0/armv6k/fpu");
    };
    defer dir.close(io);

    var best_name: ?[]const u8 = null;
    var it = dir.iterate();
    while (it.next(io) catch null) |entry| {
        if (entry.kind == .directory or entry.kind == .sym_link) {
            // Pick lexicographically highest version string so newer toolchains win over older ones.
            if (best_name == null or std.mem.order(u8, entry.name, best_name.?) == .gt) {
                best_name = b.dupe(entry.name);
            }
        }
    }

    const ver = best_name orelse "15.1.0";
    return gcc_base.path(b, b.pathJoin(&.{ ver, "armv6k/fpu" }));
}
