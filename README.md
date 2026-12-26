# Simple TV Guide (Roku Sideloaded Channel)

A high-contrast, elderly-friendly **Roku BrightScript + SceneGraph** channel that puts a giant fixed-number TV channel guide directly on the Roku TV screen (navigated with the regular Roku remote arrows + **OK**).

## Why a LAN bridge is needed on Roku OS 12+

On Roku OS 12+, in-app BrightScript requests to the TV's own ECP port (`localhost:8060` or the TV's own IP on `:8060`) are blocked with HTTP `403`.

When you press **OK** on a channel, **Simple TV Guide** either:
1. **Tunes via your LAN bridge** (such as [`roku-simple-remote`](https://github.com/ThomasRizzo/roku-simple-remote)): sends `POST http://<bridge-ip>:8080/api/tune/<number>` from a background SceneGraph `Task` node, and the bridge sends the ECP command to the TV (`:8060/launch/tvinput.dtv?...` or `/launch/<appId>`).
2. **Plays a direct stream natively** if the channel entry in `config/channels.json` includes a `streamUrl` (e.g. an HLS `.m3u8` URL) using the built-in SceneGraph `Video` node. Press **Back** to return to the guide.

## 1. Enable Developer Mode on your Roku TV

Using the Roku remote:

1. Press **Home** 3x, **Up** 2x, **Right**, **Left**, **Right**, **Left**, **Right**.
2. Enable the installer, accept the SDK agreement, and set a developer password (remember it for `ROKU_PASS`).
3. Note the TV's IP address shown on screen (for `ROKU_IP`).
4. Recommended: enable **Fast TV Start** under **Settings → System → Power** so the TV stays reachable on Wi-Fi while off.

## 2. Configure channels & bridge URL

Edit `config/channels.json`:

```json
{
  "bridgeUrl": "http://192.168.1.50:8080",
  "channels": [
    {
      "number": "52",
      "name": "PBS",
      "subtitle": "Live TV - Public Television (2.1)"
    },
    {
      "number": "100",
      "name": "Direct Stream Example",
      "subtitle": "Optional standalone HLS stream",
      "streamUrl": "https://example.com/live/stream.m3u8"
    }
  ]
}
```

- Set `bridgeUrl` to the LAN machine running `roku-simple-remote` (`python3 server.py --roku-ip <tv-ip>`).
- Press **`*`** (**Options**) on the Roku remote at any time inside the app to view the configured `bridgeUrl` or reload `config/channels.json`.

## 3. Build & sideload over Wi-Fi

```bash
# Build dist/roku-simple-guide.zip (auto-generates PNG assets if missing)
bash scripts/package.sh

# Build and sideload to your Roku TV over Wi-Fi
ROKU_IP=192.168.1.42 ROKU_PASS=yourdevpass bash scripts/deploy.sh
```

## 4. Keep it installed automatically (cron watchdog)

Locally sideloaded channels do not have a 120-day expiration, but a factory reset or major firmware update can clear them. `scripts/ensure-installed.sh` checks `GET http://<ROKU_IP>:8060/query/apps` for `id="dev"` and **only re-uploads if missing**, so it will not interrupt TV viewing when already installed.

Example crontab entry (runs daily at 4:15 AM):

```cron
15 4 * * * ROKU_IP=192.168.1.42 ROKU_PASS=yourdevpass bash /path/to/roku-simple-guide/scripts/ensure-installed.sh >> /tmp/roku-guide-watchdog.log 2>&1
```

## Validation

```bash
python3 tests/validate_package.py
```
