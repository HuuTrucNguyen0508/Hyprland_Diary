# Real game energy on the TURZX dashboard (research)

The TURZX Studio `game-resources` card estimates Waveplates and Battery Charge from a count you type in. It never asks the game company for the real number. This page explains where the real number lives, how existing tools fetch it, and what an automatic sync would cost. It is research only. Nothing here logged in, read stored tokens, or changed an account.

Checked 2026-10-09. Current dashboard behaviour is described in `~/Documents/Code/TURZX-Studio/docs/thread-game-data.md` and `runtime/turzx_studio/games.py`. Timer anchors live in `~/.local/share/turzx-studio/game-timers.json`.

## Short answer

The launcher can show the real count because it is logged in as you. It holds an account session, and the game company's servers answer "this account has 187/240" to that session. The dashboard has no session, so all it can do is count forward from the last number you gave it.

This research did not find a public, documented API for these counts. The clients inspected call app backends with headers and signing values derived from those apps. Their source code shows a possible integration path, but no authenticated request was tested here.

| | Wuthering Waves (global) | Zenless Zone Zero (global) |
| --- | --- | --- |
| Where the real count comes from | Kuro PC launcher backend `pc-launcher-sdk-api.kurogame.net/game/queryRole` | HoYoLAB Battle Chronicle `sg-act-public-api.hoyolab.com/event/game_record_zzz/api/zzz/note` |
| Public, supported API? | No | No |
| Login | Kuro account email + password, then a reusable `autoToken` | HoYoLAB web cookies (`ltuid_v2` / `ltoken_v2`) |
| Captcha | Geetest can trigger on login (kuro.py retcode 41000) | Geetest can trigger on requests (retcodes 1034, 5003, 10035, 10041) |
| Freshness | Unknown. Server answers `1005 retrying` while it fetches, which suggests a live pull | Third-party bot reports about 2 h lag for ZZZ. Not confirmed by HoYoverse |
| Maintained client library | [Wuthery/kuro.py](https://github.com/Wuthery/kuro.py) (Python, GPL-3.0) | [seriaati/genshin.py](https://github.com/seriaati/genshin.py) (Python, MIT) |

## Wuthering Waves global

### KuroBBS is the wrong door for global accounts

Most WuWa code on GitHub calls `https://api.kurobbs.com/gamer/widget/game3/refresh`. That is the CN community app KuroBBS (库街区) and its phone widget. It returns `energyData.cur` / `energyData.total` and a refill timestamp ([Kuro-API-Collection notes](https://github.com/TomyJan/Kuro-API-Collection/blob/master/API/gamer/widget/game3/getData.md), community-documented, last updated January 2025). Login goes through `api.kurobbs.com/user/getSmsCode`, an SMS code flow ([CM-Edelweiss/WutheringWavesUID `api.py`](https://github.com/CM-Edelweiss/WutheringWavesUID/blob/HEAD/WutheringWavesUID/utils/api/api.py)).

The most active bot plugin explicitly refuses to send global accounts down this path. [Loping151/XutheringWavesUID `requests.py`](https://github.com/Loping151/XutheringWavesUID/blob/HEAD/XutheringWavesUID/utils/api/requests.py) treats role IDs at or above 2e8 as international, and its comments say a global account's credential "is a launcher auto_token, using it as a KuroBBS JWT will always fail". Global accounts go through the launcher SDK instead.

### The launcher backend is where global Waveplates come from

Two independent clients use the same chain. Both are reverse-engineered from the PC launcher. kuro.py comments that its client keys come from `kr_sdk_config.json` in the launcher.

1. `POST https://sdkapi.kurogame-service.com/sdkcom/v2/login/emailPwd.lg` with email, an obfuscated password, a device ID and an MD5 `sign`. Returns an `autoToken` and a one-time `code`. Geetest can interrupt this step ([kuro.py `auth/subclients/game.py`](https://github.com/Wuthery/kuro.py/blob/HEAD/kuro/client/components/auth/subclients/game.py), [`errors.py`](https://github.com/Wuthery/kuro.py/blob/HEAD/kuro/errors.py)).
2. Later sessions use `login/auto.lg` with the saved `autoToken`, so the password is needed once.
3. `auth/getToken.lg` turns the code into an `access_token`. `heartbeat/tokenCheck.lg` reports its remaining lifetime.
4. `user/oauth/code/generate.lg` with `scope=launcher` mints an `oauthCode`.
5. `POST https://pc-launcher-sdk-api.kurogame.net/game/queryPlayerInfo` lists roles per region (for example `"Europe"`).
6. `POST https://pc-launcher-sdk-api.kurogame.net/game/queryRole` with `oauthCode`, `playerId` and `region` returns a JSON string per region. Its `Base` object has `Energy`, `MaxEnergy`, `EnergyRecoverTime`, `StoreEnergy` (Waveplate Crystals), `MaxStoreEnergy` and `StoreEnergyRecoverTime`.

Sources for steps 3 to 6: [kuro.py `routes.py`](https://github.com/Wuthery/kuro.py/blob/HEAD/kuro/client/routes.py), [`models/game.py`](https://github.com/Wuthery/kuro.py/blob/HEAD/kuro/models/game.py) (launcher support added 2025-09-24), and [XutheringWavesUID `api_sdk.py`](https://github.com/Loping151/XutheringWavesUID/blob/HEAD/XutheringWavesUID/utils/api/api_sdk.py) (email login support added 2026-05-01, repo pushed 2026-10-07). XutheringWavesUID retries `code=1005 msg=retrying` with backoff because "the server prepares data asynchronously".

The host name and the `launcher` OAuth scope match what you saw: the official launcher shows a real count because it runs this chain. I did not find a Kuro page that documents a Waveplate panel in the launcher. Kuro's [29 Sept 2026 Steam notice](https://store.steampowered.com/news/app/3513350/view/1844751498235453) says Version 3.8 replaces Steam downloads with the Official Launcher, so Steam players will see that launcher too.

Open questions for WuWa:

- How long an `autoToken` lasts, and whether using it from a second "device" logs the launcher out. Neither library documents this.
- Whether accounts created through Steam, Google or Apple have an email password at all. Both libraries only implement email + password.
- How fresh `queryRole` is while the game is closed. The code suggests a live pull. Nobody measured it.
- Kuro's terms on third-party API use. I did not find the current text.

## Zenless Zone Zero global

There is no HoYoPlay endpoint for this that I could find. HoYoPlay is a game launcher, and I found no source saying it shows Battery Charge. The real count lives in HoYoLAB's Battle Chronicle "Real-Time Notes", the same data behind the HoYoLAB app widget.

[genshin.py](https://github.com/seriaati/genshin.py) (last commit 2026-10-05) is the reference client:

- Route: `https://sg-act-public-api.hoyolab.com/event/game_record_zzz/api/zzz` + `/note` for overseas, `api-takumi-record.mihoyo.com/...` for CN ([`routes.py`](https://github.com/seriaati/genshin.py/blob/master/genshin/client/routes.py)).
- Query: `role_id=<UID>` and `server=<prod_gf_us | prod_gf_eu | prod_gf_jp | prod_gf_sg>`, picked from the UID prefix ([`utility/uid.py`](https://github.com/seriaati/genshin.py/blob/master/genshin/utility/uid.py), [`chronicle/zzz.py`](https://github.com/seriaati/genshin.py/blob/master/genshin/client/components/chronicle/zzz.py)).
- Auth: HoYoLAB cookies plus a "DS" header, an MD5 of a salt baked into the HoYoLAB app, a timestamp and a random string ([`utility/ds.py`](https://github.com/seriaati/genshin.py/blob/master/genshin/utility/ds.py)). The README example passes `ltuid` / `ltoken`.
- Response: `energy.progress.current`, `energy.progress.max`, and `energy.restore` (seconds until full) ([`models/zzz/chronicle/notes.py`](https://github.com/seriaati/genshin.py/blob/master/genshin/models/zzz/chronicle/notes.py)).
- Real-Time Notes must be switched on for the account. When they are off, genshin.py flips the switch for you by POSTing `changeDataSwitch` (switch 3, game 8). That is an account write. A dashboard should report "disabled" and let you turn it on in HoYoLAB.
- Geetest: genshin.py treats retcodes `10035, 5003, 10041, 1034` as "captcha triggered" ([`constants.py`](https://github.com/seriaati/genshin.py/blob/master/genshin/constants.py), [`errors.py`](https://github.com/seriaati/genshin.py/blob/master/genshin/errors.py)). A headless poller cannot solve one. Clearing it means opening HoYoLAB in a browser.

Freshness is uncertain. The HoYoVista bot docs say ZZZ notes run "~2 hours delay" behind the game ([notes page](https://mintlify.wiki/ScobbleQ/HoYoVista/features/notes)), and its troubleshooting page gives other numbers for other games. HoYoverse publishes nothing on this. Treat the API value as a periodic re-anchor rather than a live meter.

## What this means for the dashboard

Neither backend's freshness was measured here. A possible design is to refresh the count from the account periodically, then keep the existing estimate running between refreshes. The current `game-timers.json` model can store a count and observation time. Its strict schema rejects additional fields, so recording a `source` would require a schema change or separate sync metadata. Regeneration timing also needs to preserve any partial interval supplied by the backend.

The costs:

- A stored long-lived credential per game, on disk, for a 1 Hz always-on service. Both are full-account sessions, not read-only keys.
- Captcha can stop either sync at any time. The card has to fall back to the manual estimate and say why.
- Private endpoints with copied app keys. Expect breakage on launcher or HoYoLAB app updates, and possible ToS exposure. I did not confirm either publisher's current terms.
- Polling should be slow. Every 15 to 30 minutes is plenty when ZZZ data may already be hours old.

## Suggested next step

The user confirmed that the Kuro launcher shows the count. The WuWa route above is implemented by existing clients for Kuro's launcher backend. This research did not capture the user's launcher traffic.

Then, before writing code, run a one-off read-only probe with the user present, using the maintained libraries. Use `kuro.py` `game_login` → `get_player_role` for WuWa and `genshin.py` `get_zzz_notes(autoauth=False)` for ZZZ, so it can't flip account settings. Record three things: whether login hits captcha, whether the WuWa number matches the in-game count, and how far the ZZZ number trails the game after spending charge. Those three measurements decide whether a sync is worth the stored credentials.

Reusing an existing launcher session is another possibility, but its storage format, lifetime and effect on the launcher were not investigated. No stored credentials were read.
