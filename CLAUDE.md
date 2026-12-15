# Unwrapped — notes for Claude

A one-page 3D multiplayer Christmas room for the owner's Discord server. Players sign in with Discord, make a blocky character, walk around a log cabin in third person (keyboard + mouse, and touch controls on phones), see each other live, chat, emote, push and stack on each other, ride the toy train, decorate a shared tree, and (coming next) leave gifts that unlock on gift night. The site is reused every year.

The owner is not a programmer. Explain things in plain words, keep replies short, and talk through design before building anything big (they often say "don't start yet").

## Stack and hosting
- Everything is in **`index.html`**: three.js r128 (cdnjs), GLTFLoader from three@0.128.0 (jsdelivr), supabase-js 2.45.4 UMD (jsdelivr). No build step.
- Hosted on **GitHub Pages** from `main`, repo root: https://stackplayllc.github.io/unwrapped/ . A push takes about 70 s to go live, and Pages caches for about 10 min (Ctrl+F5).
- Bump the **version label** in the help panel (`Version: <topic> N`, e.g. `Version: lights 8`) on every visible change so the owner can confirm they have the new build. Change only the label text; keep the `Version: ` prefix.
- Before editing, `git pull` — work also happens from the claude.ai chat, which pushes straight to `main`.
- Commits are authored as `StackPlayLLC <StackPlayLLC@users.noreply.github.com>`.

## Supabase
- Project URL `https://hcghzalbdsodpzxsktai.supabase.co`. The publishable key in the code is meant to be public. Never ask for or commit the secret / service_role key or the Discord Client Secret (that one lives only in Supabase).
- Discord OAuth. Site URL and redirect: `https://stackplayllc.github.io/unwrapped/`.
- `supabase/setup.sql` has already been run. Tables: profiles, admins, ornaments (room, season, owner, kind, data jsonb), gifts, gift_contents (readable only by sender, or by recipient after `unlock_at(season)`), stocking_notes. Functions: is_admin, unlock_at, handle_new_user, open_gift. The owner is in `admins`.
- Realtime channel `room:main`: presence plus broadcast events `st` (state, incl. `c` crouch flag), `chat`, `push`, `ball`, `hug`, `lights`. Also postgres_changes on `ornaments`. Remote players use snapshot interpolation (SEND_MS 150, INTERP_MS 320).

## Dates and rules
- Gifts unlock **Dec 23 at 7:00 PM Eastern**, and only the recipient can open theirs. Some people already shipped real gifts, so a gift can be a "real gift" card with a note.
- The tree is up from **Thanksgiving to Jan 20**, then goes away. The room opens Thanksgiving with a bare tree that people decorate. There's no decoration limit.
- Tree topper is chosen by vote (star, angel, bow, snowflake, candy cane). Most votes wins, star until anyone votes.
- Music is a synced shuffle radio: everyone hears the same song at the same moment, worked out from the clock (`RADIO_EPOCH`). Space or M pauses it.

