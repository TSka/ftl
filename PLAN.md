# FTL FAQ — справочник по FTL: Faster Than Light

Одностраничный справочник: тирлисты оружия / систем / аугментаций, сложность секторов, квесты и
события с деревьями исходов. 10 языков (официальная локализация игры 1.6.14), переключатель языка,
подсветка поиска. Результат сборки — **один самодостаточный файл `index.html`** (CSS, JS, иконки в
base64, словарь локализации встроены).

Сайт: https://tska.github.io/ftl/ (GitHub Pages, ветка `gh-pages`).
Репозиторий: https://github.com/TSka/ftl

## Окружение

- Steam-версия FTL **1.6.14** (ванила): `ftl.dat` — путь по умолчанию
  `/e/Games/Steam Games/steamapps/common/FTL Faster Than Light/ftl.dat`, можно переопределить
  аргументом сборки или переменной `FTL_DAT`. Архив только читается; в нём несжатым текстом лежит
  локализация (10 языков по ~5175 строк) и XML событий/чертежей.
- **Perl 5.44** (Git Bash/cygwin): JSON::PP, MIME::Base64, Encode, URI::Escape (нестандартный —
  нужен для fetch_icons.pl), FindBin. Node/Python не нужны.
- **PowerShell 7** (pwsh) — только для `make_sector_icons.ps1` (System.Drawing).
- curl, `gh` CLI (авторизован как владелец репозитория), git.
- Проверки рендера: `check_page.ps1` — pwsh со встроенным браузером (IE-движок). Для него нужен
  ключ реестра (ставится однократно, см. «Проверка»):
  `HKCU:\...\FeatureControl\FEATURE_BROWSER_EMULATION\pwsh.exe = 11000`.
  Headless-Edge (--dump-dom/--screenshot) в текущей сборке Edge не выдаёт файл/вывод — не используется.

## Устройство локализации

**Базовый язык — английский.** Именно он зашит в статический HTML; JavaScript при загрузке применяет
выбранный язык (по умолчанию `en`, запоминается в localStorage), подменяя текст по атрибутам
`data-lk`/`data-lkt` (title)/`data-lph` (placeholder)/`data-lh` (innerHTML) из встроенного словаря
`LOCS`. Нет перевода — английский.

Текст ключа `K` на языке `L` = `src/i18n/<L>.json[K]` **//** локализация игры `[L][K]`. Приоритет у
рукописного перевода; сборка падает, если у использованного ключа нет en-текста (и у ru тоже —
преднамеренная жёсткость). Отладочный хук: `index.html#lang=ru&tab=modules` применяет язык/вкладку
без кликов — служит для проверок.

Ключи (семейства):
- **Игровые** (берутся из `ftl.dat`, в репозитории не хранятся): `weapon_<ID>_title|desc|tooltip`,
  `sectorname_<ID>`, `system_<id>_title|desc` (артиллерия — алиасы на `artillery` /
  `tooltip_artillery` с ucfirst), `aug_<ID>_title|desc`, `event_*` и id textList (тексты событий),
  `drone_*`.
- **Рукописные** (лежат в `src/i18n/*.json`, все 10 файлов с общим набором ключей):
  - `ui_*` — интерфейс (вкладки, заголовки таблиц, легенды, подвал, подсказки поиска);
  - `chip_*`, `rlv_*`, `rcn_*` — чипы исходов событий (шаблоны с `%s`);
  - `kind_*`, `tag_*`, `type_*` — вид квеста/тег сектора/тип оружия (у типов перевод приоритетнее
    игрового длинного названия);
  - `w_<ID>_note|charge|damage` — заметки тирлиста, зарядка, урон (у 8 языков — «замороженный»
    механический перевод, раньше генерировался сборкой, теперь обычные строки);
  - `m_<id>_note|upg_N` — системы; `a_<ID>_note` — аугментации; `sec_<ID>_desc` — описания секторов;
  - `q_<ID>_title` — заголовки карточек (127 авторских + 72 для событий пула); `q_<ID>_wiki` —
    русские справки по происхождению (в 8 языках их нет — не показываются);
  - 40 ключей `aug_*` «скрытых» аугментаций AE, которых нет в локализации (только en и ru).

