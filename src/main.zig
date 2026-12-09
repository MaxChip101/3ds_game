const std = @import("std");

const ctru = @import("ctru");

pub export fn main(argc: c_int, argv: [*c][*c]u8) c_int {
    _ = argc;
    _ = argv;

    ctru.gfxInitDefault();
    defer ctru.gfxExit();

    _ = ctru.consoleInit(ctru.GFX_TOP, null);
    _ = ctru.printf("3ds daw booting\n");

    while (ctru.aptMainLoop()) {
        ctru.hidScanInput();
        const kDown = ctru.hidKeysDown();
        if ((kDown & ctru.KEY_START) != 0) break;

        ctru.gfxFlushBuffers();
        ctru.gfxSwapBuffers();
        ctru.gspWaitForEvent(ctru.GSPGPU_EVENT_VBlank0, true);
    }

    return 0;
}
