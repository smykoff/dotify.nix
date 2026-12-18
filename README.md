English | [Русский](README.ru.md)

# dotify.nix

Nix flake that packages [Dotify](https://dotify.fun) — a music player for seven services, playlists and lyrics.

The package repackages the official prebuilt binaries from `https://dotify.fun`: the Linux AppImage and the macOS DMGs. Building from source is not practical in the Nix sandbox because the desktop app is distributed as prebuilt Tauri bundles.

## Supported platforms

| System           | Status   | Artifact              |
|------------------|----------|-----------------------|
| `x86_64-linux`   | tested   | `Dotify.AppImage`     |
| `aarch64-darwin` | untested | `Dotify-arm64.dmg`    |

Linux builds are provided by upstream for x86_64 only. Upstream also publishes an Intel macOS DMG, but nixpkgs unstable no longer supports `x86_64-darwin`, so it is not packaged here. Windows, Android and iOS builds exist upstream but are not packaged here.

## Usage

Run without installing:

```sh
nix run github:smykoff/dotify.nix
```

Install into the user profile:

```sh
nix profile install github:smykoff/dotify.nix
```

### NixOS (flakes)

```nix
{
  inputs.dotify.url = "github:smykoff/dotify.nix";

  outputs = { nixpkgs, dotify, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      modules = [
        ({ pkgs, ... }: {
          environment.systemPackages = [
            dotify.packages.${pkgs.system}.default
          ];
        })
      ];
    };
  };
}
```

Or via the overlay:

```nix
nixpkgs.overlays = [ dotify.overlays.default ];
environment.systemPackages = [ pkgs.dotify ];
```

## Notes

- On Linux the AppImage is extracted at build time; only the `dotify` binary is installed. The wrapper provides Nix's WebKitGTK 4.1, GTK 3, GStreamer plugins and the other runtime libraries through `LD_LIBRARY_PATH` and the usual GTK/GIO environment variables instead of patching the app's own binaries.
- `GDK_BACKEND=x11` is set by default to match upstream's AppImage launcher (Tauri/Wayland workaround); override it in the environment if you want to try native Wayland.
- `WEBKIT_DISABLE_DMABUF_RENDERER=1` is set by default to avoid blank windows and GBM buffer errors with WebKitGTK on NVIDIA; override it in the environment to re-enable the DMA-BUF renderer.
- On macOS the signed `.app` is copied to `$out/Applications` without patching, and `bin/dotify` links to `Dotify.app/Contents/MacOS/dotify`.
- Dotify may download helper binaries at runtime (for example `sing-box` for its proxy integration) into the user's home directory.

### Downloaded binaries (Linux)

On NixOS these runtime-downloaded binaries need a dynamic linker compatibility layer:

```nix
programs.nix-ld.enable = true;
programs.nix-ld.libraries = with pkgs; [ stdenv.cc.cc.lib zlib openssl ];
```

## Updating

Versions and hashes live in `sources.json`. The update script reads the latest builds from `https://api.dotify.fun/version?with=builds`, verifies hashes for the unversioned download URLs and rewrites `sources.json` when anything changes:

```sh
bash scripts/update.sh
```

A scheduled GitHub Actions workflow (`.github/workflows/update.yml`) runs it daily, builds the package and commits the result.