## Структура каталогов

```
index.html              ← результат сборки (в корне репозитория и на сайте)
PLAN.md                 ← этот файл
.gitignore
src/
  data/                 ← данные без текста (идентификаторы, числа, enum)
    weapons.json        ← 51 единица оружия: id, en (общепринятое англ. название — серая подпись),
                          type, tier, power, charge (секунды, число), icon, cost
                          {scrap, rarity} | {scrap, source: crystal|rock} | {source: start};
                          meta: types (id → порядок), tiers, game_version
    modules.json        ← 16 систем/подсистем: id, kind (system|subsystem), tier, upgrade_lines
    augments.json       ← 40 аугментаций: id, tier
    sectors.json        ← 19 секторов: id, diff (1–8), tag (peaceful|neutral|nebula|hostile|special|final),
                          color; diff_colors (порог 1–2 easy, 3–4 mid, 5–6 hard, 7–8 brutal)
    quests.json         ← 127 карточек: id, kind (quest|event)
  i18n/                 ← en.json ru.json de.json es.json fr.json it.json ja.json pl.json pt.json
                          zh-Hans.json — плоские словари {ключ: текст}, ключи отсортированы
  icons/                ← 41 PNG оружия (Fandom) + 19 кружков секторов (генерируются)
                          + favicon.png (иконка из FTLGame.exe, 64×64)
  template.html         ← HTML/CSS/JS страницы; плейсхолдеры:
                          __WROWS__ __MROWS__ __AROWS__ __SROWS__ __QCARDS__ — строки таблиц/карточек,
                          __TYPES__ __TYPEOPTS__ — фильтры оружия, __LOCJSON__ __FLAGSJSON__
                          __LANGCODES__ __LANGOPTS__ __LANGFLAG_EN__ — словарь и переключатель,
                          __L:key__ — английский текст (экранированный), __H:key__ — HTML-текст
                          (ссылка на вики в подвале), __FAVICON__ — data-URI favicon.png
  tools/
    build.pl            ← сборка index.html
    publish.pl          ← публикация на gh-pages
    fetch_icons.pl      ← скачивает 41 иконку оружия с Fandom (см. «Происхождение данных»)
    make_sector_icons.ps1 ← генерирует кружки секторов в src/icons
    make_favicon.ps1    ← извлекает иконку из FTLGame.exe → src/icons/favicon.png
    make_sheet.ps1      ← контрольный лист всех PNG (сетка с подписями)
    check_lang.html     ← страница-проверка: грузит index.html во фрейме, выполняет проверки
    check_page.ps1      ← драйвер: pwsh + WebBrowser (IE-движок), печатает результаты в stdout
    check_js.js         ← синтаксическая проверка JS (cscript)
    research/           ← 8 одноразовых исследовательских скриптов (история происхождения данных,
                          к текущей схеме не приспособлены)
```

## Происхождение данных

- **Названия, описания, характеристики, тексты событий и исходы** — из файлов игры (Subset Games,
  FTL 1.6.14, официальная локализация). `build.pl` одним проходом по `ftl.dat` извлекает
  `<text name=… language="XX">` (10 языков), затем — списки `textList`/`eventList`, блоки
  `<event>` (деревья выборов/исходов карточек строятся из XML), `<systemBlueprint>`,
  `<augBlueprint>`. Состав чипов исходов определяется по тегам события (`<item>`, `<weapon>`,
  `<drone>`, `<augment>`, `<crewMember>`, `<ship>`, `<quest>`, `<damage>`, `<store>`,
  `<autoReward>`); наличие ключа в en-локализации решает, попадёт ли текст на страницу. Порядок
  источников квеста фиксирован сортировкой (у события может быть несколько постановщиков маркера).
