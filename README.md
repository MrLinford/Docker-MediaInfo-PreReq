# Docker MediaInfo PreReq

Installs the CLI prerequisites (`mediainfo` and `mkvpropedit` from `mkvtoolnix`) inside the [LinuxServer.io Emby Docker container](https://github.com/linuxserver/docker-emby) for the Emby **MediaInfo** plugin.

## Requirements & Notes

- **Supported image:** `lscr.io/linuxserver/emby` only (the official `emby/embyserver` container does not include `apt` or `bash`).
- **Architectures:** `amd64` and `arm64`. On Ubuntu `amd64`, the script uses the upstream MKVToolNix repository matching the container's OS codename (`VERSION_CODENAME`). On `arm64`, it uses Ubuntu's `universe` packages.
- **Line endings:** If downloading or editing on Windows, ensure `MediaInfo-PreReq.sh` uses **LF** line endings.
- **Re-runs & updates:** Changes made inside a container are wiped when the image is updated or recreated. See **Automatic Persistence** below to avoid re-running manually.
- **`biftool` (optional):** Emby Server 4.8+ natively handles tone-mapped HDR-to-SDR thumbnail generation, so `biftool` is skipped by default. Pass `--with-biftool` on `amd64` if you specifically need it.
- **MKVToolNix versions:** Older plugin builds rejected MKVToolNix versions above v70 (note: v71.0/v71.1 had a file-corruption bug). Ensure your plugin build supports modern MKVToolNix releases.

## Option 1: Manual Run

1. Place `MediaInfo-PreReq.sh` in your Emby `appdata` folder (mapped to `/config` inside the container).
2. Open a terminal on your Docker host (e.g., unRAID) and run:

   ```bash
   docker exec -it <container-name> bash
   bash /config/MediaInfo-PreReq.sh
   ```

   *(Replace `<container-name>` with your container name, e.g., `emby`.)*

## Option 2: Automatic Persistence (`custom-cont-init.d`)

Mount the script read-only into `/custom-cont-init.d/` (with `chmod +x MediaInfo-PreReq.sh` on the host) so it runs automatically whenever the container is recreated. It skips reinstallation if the tools are already present.

```yaml
volumes:
  - /path/to/MediaInfo-PreReq.sh:/custom-cont-init.d/10-mediainfo-prereq.sh:ro
```

## Option 3: No Script Required (`universal-package-install` Mod)

If Ubuntu's `universe` versions of `mediainfo` and `mkvtoolnix` meet your needs, you can skip this script altogether:

```yaml
environment:
  - DOCKER_MODS=linuxserver/mods:universal-package-install
  - INSTALL_PACKAGES=mediainfo|mkvtoolnix
```

## Emby Plugin Paths

| Tool | Path |
| :--- | :--- |
| MediaInfo CLI | `/usr/bin/mediainfo` |
| MKVPropEdit | `/usr/bin/mkvpropedit` |
| BifTool *(only with `--with-biftool`)* | `/usr/local/bin/biftool` |