## The room (look and lighting)
- Cozy and dark on purpose: only real light sources light the room. Lights: fireplace (flicker driven by the fire video's brightness), two tree lights, topper glow, floor lamp, countdown sign, a faint blue light at each window, 4 ceiling lanterns, plus a very dim fill. Characters use MeshStandardMaterial with a ~0.26 emissive floor so they react to light but stay readable.
- Ceiling lanterns + the soft fill go on/off with the switch right of the door (E). The room **starts with them off** for everyone who enters; flipping it broadcasts `lights` to whoever is there.
- Walls are procedural round logs (`LOG_R`, `LOG_GAP`, instanced, dark chinking behind), cut around windows and the door. Floor is a canvas-drawn dark walnut plank texture. The door is a rustic plank door with a Z brace, iron hinges and a small window.
- Furniture colors are overridden by material name in `FURN_COLORS` (cranberry fabric, dark cherry wood, dark iron). Colors are given in sRGB and converted with `convertSRGBToLinear()` — plain hex in `std({ color })` renders brighter than intended.
- Fireplace: brick pillars + lintel around a recessed sooty firebox; the fire is `video/fireplace.mp4` (30 s seamless loop) on a plane at the back; fire sound `sfx/fireplace.mp3` comes from the same video (license unknown, see CREDITS.md).
- String lights: wall strands drooping between hooks plus tree light strands. `animateLights()` runs retro patterns (pulse, chase, alternating pairs, twinkle; switches every 16 s) driven by beat detection on the music (`AnalyserNode` on the `audio` element, hooked once the AudioContext is running). Bulbs never go fully dark; quiet stretches get a fake beat. The owner liked the lively version — keep it reactive.
- Tree strands cast real light through a fixed pool of 8 point lights (`treeGlow`, 4 sides x 2 heights) so shaders don't recompile.

## Rendering
- Post-processing (three r128 examples from jsdelivr): EffectComposer on a HalfFloat target -> RenderPass -> UnrealBloomPass -> `FINAL_SHADER` (cool shadows / warm highlights, vignette, LinearTosRGB). Render through `drawFrame()`. In r128 tone mapping still applies inside render targets, so the final pass only converts to sRGB.
- Graphics setting `applyGfx()` (? panel, `localStorage ctr-gfx`): auto = phones medium, PC high. low: no post, no shadows, pixel ratio 1; medium: post, no shadows, <=1.5; high: post + fire/spot shadows, <=2. Objects always set castShadow; `renderer.shadowMap.enabled` gates it.
- Fire light casts point-light shadows on high and jitters slightly so shadows dance. `blob()` gives soft contact shadows under furniture (`place()` with solid), gifts and characters.
- Ultrawide: `resize()` lowers vertical FOV when aspect > 16:9 to keep the 16:9 horizontal view.

## Multiplayer robustness
- Presence/broadcast on `room:main`, database changes on a separate `db:main` channel. A remote is dropped only when missing from presence AND silent for 12 s. `resyncAll()` re-fetches ornaments, gifts and notes every 30 s, on db reconnect, and on tab focus. `supabase/realtime-fix.sql` adds stocking_notes to the realtime publication.
- `watchForUpdates()` shows "A new version is ready" when the deployed `#ver` label differs.
- Game controller via the Gamepad API (`pollPad()`); gift opening spotlight banner (`announceOpen()`).

## Players
- Emotes 1-9 (line icons, no emoji anywhere — the owner dislikes emoji). Hug holds open arms until moving; another player presses E (spot `hug`) to step in front and both play `hugging` (3.4 s). F pushes, works while walking. Hold C to crouch (phones: crouch button toggles): kneel when still, hunched sneak when moving, 45% speed.
- Snowballs: 9 / Snowball emote toggles `snowOn` (crosshair `#xhair`, phone `#throwBtn`); click throws toward `aimPoint()` (center-screen raycast) with an arc solved for gravity 14. Hits knock the target back (they apply it to themselves) and `splat()`.
- Head look (seated, or standing still in third person): `myHead()` turns the head toward the camera's direction relative to the body (yaw ±`HEAD_YAW` 0.87 = shoulder, pitch -0.2 up / +0.22 down so the open neck never shows; owner asked for these limits); standing, past `HEAD_TURN` (~50°) the body turns with it (Minecraft style) but only while the camera is actually turning (`lastCamA`), and a look more than ~90° behind the body leaves the head facing forward, smoothed in `animateChar` (`s.head`), and sent in `st` as `h: [yaw, pitch]` so others see it.
- Animations: `loadCharacters()` strips the head tracks from the `idle` and `walk` clips (they shook the head side to side); running reuses `walk`; walk timeScale = move x (run 1.6) x (crouch 0.6), about 1.0 when walking so feet roughly match the ground (the stock `sprint` flailed); the air pose is one fixed calm pose; idle plays at `IDLE_WEIGHT` 0.35 and half speed. The owner found the stock idle too much.
- View: V, LB or the ? panel switch views through `blinkView()`: third to first is `zoomIntoHead()` (camera swoops in over 0.29 s, `#fpFade` fades to black just before it reaches the head, fades back in first person); first to third is a blink (black eyelids `#blink` close, view swaps, open). `setView()` snaps the third-person camera straight to full distance so it never slides out through the back of the head.
- View: V or the ? panel switches third/first person (`viewFirst`, saved); in first person your body stays visible with only the head (and hat, name tag) hidden; the eye height is the head bone + 0.36, smoothed (`fpEyeY`, so the walk bounce doesn't shake the view), and its x/z follow `P.pos` (head bone only when seated), `FP_EYE` 0.4 forward so crouch/sit/kneel move the view and looking down shows your chest; while seated the look is clamped to `FP_SEAT_YAW` 1.5 either side of the body (enough to see the person next to you) and `FP_SEAT_DOWN` 0.75 down, shrinking to 0.3 when turned fully; arms are pulled 60% toward rest while walking (`s.fp`) so they don't swing across the view; the body faces the camera.
- Decorate mode has Hide menu / H for just looking (`deco.look`); clicks don't hang anything then.
- Phones: floating joystick (touch anywhere lower-left), dead zone, push to edge to run; the red action button only shows when there's something to interact with. The music player folds into one note button in the top bar (left of camera/gift/help); tapping the note opens it (`#music.open`), it folds again 5 s after the last touch. Crouch and push sit in a column above Jump; Throw sits left of Crouch.
- Welcome screen: logo is split into layers (`assets/logo-text.png`, `logo-band.png`, `logo-bow.png`) so the ribbon can cinch the title; a sparkle/snowflake trail follows the cursor.

## Sound levels (owner tuned these, don't raise them)
Fire 0.003 + 0.007·closeness, footsteps 0.015 (others 0.012·v), train whistle v·0.14 and follows the engine, "ho ho" 0.5.

## Assets and licenses
- Kenney packs (CC0): Holiday Kit, Furniture Kit, Blocky Characters, in `assets/`. Skin textures need RepeatWrapping, flipY false, NearestFilter, unlit. Blink textures come from `tools/make_blink_textures.py`.
- `music/` holds copyrighted songs as placeholders, and `sfx/` came from the owner. Both must be replaced or confirmed before the site is sold. See `CREDITS.md`.
- `assets/logo.png` and `assets/favicon.png` come from the owner's logo. The bow looks like stock art, so confirm its license before selling.
- Only use CC0 or CC BY assets, never NC or ND, because the owner may sell this later: $50 a year unlimited, $25 a year for up to 10 people, a 1-person admin demo, TikTok ads.

## Testing
- If the owner's PC (built-in browser) is offline, the tree shape can be checked by running `buildTree()` in node with a tiny Vector3/Color shim and plotting the triangles with matplotlib.
- After any edit that inserts a `//` comment into an existing line, check the rest of that line didn't get commented out: it has happened twice (a frozen game, then hidden ornaments).
- Open `https://stackplayllc.github.io/unwrapped/#preview`. You don't sign in and nothing is saved. It exposes `window.__dbg` (scene, camera, P, T, doEmote, interact, deco, enterDecorate, decoClick, ornaments, setTopper, canvas).
- When testing in a browser on the owner's PC, mute audio first (stub `HTMLMediaElement.prototype.play`) and close the tab when you're done. A leftover tab once made it sound like the music was overlapping.
- To check syntax, pull the last `<script>` out to a file and run `node --check`.

## Decorations, in code terms
- Decorate Mode is a free camera around the tree (A/D to orbit, W/S for height, scroll or pinch to zoom). Items: bauble, bell, star, candy cane, snowflake, gingerbread, quote tag (60 characters), ribbon and light strands (click points, Enter to finish). Right-click or the Remove button removes your own; admins can remove anyone's.
- No physics: ornaments sit where `hangSpot()` puts them and only sway with a small animation (`swayOrnaments`). Threads are short (0.1-0.2), hung from branch tips only. `hangSpot()` first tries the end of the branch under the cursor (`treeHit()` returns `p.tip` from `TRI_TIP[faceIndex]`: main clumps map to their own tip, core-cone and tucked-in triangles to the main clump of that layer at the nearest angle), then other branch ends within 1.8 of the pointer; it must be free and need at most a 0.3 nudge out. Interactive calls pass `strict`: if nothing fits, the ghost turns red and a click says the branch is full (no stringless ornaments). While decorating, `screenTip()` snaps the preview to the free branch end closest to the cursor on screen (within 11% of screen height, facing you); with none nearby the ghost is red and a click says to point at a branch end. `updateTipDots()` shows soft gold dots on every free branch end while an ornament is selected. Ornament centers stay 0.62 apart. Snowflakes use a muted icy blue (white ones glowed too much). Ride (train) only shows when the camera is pointed at that car (`lookingAt()`), then comes before Decorate; Decorate works within 4.7 of the tree. Star is a thin bevel (depth 0.012) and snowflakes are squashed to 35% depth.
- Ornaments hang on gold threads from branch-tip anchor points (`TREE_ANCHORS`, `hangSpot()`, saved anchor index `data.a`); `POLAR`/`surfR()` is the tree's outline by angle and height, used for clearance and for strands.
- The tree is built in code by `buildTree()` in the style of a crumpled low-poly pine (owner's reference picture): 9 tiers, each a dark core cone plus a ring of wide, flat branch clumps that droop and then curl up at the tip like shelves (`clump()`: root -> two jagged 6-point cross-sections -> tip, `upK` lifts the tip; owner's second reference was a classic ceramic tree with upturned layer edges) and smaller clumps tucked between, with a small spire on top. Each facet gets one shade (`facetShade`): deep forest green underneath, brighter fresh green on tops and tips (owner chose "in between" bright and deep). ~30% of clumps get a snow patch. The foliage casts shadows but does not receive them (shadow acne stripes on the facets and snow patches). Top at `treeTop` 10.4, fixed random seed so everyone sees the same tree. Don't name anything `shade` inside it: that shadowed the global `shade()` once and stopped the page loading. Hanging spots are main-clump tips only (owner wants ornaments only at the ends of branches; 93 tips, so about that many hanging ornaments before spots get shared); threads 0.1-0.2, nudge out at most 0.1; `makeOrn` always passes taken spots plus `reservedSpots` (spots handed out to ornaments still loading) so no two ornaments share a branch; saved spots carry `data.tv` = `TREE_V`, and ornaments saved on an older tree re-pick their spot from their click point.
- `TREE_PROF` is the tree's outline every 0.2 units of height. `buildTree()` measures it from the geometry when the page loads, so it stays right if the tree changes. `branchR()` uses it to keep ornaments and strands outside the branches.
- Ornament looks: `captureEnv()` snapshots the room once into a PMREM reflection map (CubeCamera at the tree with the tree and players hidden, no tone mapping) about 4 s after entering and again when the lanterns switch (tone mapping stays on during the capture, and reflection strengths are ~1.0; the first version was blown out); only materials passed through `envize()` get it (ornaments, gold caps, canes, snowflakes), not the room. Shapes are built in code (`ornGeo`: smooth bauble + ridged cap + loop, lathe bell with flared lip, rim, clapper and loop, beveled star, tube candy cane with a striped canvas texture, red or green). Baubles, bells and stars have a finish `data.f` (0 Shiny, 1 Matte, 2 Glitter = random normal map, 3 Frosted) chosen in the decorate bar; `finishMat()` caches materials.
- Toppers get a glow halo, a point light and twinkling sparkles (`addMagic`, `animateTopper`).

## Gifts (built)
- Gift button (top right) opens `#gifts`: countdown, "For you", "From you", and the wrap form (recipient from `profiles`, digital or real-life gift, message, optional link/code, shake hint, wrap: 3 shapes x 6 papers x 4 patterns x 5 ribbons). Rows go in `gifts` (pos = spot under the tree, stacking when full) + `gift_contents`; realtime INSERT/UPDATE/DELETE via `hookGifts`.
- Boxes are built in code (`makeGift`). Crouch by the tree to see "To NAME" tags and press E to inspect; anyone can shake. Only the recipient can open (rpc `open_gift`) once `giftUnlocked()` (Dec 23 7 PM ET); lid pops with sparkles and stays off for everyone. Senders can take a gift back before it's opened; admins can remove any.
- Preview mode uses fake friends and local-only gifts; `__dbg.unlockGifts()` skips the countdown for testing.

## Stockings (built)
- `buildStockings()` hangs one Kenney stocking per profile (plus you) on the mantel with a canvas name tag, spaced to fit. E at the fireplace opens the stockings view in the `#gifts` panel: write a note (300 chars, optional sticker icon) into anyone's stocking, read yours. Rows in `stocking_notes`; RLS lets only sender and recipient read. Unread notes (vs `localStorage ctr-notes-seen`) make your stocking glow and show a toast.

## Photo ornaments (built)
- Decorate item `photo`: picture is square-cropped to a 512px JPEG in the browser, uploaded to the public Storage bucket `ornament-photos` at `<user id>/<uuid>.jpg`, and hung in a colored frame (Small/Big). `supabase/photos.sql` creates the bucket (1 MB, images only) and upload/delete policies — the owner must run it once. Removing an ornament keeps the file so Undo can restore it.

## Gift night + photo mode (built)
- `checkGiftNight()` watches `giftUnlocked()` once a second; on the switch everyone present gets `giftNight()`: treetop sparkle burst, `startSnowfall()`, light pattern 4 (rainbow chase) until `celebrateUntil`, bells + ho-ho-ho, sign reads "Open your gifts!". Late arrivals (first 3 h) get the toast; your unopened gifts glow once unlocked. Test with `__dbg.giftNight()`.
- Photo mode: camera button / P adds `body.photo` (hides HUD), `#photoBar` with Names on/off, Take photo, Done. `snapPhoto()` renders at pixel ratio 2, stamps logo + "Christmas <year>", saves a JPEG (phones: share sheet).

## Undo for decorations (built)
- Removing your decoration pushes its row to `ctr-trash` (localStorage, per season, last 60). The Undo button in the decorate bar or Ctrl/Cmd+Z re-saves the last one (`getTrash`/`pushTrash`/`undoRemove`). Async ornament loads check `ornaments.get(id) === ent` so a removed-then-re-added row can't leave a ghost copy.

## Wish lists (built)
- Table `wish_lists` (owner, room, season, items jsonb up to 8 strings of 80 chars), everyone reads, you write your own. `supabase/wishlists.sql` creates it (also appended to setup.sql); the owner must run it once. No realtime hook on purpose (a missing table would break the db channel); `loadWishes()` runs when the Gifts panel opens. Gifts panel tab `wishes`; the wrap form shows the recipient's list; "Wrap a gift" from a list presets the recipient.

## Fireside seats (built)
- Seats can have several spots (`seat: { spots: [...] }`, fractions of half-length; the sofa has 3) and `freeSpot()` skips spots a remote is sitting in. Two armchairs angled at the fire (±5.5, -7.3) and two squashed floor cushions (±2.45, -7.0) with `seat: { floor: true, reach: 0.55 }` (sit at y 0.1 with the floor pose; small reach so the Stockings prompt still works in front of the fire).

## Daily calendar (built)
- `CAL_DAYS` 1–23: hats on days 3, 7, 11, 15, 19, 23 (Earmuffs, Pom beanie, Top hat, Holly wreath, Star headband, Gold crown = hat indexes 5–10), jokes/facts on the rest. A door opens at local midnight on Dec N; past doors stay openable. Opened doors in `ctr-cal-<season>`, owned hats in `ctr-hats` (per device). Locked hats show as "Day N" in the maker (`renderMakerOpts`). Board on the front wall at `CAL_POS` (canvas `drawCalBoard`), E opens Gifts tab `cal`; "Wear it" saves the look to profiles. Toast on entering when a door is waiting.

## Buddy character (in progress)
- Skin index 18 (`BUDDY`) is Buddy: `assets/characters/buddy.glb`, a Meshy model (tail removed in Blender) rigged with AccuRIG (CC bone names), head/ear weights fixed so the whole hood follows `CC_Base_Head`. Source files are on the owner's PC in `Music\Unwrapped\Models\Character` (`Buddy_AccuRIG.blend`).
- The hidden Kenney body still runs all clips and hand-made poses; `syncBuddy()` copies each part's turn (root, torso, head, arms, legs) onto the matching CC bone each frame (`BUDDY_MAP`), with arms tucked 25 degrees because Buddy's rest arms are angled out. Hats move onto the Buddy head bone; first person folds the head bone to scale 0.001.
- Owner dislikes hand-built Blender models ("comes off so Claude"); use AI-generated models (Gemini image -> Meshy) and only clean up and rig them.

## Next up
1. Owner to test with friends; owner to run `supabase/photos.sql` if not done.
2. Owner to run `supabase/wishlists.sql`.
3. Optional extras: hot cocoa station, ugly sweaters, snowy yard outside the door, New Year's Eve countdown, credits screen, lighter mode for phones if it lags.
4. Before selling: replace/license music, fire video, sfx, logo bow; multi-server support and payments.