- **Тиры оружия (S 7 / A 12 / B 16 / C 14 / D 2), систем и аугментаций** — субъективная оценка,
  сверенная с общественным тирлистом вики. У 24 из 51 единиц оружия «общепринятое» английское
  название отличается от игрового («Burst Laser II» против «Burst Laser Mark II»).
- **Квесты и события** — карточки из `quests.json` (127: 29 квестов, 98 событий) плюс до 100
  автоматически выведенных событий пула секторов (кроме NOTHING_*, STORE_*, START_BEACON,
  TUTORIAL). Заголовки авто-карточек написаны вручную (en+ru); при добавлении новой карточки без
  ключа заголовок выводится автоматически из первой фразы en-текста (запасной вариант).
- **Скрытые аугментации** (20 шт., AE) отсутствуют в локализации — их en-тексты взяты из инлайн
  `<title>/<desc>` чертежей, ru — авторские.
- **Иконки оружия** — FTL Wiki (ftl.fandom.com, CC BY-SA 3.0, © Subset Games): 41 файл PNG
  (часть оружия делит спрайт). CDN отдаёт 403 без `Referer: https://ftl.fandom.com/wiki/Weapons`;
  оригинальный PNG — суффикс `?format=original`; пауза 0,3 с между запросами. `fetch_icons.pl`
  проверяет сигнатуру PNG и размеры из IHDR. Коллажи (одно имя — несколько спрайтов) разрезаны
  заранее. Полный URL:
  `https://static.wikia.nocookie.net/ftl/images/<хеш>/<файл>/revision/latest?format=original`
  (карта «файл → ID оружия» внутри `fetch_icons.pl`; в URL имена кодируются:
  `Hull_Laser_1%262.png`, `Artemis%2C_Pegasus_Missiles.png`).
- **Кружки секторов** — генерируются `make_sector_icons.ps1` из цветов `sectors.json` (22×22,
  тёмная кайма и блик, как «бусины» на карте FTL).
- **Favicon** — иконка `FTLGame.exe` (© Subset Games): `make_favicon.ps1` извлекает её через
  shell32 `SHDefExtractIcon` (256×256, индекс 0) и уменьшает до 64×64 (HighQualityBicubic);
  `build.pl` встраивает PNG как base64 data-URI в `<link rel="icon">`.
- Составы по тирам (генерируются из JSON, здесь — для контроля):
  - оружие S: Burst Laser II, Flak I, Heavy Laser I, Halberd Beam, Ion Blast II, Ion Bomb, Vulcan;
  - системы S: Shields, Cloaking; A: Engines, Weapon Control, Hacking, Crew Teleporter, Clone Bay;
    B: Drone Control, Backup Battery, Medbay, Oxygen, Piloting, Mind Control; C: Sensors, Door
    System, The Artillery;
  - аугментации S: Weapon Pre-Igniter, Shield Charge Boost. A: 7 шт., B: 15, C: 16;
  - секторы: 1–2 мирные (Civilian, Standard, Engi Home), 3–4 туманности/нейтральные, 5–7
    враждебные, 8 — Crystal Home и Last Stand.

## Сборка

```
perl src/tools/build.pl            # ftl.dat — по умолчанию из Steam; иначе аргумент или $FTL_DAT
```

Сборка читает `src/data/*.json`, `src/i18n/*.json`, `src/template.html`, `src/icons/*.png`,
`ftl.dat` и пишет `index.html` в корень. Внутри: проверки целостности данных (51 оружие/16 систем/
40 аугментов/19 секторов, иконка у каждого оружия), счётчики результата, гарантии базового языка
(вне `<script>` нет кириллицы/CJK; у каждого использованного ключа есть en- и ru-текст; не осталось
неразобранных плейсхолдеров). Предупреждение, если рукописный перевод затирает игровой текст
(ожидаются только `type_bomb` и `type_crystal`).

## Проверка

