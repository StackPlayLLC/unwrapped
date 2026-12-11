# Unwrapped — notes for Claude

A one-page 3D multiplayer Christmas room for the owner's Discord server. Players sign in with Discord, make a blocky character, walk around a log cabin in third person (keyboard + mouse, and touch controls on phones), see each other live, chat, emote, push and stack on each other, ride the toy train, decorate a shared tree, and (coming next) leave gifts that unlock on gift night. The site is reused every year.

The owner is not a programmer. Explain things in plain words, keep replies short, and talk through design before building anything big (they often say "don't start yet").

## Stack and hosting
- Everything is in **`index.html`**: three.js r128 (cdnjs), GLTFLoader from three@0.128.0 (jsdelivr), supabase-js 2.45.4 UMD (jsdelivr). No build step.
- Hosted on **GitHub Pages** from `main`, repo root: https://stackplayllc.github.io/unwrapped/ . A push takes about 70 s to go live, and Pages caches for about 10 min (Ctrl+F5).
- Bump the **version label** in the help panel (`Version: decorate N`) on every visible change so the owner can confirm they have the new build.
- Commits are authored as `StackPlayLLC <StackPlayLLC@users.noreply.github.com>`.

## Supabase
- Project URL `https://hcghzalbdsodpzxsktai.supabase.co`. The publishable key in the code is meant to be public. Never ask for or commit the secret / service_role key or the Discord Client Secret (that one lives only in Supabase).
- Discord OAuth. Site URL and redirect: `https://stackplayllc.github.io/unwrapped/`.
- `supabase/setup.sql` has already been run. Tables: profiles, admins, ornaments (room, season, owner, kind, data jsonb), gifts, gift_contents (readable only by sender, or by recipient after `unlock_at(season)`), stocking_notes. Functions: is_admin, unlock_at, handle_new_user, open_gift. The owner is in `admins`.
- Realtime channel `room:main`: presence plus broadcast events `st` (state), `chat`, `push`, `ball`. Also postgres_changes on `ornaments`. Remote players use snapshot interpolation (SEND_MS 150, INTERP_MS 320).

## Dates and rules
- Gifts unlock **Dec 23 at 7:00 PM Eastern**, and only the recipient can open theirs. Some people already shipped real gifts, so a gift can be a "real gift" card with a note.
- The tree is up from **Thanksgiving to Jan 20**, then goes away. The room opens Thanksgiving with a bare tree that people decorate. There's no decoration limit.
- Tree topper is chosen by vote (star, angel, bow, snowflake, candy cane). Most votes wins, star until anyone votes.
- Music is a synced shuffle radio: everyone hears the same song at the same moment, worked out from the clock (`RADIO_EPOCH`). Space or M pauses it.

## Sound levels (owner tuned these, don't raise them)
Fire 0.003 + 0.007·closeness, footsteps 0.015 (others 0.012·v), train whistle v·0.14 and follows the engine, "ho ho" 0.5.

## Assets and licenses
- Kenney packs (CC0): Holiday Kit, Furniture Kit, Blocky Characters, in `assets/`. Skin textures need RepeatWrapping, flipY false, NearestFilter, unlit. Blink textures come from `tools/make_blink_textures.py`.
- `music/` holds copyrighted songs as placeholders, and `sfx/` came from the owner. Both must be replaced or confirmed before the site is sold. See `CREDITS.md`.
- `assets/logo.png` and `assets/favicon.png` come from the owner's logo. The bow looks like stock art, so confirm its license before selling.
- Only use CC0 or CC BY assets, never NC or ND, because the owner may sell this later: $50 a year unlimited, $25 a year for up to 10 people, a 1-person admin demo, TikTok ads.

## Testing
- Open `https://stackplayllc.github.io/unwrapped/#preview`. You don't sign in and nothing is saved. It exposes `window.__dbg` (scene, camera, P, T, doEmote, interact, deco, enterDecorate, decoClick, ornaments, setTopper, canvas).
- When testing in a browser on the owner's PC, mute audio first (stub `HTMLMediaElement.prototype.play`) and close the tab when you're done. A leftover tab once made it sound like the music was overlapping.
- To check syntax, pull the last `<script>` out to a file and run `node --check`.

## Decorations, in code terms
- Decorate Mode is a free camera around the tree (A/D to orbit, W/S for height, scroll or pinch to zoom). Items: bauble, bell, star, candy cane, snowflake, gingerbread, quote tag (60 characters), ribbon and light strands (click points, Enter to finish). Right-click or 🗑️ removes your own; admins can remove anyone's.
- `TREE_PROF` is the tree's measured outline every 0.2 units of height. `branchR()` uses it to keep ornaments and strands outside the branches. **If the tree model changes, measure it again.**
- Toppers get a glow halo, a point light and twinkling sparkles (`addMagic`, `animateTopper`).

## Next up
1. **New tree (agreed approach):** build it in code from 8–10 drooping, jagged low-poly branch tiers in a few greens, with lighter tips and a light dusting of snow. Keep it the same height and spot (top at `treeTop` 10.4), re-measure `TREE_PROF`, and keep the topper on the tip. Ask the owner about snow, how chunky it should be, and the shade of green before finishing.
2. **Gifts:** digital gifts plus "real gift" cards, shake for a hint, opening on unlock night, recipient only.
3. Photo and video ornaments (needs a Supabase Storage bucket), stockings with notes, extras like the yard, cocoa and photo mode, a credits screen, and later multi-server support with payments.
