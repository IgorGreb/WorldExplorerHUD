# Changelog

## 0.10.2
- **Fixed (WoW Forever):** places you had visited could stay unexplored, most of all in Eastern Plaguelands. WoW Forever redrew that zone's map, and the addon still looked for the explored parts where they are on Classic's map. It now uses the new positions, also for Dalaran, Lordamere Internment Camp, Southshore and Sargeron. Missing marks appear when you enter the zone or open its map.
- **Fixed (WoW Forever):** exploring Tyr's Hand could mark Corin's Crossing, and Lake Mereldar could mark The Infectis Scar. If you have such a mark, run `/we recheck` in Eastern Plaguelands.
- **New (WoW Forever):** a place also counts as explored when your character has it in the zone's "Explore" achievement.
- Nothing changes on Classic Era and TBC Anniversary.

## 0.10.1
- The new windows announced for 0.10.0. The published v.0.10.0 package only contained the 0.9.0 changes (the full place list).
- **New look:** all addon windows share one style: dark panel, bronze border, gold titles.
- **New HUD:** one large progress bar and the **nearest unexplored place** with its distance and a direction arrow. Click the place to track it. Journal and settings now have visible buttons, and right-click opens a menu (it used to switch between character and account progress).
- **Compact HUD** (`/we compact`), HUD size and background sliders. The HUD tooltip is much shorter; the long lists moved to the Journal.
- **New Explorer's Journal:** zones on the left, the selected zone on the right with what is left to find, secrets, found places and quests. "Track" leads you to a place. Added search by zone or place, and a "not complete" filter. The window remembers its position.
- **Compass:** a direction arrow, and it can be dragged away from the HUD.
- **Toasts:** can be dragged, wait while the mouse is over them, and a click opens the zone in the Journal. Right-click dismisses.
- **Settings:** grouped by HUD, map, notifications and general, with a short explanation for every option, scrolling and dropdown lists.
- Continent names are translated in Ukrainian mode (#3).
- The map and HUD are redrawn at most once per frame when several things change together (#8).
- Your progress, HUD position and settings are kept.

## 0.9.0
- **New:** the full list of places to discover: 549 places in 43 zones (there were 307 in 39). Names and positions now come from the game's own data (via OpenMap, MIT License) instead of hand-entered coordinates, many of which pointed to the wrong spot.
- **New zones:** Alterac Mountains, Azshara, Moonglade, and on WoW Forever also Riverglades and Shen'dralas.
- **Your progress is kept.** Places that were renamed keep their mark, and places that are no longer in the list are counted under "Other Areas". A zone's percentage can go down, because it now has more places.
- **Changed:** a place is marked when the game itself has opened that very place on the map. Standing near it only counts if the game client cannot tell.
- If old marks still look wrong, run `/we recheck` in that zone.
- Isle of Zefris (Zephras Isle) has no percentage for now: its earlier places could not be confirmed. Areas you visit there are still counted.
- Classic Era and TBC Anniversary: places those clients do not have are hidden.
- Saved data schema 5: upgraded automatically on first login, nothing to do.

## 0.8.0
- **New:** the addon now also runs on **Classic Era** and **TBC Anniversary**, from the same download. It covers the old-world zones of Kalimdor and the Eastern Kingdoms there. The two WoW Forever zones (Isle of Zefris, Mount Hyjal) are hidden on those clients, and Outland and the new TBC starting zones are not in the database yet.
- Nothing changes on WoW Forever.

## 0.7.6
- **Fixed:** areas could still get a green check mark without you ever being there. The addon took over the game's explored map by comparing each area with the rough rectangle around every explored map piece, so an area next to an explored one was marked too. It now asks the game about the exact spot.
- **New:** `/we recheck` removes, in the current zone, the check marks of areas the game still shows as unexplored (for example marks left from flying over them before 0.7.5). Only your current character's marks change, and the chat lists what was removed.
- An area the game opens on the map is now picked up right away.

## 0.7.5
- **Fixed:** areas were marked as explored (with a toast and the map pin turning green) while you only flew over them on a flying mount or a flight path, although the game itself leaves those areas closed on the map until you walk or ride there. Nothing is marked from the air now; as soon as you land, the area you are in is checked again.

## 0.7.4
- **Fixed:** the addon could remember the wrong map for a zone (for example a continent or a cave map with the same name) and then draw pins in the wrong places for good. Only real zone maps are remembered now, and wrong entries saved earlier are removed automatically (#12).
- **Fixed:** the Explorer's Journal and the "target in another zone" text could open or name the wrong map. Both now use one lookup that checks the map against the client first (#11).
- **Fixed:** if one part of the addon (HUD, map pins or settings) failed to start, every `/we` command silently stopped working. Now the rest keeps working and the chat shows which part failed and why (#13).
- Saved data schema 4: upgraded automatically on first login, nothing to do.

## 0.7.3
- **Removed:** sharing custom pins as a text string (`/we share`, `/we export`, `/we import` and the settings button). Custom pins themselves stay: `/we addpin Name` and Shift+Right-Click to delete. Pins imported earlier are kept.

## 0.7.2
- **Fixed:** hovering the HUD widget (and `/we quests`) could throw a Lua error ("attempt to compare string with number"). The addon saved a quest's XP reward as its title; quest titles are now read from the game client, and the bad entries already saved are cleaned up automatically.
- **Fixed:** a custom pin with the same name as a map discovery point (added with `/we addpin` or imported) could mark that discovery point as explored. Such pins now get a " *" suffix (e.g. "Goldshire *"); existing ones are renamed once.
- Tooltip label now reads "Other Areas (not in database)" instead of showing a stray "%".
- Ukrainian text fixes (Stromgarde secret descriptions).
- Saved data schema 3: upgraded automatically on first login, nothing to do.
- Supported game client: English. The addon interface is available in English and Ukrainian (`/we lang`).

## 0.7.1
- Added LICENSE (All Rights Reserved; bundled libraries keep their own licenses).
- Packaged builds now include the license file.
- Documentation: CurseForge description (English + Ukrainian).

## 0.7.0
- **Settings panel** (Game Menu → Options → AddOns → World Explorer HUD, or `/we`), built on `Settings.RegisterCanvasLayoutCategory` with a fallback for older clients. All slash commands still work.
- **Minimap button** via LibDataBroker + LibDBIcon (built-in fallback button when LibDBIcon is not available). Left-click: Explorer's Journal, right-click: settings, Shift-click: show/hide HUD.
- **Explorer's Journal** (`/we journal`): every zone grouped by continent with progress bars, account/character scope, "hide unvisited", click a zone to open it on the world map.
- **Discovery toasts** for new areas, secrets and fully explored zones (with zone progress). Toasts, sound and chat messages can be toggled separately.
- **Share custom pins** (`/we share`): export/import as a single checksummed string; Shift+Right-Click deletes a custom pin on the map.
- Pin names are sanitized (no UI escape codes).
- Tooling: luacheck, offline test suite, GitHub Actions CI and BigWigs packager releases.

## 0.6.0
- Map pins rendered through HereBeDragons-Pins (proper map layer, zoom scaling, only on their own zone map).
- New minimap pins for undiscovered points; the tracked target floats on the minimap edge.
- Distances use real zone sizes from HereBeDragons.

## 0.5.0
- Zones are identified by uiMapID (works with any client language); old saved data is migrated.
- Exploration percentage counts only database discovery points; quest totals only where real quest IDs exist.
- Unmarking a point in character scope no longer erases other characters' progress; tracking a secret finishes automatically.