1. `perl src/tools/build.pl` — без ошибок; в конце печатает счётчики (51/16/40/19, карточек 199).
2. `pwsh -File src/tools/check_page.ps1 -Lang ru` (и `-Lang en`, `-Lang de`, `-Lang ru -Tab modules`):
   печатает атрибут lang, заголовок документа, первую строку оружия (ru: «Тяжелый лазер мод. I»,
   «Лазер | 9 с | 1×2»), первую карточку квеста, факт починки легенды тиров на вкладке «Системы»
   (легенда — прямой потомок секции, не внутри рамки), наличие ссылки на вики в подвале,
   отсутствие кириллицы в статике для en/de. Первый запуск требует ключа реестра:
   `New-ItemProperty HKCU:\Software\Microsoft\Internet Explorer\Main\FeatureControl\FEATURE_BROWSER_EMULATION -Name pwsh.exe -Value 11000 -PropertyType DWord -Force`.
3. `cscript //nologo src/tools/check_js.js <файл-скрипта>` → `JS SYNTAX OK`
   (скрипт страницы извлекается из index.html).
4. Регрессия против эталона: словарь LOCS нового файла сравнивается со старым — игровые ключи
   побайтно равны во всех 10 языках; рукописные отличаются только осознанно (см. git-историю
   миграции: +102 ru-зарядки/урона, +106 заголовков в 8 языках, 72 новых заголовка, tag-id, подвал).

## Публикация

```
git commit …                                        # сначала закоммитить index.html
perl src/tools/publish.pl                           # соберёт и запушит ветку gh-pages
gh api -X PUT repos/TSka/ftl/pages -f 'source[branch]=gh-pages' -f 'source[path]=/'
                                                    # однократно: переключить источник Pages
```

`publish.pl` публикует **закоммиченный** `index.html` (блоб из HEAD) — сайт всегда равен `main`.
Ветка `gh-pages` — сирота ровно из двух файлов: `index.html` и пустой `.nojekyll` (отключает
Jekyll — сборка Jekyll на большом файле падала). `--no-push` — сухой прогон. Статус сборки:
`gh api repos/TSka/ftl/pages/builds/latest`; живой файл сверяется по `sha256sum` с локальным
(`curl -s 'https://tska.github.io/ftl/?v=1' | sha256sum`, query-string обходит CDN-кэш).

## Как править

- **Тир или заметка оружия**: `src/data/weapons.json` (`tier`) + заметки во всех нужных языках
  `src/i18n/*.json` (`w_<ID>_note`) → пересобрать.
- **Новое оружие**: запись в `weapons.json` (id как в чертеже, иконка в `src/icons`, ключи
  `weapon_<ID>_title|desc|tooltip` придут из игры; зарядка/урон/заметка — ключи в i18n) →
  пересобрать (сборка проверит комплектность).
- **Новый квест/событие**: id и kind в `quests.json`; заголовок `q_<ID>_title` в en.json/ru.json
  (иначе — автоматический из текста).
- **Новый язык**: добавить `src/i18n/<код>.json`, дописать код в @LANGS в build.pl, в LANGCODES и
  FLAG_SVG (иконка-флаг — inline SVG). Непереведённые ключи покажут английский.

## Известные ограничения

- 8 языков не имеют переводов заметок/заголовков авторского текста — показывается английский
  (fallback, как в игре при отсутствии строки).
- Заголовки 72 авто-карточек переведены только на en/ru.
- Зарядка/урон оружия в de/es/fr/it/ja/pl/pt/zh — механический перевод (таблицы замен), заморожен
  как строки; возможны огрехи («6 s/Ladung»).
- Рукописные `type_*` («Bomb», «Ион») короче игровых («Teleporting Bomb», «Ионное») —
  приоритет отдан краткости колонки.
- «Общепринятые» английские названия оружия (серая подпись) не совпадают с игровыми у 24 из 51 —
  так удобнее искать по вики.
- Проверка рендера идёт через IE-движок (pwsh WebBrowser) — он нужен только для автоматических
  проверок; страница рассчитана на современные браузеры (ES5, без зависимостей).
