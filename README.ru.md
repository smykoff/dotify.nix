[English](README.md) | Русский

# dotify.nix

Nix flake с пакетом [Dotify](https://dotify.fun) — музыкальный плеер для семи сервисов, плейлистов и текстов песен.

Пакет перепаковывает официальные готовые сборки с `https://dotify.fun`: Linux AppImage и macOS DMG. Сборка из исходников в песочнице Nix нецелесообразна: десктопное приложение распространяется как готовые Tauri-сборки.

## Поддерживаемые платформы

| Система          | Статус       | Артефакт              |
|------------------|--------------|-----------------------|
| `x86_64-linux`   | проверено    | `Dotify.AppImage`     |
| `aarch64-darwin` | не проверено | `Dotify-arm64.dmg`    |

Linux-сборки у upstream есть только под x86_64. Intel-сборка DMG тоже публикуется upstream, но nixpkgs unstable больше не поддерживает `x86_64-darwin`, поэтому здесь она не упаковывается. Сборки для Windows, Android и iOS тоже существуют, но не упаковываются.

## Использование

Запуск без установки:

```sh
nix run github:smykoff/dotify.nix
```

Установка в профиль пользователя:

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

Или через оверлей:

```nix
nixpkgs.overlays = [ dotify.overlays.default ];
environment.systemPackages = [ pkgs.dotify ];
```

## Примечания

- В Linux AppImage распаковывается на этапе сборки; устанавливается только бинарник `dotify`. Обёртка передаёт через `LD_LIBRARY_PATH` и стандартные переменные GTK/GIO библиотеки Nix: WebKitGTK 4.1, GTK 3, плагины GStreamer и остальные зависимости, не патча бинарники самой программы.
- По умолчанию задаётся `GDK_BACKEND=x11`, как в официальном AppImage-лаунчере (обходной путь для Tauri/Wayland); при желании можно переопределить через окружение и попробовать нативный Wayland.
- По умолчанию задаётся `WEBKIT_DISABLE_DMABUF_RENDERER=1`, чтобы избежать белого окна и ошибок GBM-буферов WebKitGTK на NVIDIA; через окружение можно вернуть DMA-BUF-рендерер.
- В macOS подписанный `.app` копируется в `$out/Applications` без патчинга, а `bin/dotify` ссылается на `Dotify.app/Contents/MacOS/dotify`.
- Dotify может докачивать вспомогательные бинарники в рантайме (например, `sing-box` для прокси-интеграции) в домашний каталог пользователя.

### Скачиваемые бинарники (Linux)

В NixOS для таких бинарников нужен слой совместимости динамического загрузчика:

```nix
programs.nix-ld.enable = true;
programs.nix-ld.libraries = with pkgs; [ stdenv.cc.cc.lib zlib openssl ];
```

## Обновление

Версии и хеши хранятся в `sources.json`. Скрипт обновления получает последние сборки с `https://api.dotify.fun/version?with=builds`, проверяет хеши для URL без версии в пути и перезаписывает `sources.json`, если что-то изменилось:

```sh
bash scripts/update.sh
```

Workflow GitHub Actions (`.github/workflows/update.yml`) запускает его раз в сутки, собирает пакет и коммитит результат.
