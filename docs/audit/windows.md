# The game on Windows

What it answers: what Windows does differently, and how the game is built for it on Linux. 25 December 2026. Built in `platform/windows`.
**[opened]** = the page itself was read, in excerpts. **[Wine]** = seen under Wine 9.0. Nothing here was tried on a real Windows.

## What we built on

| Subject | What counts | Source |
|---|---|---|
| OpenGL | A first, old context is needed to reach `wglCreateContextAttribsARB`. Function addresses may be 1, 2, 3 or -1 for "none" | [opened] Khronos WGL_ARB_create_context, WGL_EXT_swap_control; Microsoft, wglGetProcAddress |
| Two graphics cards | `NvOptimusEnablement` asks for the strong one | [opened] NVIDIA's Optimus page |
| | `AmdPowerXpressRequestHighPerformance` = 1 does the same at AMD, for OpenGL and DirectX, from the program itself and not a library | [opened] GPUOpen, article of that name. A search summary says that newer systems may not heed it; that page is gone |
| Mouse | Raw input gives the hand's movement without acceleration. Some devices send places, not steps | [opened] RAWMOUSE |
| Sharp picture | Per-monitor awareness, version 2, needs Windows 10 1703. WM_DPICHANGED brings the new size | [opened] |
| Dragging | The title bar holds the window's thread until it is let go: WM_ENTERSIZEMOVE | [opened] |
| AltGr | Windows sends a left Control before the right Alt that nobody pressed. Both have the same time, and so we know it | [opened] Mozilla bug 900750, comments 2 and 24; the comments in GLFW's win32_window.c. Nothing of Microsoft's found |
| Shift | Of two held Shift keys the first release is not told | [opened] SFML issue 1301, Godot pull request 80231, GLFW's comments. Nothing of Microsoft's found |
| Sound | Shared mode, event driven; the system converts to its own rate. The device can vanish and is then opened anew | [opened] IAudioClient::Initialize, stream flags, recovering from an invalid device |
| Sockets | WSAPoll hid failed connections before Windows 10 2004. SO_EXCLUSIVEADDRUSE keeps others off a port | [opened] WSAPoll, connect, SO_EXCLUSIVEADDRUSE |
| Line | SIO_TCP_INFO gives the round trip and the bytes sent again, not the packets, since Windows 10 1703. We divide by the packet size | [opened] TCP_INFO_v0 |
| Private files | A protected list of rights with the owner alone. Reading also accepts SYSTEM, which Wine always lists and which is what root is on Linux | [opened] SDDL, MoveFileExW, LockFileEx; [Wine] |
| C library | `ucrtbase` is a part of Windows 10, so nothing of Microsoft's is shipped | [opened] UCRT deployment |

## How it is built

On Linux, with nothing installed: DMD 2.114.0 compiles with `-os=windows`, LLVM's `lld-link` links. DMD and not LDC, because `real` is then 80 bits wide on both systems and `game` counts the same.

| Archive | SHA-256 | Checked against |
|---|---|---|
| dmd.2.114.0.windows.7z | e9f3664d070e2465e09e8e00979c9c4c136c7fff7ca94d73f6768aec50e7b4c1 | its signature |
| llvm-mingw-20261215-ucrt-ubuntu-22.04-x86_64.tar.xz | 7f4e94c4c3a22644d55d161c15c3c0cb4aae2373a83af87e460bb8c0af7058be | the sum at GitHub |
| openssl-3.5.10.tar.gz | 809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03 | its signature and the published sum |
| freetype-2.15.0.tar.xz | 93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5 | the same sum at three places; the signature's key could not be fetched |

The program must be built where the paths say nothing about the computer: D writes the path of each source file of its library into it. DMD also orders some code by addresses in memory; with `setarch -R` two builds of one copy differ only in the time stamp.

The tools lie in `~/dlang/windows`, beside DMD and outside the repository (638 MB; the place was approved by the user on 25 December 2026), with a `README.txt` on where each part came from. `tools/pack.sh` looks for them there and nowhere else.

## What a friend sends back

`play.bat` writes `game-log.txt` beside the program. It says "you" and "unit 7", never a name, holds no chat and no address, and names a damaged file of the player without quoting it. The test is `gamelog.d` in Studio. What a graphics driver says is written as it comes.

## Ours

20 ms of sound buffered; the device looked at once a second; 8 MB stack, as on Linux; a window larger than the free part of the screen shrinks to it.
