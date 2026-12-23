**WorldExplorer HUD** is a lightweight exploration tracker for **WoW Forever**. It tracks discovered areas, zone secrets, map points of interest and turned-in quests, with an English 🇺🇸 (enUS) and Ukrainian 🇺🇦 (ukUA) interface.

Also runs on **Classic Era** and **TBC Anniversary**. There it covers the old-world zones of Kalimdor and the Eastern Kingdoms; the WoW Forever zones (Isle of Zefris, Mount Hyjal, Riverglades, Shen'dralas) are hidden, and Outland and the new TBC starting zones are not in the database yet.

## Features
- **549 places in 43 zones** — the full list of areas the game reveals on the map, with positions from the game's own data.
- **Exploration progress** — a movable HUD shows the progress of your current zone and the nearest unexplored place with distance and direction. It has a compact mode and adjustable size. Zones are recognised by map ID, so the addon works with any client language.
- **Explorer's Journal** — every zone grouped by continent, with search and filters. Select a zone to see what is left to find there, start tracking a place or open the map (`/we journal`).
- **World map and minimap pins** — discovery points and secrets with tooltips, optional spoiler hints and right-click status toggling. Pins sit on the map's own layer and scale with zoom.
- **Point tracking** — click a pin (or "Track" in the Journal) to see the direction and the distance in meters, feet or both. The target floats on the minimap edge and tracking ends automatically when you arrive.
- **Discovery toasts** — a pop-up for every new area, secret and fully explored zone, showing zone progress. Toasts, sound and chat messages can be switched on and off separately.
- **Custom pins** — add your own pins at your position (`/we addpin Name`). Shift+Right-Click deletes a custom pin.
- **Character or account-wide progress** — switch at any time. Unmarking a point on one character never erases another character's progress.
- **Settings panel and minimap button** — everything can be configured without commands (Options → AddOns, or `/we`). Left-click the minimap button for the Journal, right-click for settings.

## Commands
- `/we` — open settings
- `/we journal` — Explorer's Journal
- `/we zones` — list explored zones in chat
- `/we quests` — turned-in quests in the current zone
- `/we status` — summary for the current zone
- `/we addpin Name` — add a custom pin at your position
- `/we clear` — cancel point tracking
- `/we pins` / `/we minimap` — toggle world map / minimap pins
- `/we units` — cycle distance units
- `/we account` — character / account-wide progress
- `/we hints` — toggle secret hints
- `/we lang` — switch language (`/we lang en`, `/we lang ua`)
- `/we lock` / `/we toggle` / `/we compact` — lock / show-hide / compact HUD
- `/we help` — all commands

---

## 🇺🇦 Українською

**WorldExplorer HUD** — легкий аддон для відстеження дослідження світу в **WoW Forever**. Він фіксує відкриті місця, таємниці зон, цікаві точки на карті та здані квести. Інтерфейс англійською 🇺🇸 (enUS) та українською 🇺🇦 (ukUA).

Також працює в **Classic Era** і **TBC Anniversary**. Там аддон охоплює старі зони Калімдору та Східних королівств; зони WoW Forever (Isle of Zefris, Mount Hyjal, Riverglades, Shen'dralas) приховано, а Позамежжя і нових стартових зон TBC у базі поки немає.

### Можливості
- **549 місць у 43 зонах** — повний перелік місць, які гра відкриває на карті, з координатами з даних самої гри.
- **Прогрес дослідження** — HUD, який можна перетягувати, показує прогрес поточної зони та найближче недосліджене місце з відстанню й напрямком. Є компактний режим і зміна розміру. Зони розпізнаються за ID карти, тому аддон працює з клієнтом гри будь-якою мовою.
- **Журнал дослідника** — усі зони згруповані за континентами, з пошуком і фільтрами. Виберіть зону, щоб побачити, що в ній лишилося знайти, увімкнути компас до місця або відкрити карту (`/we journal`).
- **Точки на карті світу та мінікарті** — місця відкриттів і таємниці з підказками, зокрема необов'язковими спойлерами. Статус точки перемикається правим кліком. Точки лежать в окремому шарі карти й масштабуються разом із нею.
- **Відстеження точки** — клацніть на точку (або «Вести» в журналі), щоб бачити напрямок і відстань до неї в метрах, футах або в обох одиницях. Ціль видно на краю мінікарти, а відстеження завершується саме, щойно ви доходите до місця.
- **Сповіщення про відкриття** — спливаюче вікно з прогресом зони для кожного нового місця, таємниці та повністю дослідженої зони. Сповіщення, звук і повідомлення в чаті вмикаються окремо.
- **Власні точки** — створюйте власні точки там, де ви стоїте (`/we addpin Назва`). Shift+ПКМ видаляє власну точку.
- **Прогрес персонажа або всього акаунта** — перемикайтеся будь-коли. Якщо зняти позначку на одному персонажі, прогрес інших не зміниться.
- **Панель налаштувань і кнопка біля мінікарти** — усе налаштовується без команд (Options → AddOns або `/we`). Лівий клік по кнопці відкриває Журнал, правий — налаштування.

### Команди
- `/we` — відкрити налаштування
- `/we journal` — Журнал дослідника
- `/we zones` — список досліджених зон у чаті
- `/we quests` — здані квести в поточній зоні
- `/we status` — підсумок по поточній зоні
- `/we addpin Назва` — власна точка там, де ви стоїте
- `/we clear` — скасувати відстеження точки
- `/we pins` / `/we minimap` — точки на карті світу / мінікарті
- `/we units` — змінити одиниці відстані
- `/we account` — прогрес персонажа / всього акаунта
- `/we hints` — показати / сховати підказки таємниць
- `/we lang` — змінити мову (`/we lang en`, `/we lang ua`)
- `/we lock` / `/we toggle` / `/we compact` — заблокувати / показати чи сховати / компактний HUD
- `/we help` — усі команди
