#!/usr/bin/perl
# Собирает index.html: вкладки «Оружие», «Системы», «Модули» (аугментации), «Секторы», «Квесты».
# Базовый язык — английский: именно он зашивается в HTML, остальные 9 языков подменяют текст
# на клиенте из встроенного словаря LOCS (нет перевода — английский, как в игре).
# Текст ключа K на языке L: i18n[L][K] // локализация игры[L][K].
# Рукописные тексты — в src/i18n/*.json, данные — в src/data/*.json (без текста),
# игровые названия/описания/события — из ftl.dat при сборке.
# Использование: perl src/tools/build.pl [путь-к-ftl.dat]
#   (без аргумента — $ENV{FTL_DAT}, затем стандартный путь Steam-версии)
use strict;
use warnings;
use utf8;                 # исходник в UTF-8: литералы — строки-символы, а не байты
use JSON::PP;
use MIME::Base64 qw(encode_base64);
use Encode qw(decode encode);
use FindBin;
binmode STDOUT, ':encoding(UTF-8)';

my $root = "$FindBin::RealBin/../..";          # корень проекта (src/tools/build.pl -> ../..)
my $icons_dir = "$root/src/icons";

my $dat = @ARGV ? $ARGV[0] : ($ENV{FTL_DAT}
  // "/e/Games/Steam Games/steamapps/common/FTL Faster Than Light/ftl.dat");
die "ftl.dat не найден: $dat\n" unless defined $dat && -f $dat;
$dat = $dat;   # путь в формате Git Bash (/e/...) Perl читает как есть

# нормализованная загрузка текстового файла: UTF-8, CRLF -> LF
sub load_text { my $p = shift; open my $f, '<:encoding(UTF-8)', $p or die "нет $p: $!\n"; local $/; my $d = <$f>; close $f; $d =~ s/\r\n/\n/g; return $d }
sub load_json { my $d = load_text($_[0]); return JSON::PP->new->decode($d) }

# ---------- данные из JSON (без текста) ----------
my $wj  = load_json("$root/src/data/weapons.json");
my $mj  = load_json("$root/src/data/modules.json");
my $sj  = load_json("$root/src/data/sectors.json");
my $qj  = load_json("$root/src/data/quests.json");
my $aj  = load_json("$root/src/data/augments.json");

# ---------- словари: один файл на язык, общий набор ключей ----------
my %T;   # lang => { key => text }
my @LANGS = ('en', 'ru', 'de', 'es', 'fr', 'it', 'ja', 'pl', 'pt', 'zh-Hans');
for my $l (@LANGS) {
  my $d = load_json("$root/src/i18n/$l.json");
  $T{$l} = $d;
}
die "в i18n нет английского\n" unless keys %{$T{en}} >= 300;
# текст ключа: рукописный перевод, иначе локализация игры; нет ни того ни другого — die
my (%GAME);   # GAME{lang}{key} — заполняется при разборе ftl.dat
# у артиллерии нет ключей system_artillery_*: имя в "artillery", описание в "tooltip_artillery"
my %KEY_ALIAS = (system_artillery_title => 'artillery', system_artillery_desc => 'tooltip_artillery');
sub t     {
  my ($l, $k) = @_;
  my $orig = $k;
  $k = $KEY_ALIAS{$k} if exists $KEY_ALIAS{$k};
  my $v;
  if (exists $T{$l}{$k}) { $v = $T{$l}{$k} }
  elsif (exists $GAME{$l}{$k}) { $v = $GAME{$l}{$k} }
  else { return undef }
  $v = ucfirst($v) if $orig eq 'system_artillery_title';   # в игре "the Artillery" — для заголовка поднимаем регистр
  return $v;
}
sub base  { my $k = shift; my $v = t('en', $k); return $v if defined $v; die "нет en-текста для $k\n" }


my @mods  = @{$mj->{modules}};
my @sects = @{$sj->{sectors}};
my @quests = @{$qj->{quests}};
my @augs  = @{$aj->{augments}};
my $types = $wj->{meta}{types};
my $tiers = $wj->{meta}{tiers};

my @w     = @{$wj->{weapons}};

die "В weapons.json ".scalar(@w)." записей, ожидалось 51\n" unless @w == 51;
for my $w (@w) {
  die "[$w->{id}] неизвестный тир $w->{tier}\n" unless exists $tiers->{$w->{tier}};
  die "[$w->{id}] неизвестный тип $w->{type}\n" unless exists $types->{$w->{type}};
  die "[$w->{id}] нет файла иконки $icons_dir/$w->{icon}\n" unless -f "$icons_dir/$w->{icon}";
}

# ---------- локализация игры: все языки ----------
print "Извлекаю локализации из ftl.dat (10 языков, один проход)...\n";
my %locall;   # lang => { key => text } — для встраивания в страницу
{
  # en хранится без атрибута language; остальные — language="XX"
  my $re = qr/<text name="([A-Za-z0-9_.\-]+)"(?:\s+language="([a-zA-Z\-]+)")?>([^<]{1,3000})/;
  my ($CHUNK, $OVER) = (64 * 1024 * 1024, 8192);
  open my $df, '<:raw', $dat or die "не читается ftl.dat: $!\n";
  my $tail = '';
  while (1) {
    my $got = read($df, my $buf, $CHUNK);
    die "ошибка чтения ftl.dat: $!\n" unless defined $got;
    last if $got == 0 && !length $tail;
    my $data = $tail . ($got ? $buf : '');
    while ($data =~ /$re/g) {
      my ($k, $lang, $v) = ($1, $2 // 'en', decode('UTF-8', $3));
      $locall{$lang}{$k} = $v unless exists $locall{$lang}{$k};
    }
    $tail = length($data) > $OVER ? substr($data, -$OVER) : $data;
    last if $got == 0;
  }
  close $df;
  # %GAME — игровая локализация, по ней решается и структура страницы, и fallback текста
  %GAME = map { $_ => $locall{$_} } @LANGS;
  my $n = scalar keys %{$GAME{en}};
  print "Локализация: $n строк (en)\n";
  die "слишком мало строк локализации\n" if $n < 3000;
  for my $l (@LANGS) { die "язык $l не найден в данных\n" unless keys %{$locall{$l}} >= 3000 }
}
# %game — en-локализация: наличие ключа здесь решает СТРУКТУРУ страницы (карточки, чипы, выборы)
my %game = %{$GAME{en}};

# ---------- сырой файл: события, textList, чертежи систем ----------
print "Разбираю события, чертежи систем...\n";
my $raw;
{
  open my $f, '<:raw', $dat or die $!; local $/; $raw = <$f>; close $f;
  die "ftl.dat подозрительно мал\n" unless length($raw) > 200_000_000;
}

my %textlist;
while ($raw =~ /<(textList|eventList)\s+name="([A-Za-z0-9_\-]+)"[^>]*>(.*?)<\/\1>/sg) {
  my ($n, $body) = ($2, $3);
  my @items;
  for my $sp (top_spans($body, 'event')) {                      # встроенные события-варианты
    my $blk = substr($body, $sp->[0], $sp->[1]);
    my ($tid) = $blk =~ /<text\b[^>]*?\bid="([A-Za-z0-9_\-]+)"/;
    my ($nm)  = $blk =~ /^<event\b[^>]*?\bname="([A-Za-z0-9_\-]+)"/;
    my ($w)   = $blk =~ /weight="(\d+)"/;
    push @items, { name => $nm, tid => $tid, body => $blk, w => $w // 1 };
  }
  my $residue = strip_top($body, 'event');
  while ($residue =~ /<(?:text|event)\b[^>]*?\b(?:id|load)="([A-Za-z0-9_\-]+)"([^>]*)>/g) {
    my ($w) = $2 =~ /weight="(\d+)"/;
    push @items, { id => $1, w => $w // 1 };
  }
  $textlist{$n} = \@items unless exists $textlist{$n};
}

my %evblock;
{
  my @stack;
  while ($raw =~ /(<event\b[^>]*?\/>|<event\b[^>]*>|<\/event\s*>)/g) {
    my $t = $1;
    if ($t =~ /^<\/event/) {                 # закрытие
      my $opened = pop @stack;
      if ($opened && defined $opened->{name} && !@stack) {
        my $end = pos $raw;
        $evblock{ $opened->{name} } = substr($raw, $opened->{start}, $end - $opened->{start})
          unless exists $evblock{ $opened->{name} };
      }
    } elsif ($t =~ /\/>\s*$/) {              # самозакрытый <event/> — пустой исход
    } else {                                  # открытие
      my ($name) = $t =~ /name="([A-Z0-9_]+)"/;
      push @stack, { name => $name, start => pos($raw) - length($t) };
    }
  }
}
my $nev = scalar keys %evblock;
print "Событий верхнего уровня: $nev\n";
die "события не найдены\n" if $nev < 300;

# ---------- цепочки квестов и полный пул событий секторов ----------
my (%quest_sources, %quest_targets);
for my $ename (keys %evblock) {
  while ($evblock{$ename} =~ /<quest event="([A-Z0-9_]+)"/g) {
    push @{$quest_sources{$1}}, $ename unless $ename eq $1;
    $quest_targets{$1} = 1;
  }
}

my (%pool, %pool_inline);
{
  my @queue;
  while ($raw =~ /<sectorDescription name="([A-Za-z0-9_\-]+)"(.*?)<\/sectorDescription>/sg) {
    my $body = $2;
    $body =~ s/<!--.*?-->//sg;
    push @queue, $1 for $body =~ /<event name="([A-Za-z0-9_\-]+)"\s+min=/g;
  }
  my %seen;
  while (my $n = shift @queue) {
    next if $seen{$n}++;
    $pool{$n} = 1;
    if (my $items = $textlist{$n}) {
      for my $it (@$items) {
        my $id = $it->{id} // $it->{name};
        next unless defined $id;
        push @queue, $id;
        $pool_inline{$id} = $it->{body} if defined $it->{body} && !exists $evblock{$id};
      }
    }
  }
}
printf "Событий в пуле секторов: %d\n", scalar keys %pool;

my %sys;
while ($raw =~ /<systemBlueprint name="([a-z_]+)"(.*?)<\/systemBlueprint>/sg) {
  my ($n, $b) = (lc $1, $2);
  my ($sp) = $b =~ /<startPower>(\d+)</;
  my ($mp) = $b =~ /<maxPower>(\d+)</;
  my $cost = 0; $cost += $1 for $b =~ /<level>(\d+)</g;
  $sys{$n} = { sp => $sp // 0, mp => $mp // 0, cost => $cost };
}
die "чертежи систем не найдены\n" unless keys %sys >= 10;

my %aug;
while ($raw =~ /<augBlueprint name="([A-Z0-9_]+)"(.*?)<\/augBlueprint>/sg) {
  my ($n, $b) = ($1, $2);
  my ($cost)  = $b =~ /<cost>(\d+)</;
  my ($rar)   = $b =~ /<rarity>(\d+)</;
  my ($etitle) = $b =~ /<title>([^<]+)<\/title>/;      # скрытые аугменты: инлайн-английский
  my ($edesc)  = $b =~ /<desc>([^<]+)<\/desc>/;
  $aug{$n} = { cost => $cost // 0, rarity => $rar // 0, en_title => $etitle, en_desc => $edesc };
}
die "чертежи аугментаций не найдены\n" unless keys %aug >= 30;
undef $raw;   # освободить память

# ---------- помощники ----------
sub esc { my $s = shift; $s =~ s/&/&amp;/g; $s =~ s/</&lt;/g; $s =~ s/>/&gt;/g; $s =~ s/"/&quot;/g; $s }
sub num { my $s = shift; $s =~ /^(\d+)(?:[.,](\d+))?/ ? "$1." . ($2 // 0) + 0 : 0 }

sub resolve_text_key {
  my $ref = shift;
  return $ref if exists $game{$ref};
  if (my $items = $textlist{$ref}) {
    for my $it (@$items) {
      my $k = $it->{id} // $it->{tid};
      return $k if defined $k && exists $game{$k};
    }
  }
  return undef;
}

sub event_text_key {
  my $e = shift;
  return "event_${e}_text" if exists $game{"event_${e}_text"};
  return "event_${e}_1_text" if exists $game{"event_${e}_1_text"};
  my $b = $evblock{$e};
  if (defined $b) {
    my $k = event_text_key_from_block($b);
    return $k if defined $k;
  }
  return undef;
}

# чип исхода: data-lk — ключ шаблона, data-ca — аргумент для подстановки в %s
sub chip_span {
  my ($key, $arg) = @_;
  my $ru = base($key);
  if (defined $arg && $ru =~ /%s/) { (my $a = $arg) =~ s/&/&amp;/g; $ru =~ s/%s/$a/ }
  return sprintf('<span data-lk="%s"%s>%s</span>', $key,
    defined $arg && $arg ne '' ? ' data-ca="' . esc($arg) . '"' : '', esc($ru));
}
sub name_chip {
  my ($prefix_key, $lk, $name) = @_;
  return chip_span($prefix_key) . sprintf('<span data-lk="%s">%s</span>', $lk, esc($name));
}

sub outcome_chips {
  my $sub = shift;
  my (@chips, %seen);
  my $add = sub { my $c = shift; return 0 if $seen{$c}++; push @chips, $c; return @chips < 8 };
  my %res = (scrap => ['chip_res_scrap', 'chip_loss_scrap'], fuel => ['chip_res_fuel', 'chip_loss_fuel'],
             missiles => ['chip_res_missiles', 'chip_loss_missiles'], droneparts => ['chip_res_drones', 'chip_loss_drones']);
  while ($sub =~ /<item type="(scrap|fuel|missiles|droneparts)" min="(-?\d+)" max="(-?\d+)"/g) {
    my ($keys, $mn, $mx) = ($res{$1}, $2 + 0, $3 + 0);
    my ($key, $arg) = ($mn < 0 || $mx < 0) ? ($keys->[1], abs($mn) == abs($mx) ? abs($mn) : abs($mn)."–".abs($mx))
                    : ($keys->[0], $mn == $mx ? $mn : "$mn–$mx");
    $add->(chip_span($key, $arg)) or return @chips;
  }
  while ($sub =~ /<weapon name="([A-Z0-9_]+)"/g) {
    next if $1 eq 'RANDOM' || !exists $game{"weapon_${1}_title"};
    $add->(name_chip('chip_weapon', "weapon_${1}_title", $game{"weapon_${1}_title"})) or return @chips;
  }
  while ($sub =~ /<drone name="([A-Za-z0-9_]+)"/g) {
    next if $1 eq 'RANDOM' || !exists $game{"drone_${1}_title"};
    $add->(name_chip('chip_drone', "drone_${1}_title", $game{"drone_${1}_title"})) or return @chips;
  }
  while ($sub =~ /<augment name="([A-Za-z0-9_]+)"/g) {
    next if $1 eq 'RANDOM' || !exists $game{"aug_${1}_title"};
    $add->(name_chip('chip_aug', "aug_${1}_title", $game{"aug_${1}_title"})) or return @chips;
  }
  if ($sub =~ /<crewMember/) {
    my ($n) = $sub =~ /<crewMember[^>]*amount="(\d+)"/;
    $add->(defined $n && $n > 1 ? chip_span('chip_crew_n', $n) : chip_span('chip_crew')) or return @chips;
  }
  $add->(chip_span('chip_ship')) or return @chips if $sub =~ /<ship\b/;
  $add->(chip_span('chip_quest')) or return @chips if $sub =~ /<quest\b/;
  if ($sub =~ /<damage[^>]*amount="(\d+)"/) { $add->(chip_span('chip_dmg', $1)) or return @chips }
  $add->(chip_span('chip_store')) or return @chips if $sub =~ /<store\b/;
  if ($sub =~ /<autoReward\b([^>]*)>([^<]*)</) {
    my ($attr, $cont) = ($1, $2);
    my ($lv) = $attr =~ /level="(\w+)"/i;
    my %lv = (MED => 'rlv_MED', MEDIUM => 'rlv_MED', HIGH => 'rlv_HIGH', LOW => 'rlv_LOW', RANDOM => 'rlv_RANDOM');
    my %cn = (standard => 'rcn_standard', scrap_only => 'rcn_scrap_only', stuff => 'rcn_stuff',
              weapon => 'rcn_weapon', fuel => 'rcn_fuel', drone => 'rcn_drone', fuel_only => 'rcn_fuel_only');
    my $lvk = $lv{$lv // ''} // 'rlv_RANDOM';
    my $cnk = $cn{lc($cont // '')} // 'rcn_standard';
    $add->(chip_span('chip_reward') . chip_span($lvk) . ' · ' . chip_span($cnk)) or return @chips;
  }
  return @chips;
}

# ---------- строки оружия ----------
my (%tierCount, @rows);
for my $w (sort {
    $tiers->{$a->{tier}} <=> $tiers->{$b->{tier}}
      || $types->{$a->{type}} <=> $types->{$b->{type}}
      || $a->{power} <=> $b->{power}
      || $a->{en} cmp $b->{en}
  } @w) {
  my $t = $w->{tier};
  $tierCount{$t}++;
  my $tip = esc($game{"weapon_$w->{id}_desc"} . "\n" . $game{"weapon_$w->{id}_tooltip"});
  my $cost = $w->{cost};
  my $priceNum = $cost->{scrap} // 0;
  # цена: число лома, «только старт» — ключ ui_pricestart
  my $priceMain = exists $cost->{scrap} ? esc($cost->{scrap})
    : sprintf('<span data-lk="ui_pricestart">%s</span>', esc(base('ui_pricestart')));
  # подпись под ценой: редкость или способ получения
  my $priceSub = exists $cost->{rarity}
      ? '<small><span data-lk="ui_rarity">' . esc(base('ui_rarity')) . '</span> ' . $cost->{rarity} . '</small>'
    : exists $cost->{source} && $cost->{source} eq 'crystal'
      ? '<small data-lk="ui_hidden_crystal">' . esc(base('ui_hidden_crystal')) . '</small>'
    : exists $cost->{source} && $cost->{source} eq 'rock'
      ? '<small data-lk="ui_rock_sectors_only">' . esc(base('ui_rock_sectors_only')) . '</small>'
    : '';
  # серая подпись — общепринятое английское название; скрывается (класс dup), если совпадает
  # с английским названием из игры
  my $dup = t('en', "weapon_$w->{id}_title") eq $w->{en} ? ' dup' : '';
  push @rows, sprintf(
    '<tr data-tier="%s" data-type="%s" data-power="%d" data-charge="%s" data-price="%d">'
    . '<td><span class="badge t%s">%s</span></td>'
    . '<td title="%s" data-lkt="weapon_%s_desc|weapon_%s_tooltip"><div class="wname"><img src="%s" alt="%s"><div><span class="loc" data-lk="weapon_%s_title">%s</span><span class="en%s">%s</span></div></div></td>'
    . '<td class="type" data-lk="type_%s">%s</td>'
    . '<td class="num">%d<small>⚡</small></td>'
    . '<td class="num" data-lk="w_%s_charge">%s</td>'
    . '<td data-lk="w_%s_damage">%s</td>'
    . '<td class="price">%s%s</td>'
    . '<td class="note" data-lk="w_%s_note">%s</td>'
    . '</tr>',
    $t, $w->{type}, $w->{power}, $w->{charge}, $priceNum,
    $t, $t,
    $tip,
    $w->{id}, $w->{id},
    'ICON_'.$w->{icon}, esc($w->{en}),
    $w->{id}, esc(base("weapon_$w->{id}_title")), $dup, esc($w->{en}),
    $w->{type}, esc(base("type_$w->{type}")),
    $w->{power},
    $w->{id}, esc(base("w_$w->{id}_charge")),
    $w->{id}, esc(base("w_$w->{id}_damage")),
    $priceMain, $priceSub,
    $w->{id}, esc(base("w_$w->{id}_note")),
  );
}

# ---------- строки модулей ----------
my @mrows;
for my $m (sort { $tiers->{$a->{tier}} <=> $tiers->{$b->{tier}} || $a->{id} cmp $b->{id} } @mods) {
  my $id = $m->{id};
  my $title = base("system_${id}_title");   # артиллерия: ключ-алиас внутри t()
  my $desc  = t('en', "system_${id}_desc") // '';
  my $st = $sys{$id} or die "нет чертежа системы $id\n";
  my $sub = t('en', "system_${id}_title") // '';   # серая подпись: en-название вместо служебного id
  my $dup = $sub eq $title ? ' dup' : '';
  push @mrows, sprintf(
    '<tr class="modrow"><td><span class="badge t%s">%s</span></td>'
    . '<td title="%s" data-lkt="system_%s_desc"><div class="wname"><div><span class="loc" data-lk="system_%s_title">%s</span><span class="en%s">%s</span></div></div></td>'
    . '<td class="type" data-lk="%s">%s</td>'
    . '<td class="num">%d → %d<small>⚡</small></td>'
    . '<td class="num">%s</td>'
    . '<td class="upg">%s</td>'
    . '<td class="note" data-lk="m_%s_note">%s</td></tr>',
    $m->{tier}, $m->{tier},
    esc($desc),
    $id, $id, esc($title), $dup, esc($sub),
    $m->{kind} eq 'system' ? ('kind_system', esc(base('kind_system'))) : ('kind_subsystem', esc(base('kind_subsystem'))),
    $st->{sp}, $st->{mp},
    $st->{cost} > 0
      ? $st->{cost} . '<small><span data-lk="ui_scrap">' . esc(base('ui_scrap')) . '</span></small>'
      : '—',
    do {
      my $upg = ''; my $ui = 0;
      for my $i (1 .. ($m->{upgrade_lines} // 0)) { $ui++; $upg .= sprintf('<div data-lk="m_%s_upg_%d">%s</div>', $id, $ui, esc(base("m_${id}_upg_$ui"))) }
      $upg
    },
    $id, esc(base("m_${id}_note")),
  );
}

# ---------- строки аугментаций (вкладка «Модули») ----------
my @arows;
for my $a (sort { $tiers->{$a->{tier}} <=> $tiers->{$b->{tier}} || $a->{id} cmp $b->{id} } @augs) {
  my $id = $a->{id};
  my $ab = $aug{$id} or die "нет чертежа аугментации $id\n";
  my $title = base("aug_${id}_title");   # скрытые аугменты: текст в i18n, остальные — из игры
  my $desc  = t('en', "aug_${id}_desc") // '';
  my $price = $ab->{rarity} > 0
    ? $ab->{cost} . '<small><span data-lk="ui_scrap">' . esc(base('ui_scrap')) . '</span> · <span data-lk="ui_rarity">' . esc(base('ui_rarity')) . '</span> ' . $ab->{rarity} . '</small>'
    : '<span data-lk="ui_event_start">' . esc(base('ui_event_start')) . '</span>';
  push @arows, sprintf(
    '<tr class="augrow" data-tier="%s"><td><span class="badge t%s">%s</span></td>'
    . '<td title="%s" data-lkt="aug_%s_desc"><div class="wname"><div><span class="loc" data-lk="aug_%s_title">%s</span></div></div></td>'
    . '<td class="note" data-lk="aug_%s_desc">%s</td>'
    . '<td class="num">%s</td>'
    . '<td class="note" data-lk="a_%s_note">%s</td></tr>',
    $a->{tier}, $a->{tier}, $a->{tier},
    esc($desc),
    $id, $id, esc($title),
    $id, length($desc) ? esc($desc) : '—',
    $price,
    $id, esc(base("a_${id}_note")),
  );
}

# ---------- строки секторов ----------
sub diff_color { my $d = shift; return $d <= 2 ? 'd-easy' : $d <= 4 ? 'd-mid' : $d <= 6 ? 'd-hard' : 'd-brutal' }
my %sec_icon;
for my $s (@sects) {
  my $p = "$icons_dir/sector_$s->{id}.png";
  die "нет иконки сектора $p — запустите src/tools/make_sector_icons.ps1\n" unless -f $p;
  open my $f, '<:raw', $p or die $!; local $/; my $png = <$f>; close $f;
  $sec_icon{$s->{id}} = 'data:image/png;base64,' . encode_base64($png, '');
}
my @srows;
for my $s (sort { $a->{diff} <=> $b->{diff} } @sects) {
  my $name = base("sectorname_$s->{id}");
  push @srows, sprintf(
    '<tr data-diff="%d" data-tag="%s"><td><span class="badge %s">%d/8</span></td>'
    . '<td><div class="wname"><img src="%s" alt="" class="sicon"><div><span class="loc" data-lk="sectorname_%s">%s</span></div></div></td>'
    . '<td class="type" data-lk="tag_%s">%s</td>'
    . '<td class="note" data-lk="sec_%s_desc">%s</td></tr>',
    $s->{diff}, esc($s->{tag}), diff_color($s->{diff}), $s->{diff},
    $sec_icon{$s->{id}}, $s->{id}, esc($name), $s->{tag}, esc(base("tag_$s->{tag}")), $s->{id}, esc(base("sec_$s->{id}_desc")),
  );
}

# ---------- карточки квестов ----------
# Карта источников (кто ставит маркер) и целей вычислена выше, при пуле событий
my %carded;

sub event_text_key_from_block {
  my $b = shift;
  if ($b =~ /<textList\s+name="([A-Za-z0-9_\-]+)"/) { my $r = resolve_text_key($1); return $r if defined $r }
  if ($b =~ /<text\s+(?:load|id)="([A-Za-z0-9_\-]+)"\s*\/>/) { my $r = resolve_text_key($1); return $r if defined $r }
  return undef;
}

sub top_spans {
  my ($text, $tag) = @_;
  my (@spans, @stack);
  while ($text =~ /(<$tag\b[^>]*?\/>|<$tag\b[^>]*>|<\/$tag\s*>)/g) {
    my $t = $1;
    if ($t =~ /^<\/$tag/) {
      my $s = pop @stack;
      push @spans, [$s, pos($text) - $s] if defined $s && !@stack;
    } elsif ($t =~ /\/>\s*$/) {
    } else { push @stack, pos($text) - length($t) }
  }
  return @spans;
}

sub split_blocks {
  my ($text, $tag) = @_;
  return map { substr($text, $_->[0], $_->[1]) } top_spans($text, $tag);
}

sub strip_top {
  my ($text, $tag) = @_;
  my $out = ''; my $pos = 0;
  for my $sp (top_spans($text, $tag)) { $out .= substr($text, $pos, $sp->[0] - $pos); $pos = $sp->[0] + $sp->[1] }
  $out .= substr($text, $pos);
  return $out;
}

sub choice_key_of {
  my ($root, $ch, $ci, $prefix) = @_;
  if ($ch =~ /<text\s+id="([A-Za-z0-9_\-]+)"\s*\/>/)  { return $1 if exists $game{$1} }
  if ($ch =~ /<text\s+load="([A-Za-z0-9_\-]+)"\s*\/>/) { return $1 if exists $game{$1} }
  if (!defined $prefix) {
    my $fb = "event_${root}_c${ci}_choice";
    return $fb if exists $game{$fb};
  }
  return undef;
}

sub render_event_node {
  my ($block, $depth, $root, $prefix, $skip_text) = @_;
  my $out = '';
  if (!$skip_text) {
    my $tk = event_text_key_from_block($block);
    my $t = defined $tk ? $game{$tk} : undef;
    $out .= defined $tk
      ? sprintf('<div class="qevtext" data-lk="%s">%s</div>', $tk, esc($t))
      : '<div class="qevtext">' . esc($t) . '</div>'
      if defined $t && length $t;
  }
  # исходы на этом уровне: тело события без его выборов
  my $body = strip_top($block, 'choice');
  my @chips = outcome_chips($body);
  $out .= '<div class="qchips">' . join('', @chips) . '</div>' if @chips;
  my @choices = split_blocks($block, 'choice');
  return $out unless @choices && $depth < 3;
  my $ci = 0;
  my $lis = '';
  for my $ch (@choices) {
    $ci++;
    my $blue = ($ch =~ /^<choice[^>]*require=/) ? 1 : 0;
    my $ck = choice_key_of($root, $ch, $ci, $depth ? $prefix : undef);
    my $ctext = defined $ck ? $game{$ck} : undef;
    if (!defined $ctext || !length $ctext) { $ck = 'ui_act'; $ctext = base('ui_act') }
    my $inner = '';
    if ($depth < 3) {
      for my $sp (top_spans($ch, 'event')) {                     # полные вложенные события
        my $blk = substr($ch, $sp->[0], $sp->[1]);
        $inner .= render_event_node($blk, $depth + 1, $root, ($prefix ? "$prefix." : '') . $ci, 0);
      }
      my $residue = strip_top($ch, 'event');                     # самозакрытые <event load="X"/>
      my %seen_load;
      for my $ln ($residue =~ /<event\b[^>]*?\bload="([A-Za-z0-9_\-]+)"\s*\/>/g) {
        next if $seen_load{$ln}++;
        if (exists $evblock{$ln}) {
          $inner .= render_event_node($evblock{$ln}, $depth + 1, $ln, undef, 0);
        } elsif (my $vars = $textlist{$ln}) {
          # случайный выбор из списка: шансы равны весам (в ванилле обычно 1/N)
          my $sum = 0; $sum += $_->{w} for @$vars;
          my $vr = '';
          for my $v (@$vars) {
            my $p = $sum ? int($v->{w} * 1000 / $sum + 0.5) / 10 : 100;
            my $piece = '';
            if (exists $v->{body}) {                             # встроенное событие-вариант
              my $tt = defined $v->{tid} ? $game{$v->{tid}} : undef;
              $piece .= defined($v->{tid}) && exists $game{$v->{tid}}
                ? sprintf('<div class="qevtext" data-lk="%s">%s</div>', $v->{tid}, esc($tt))
                : '<div class="qevtext">' . esc($tt) . '</div>'
                if defined $tt && length $tt;
              my @ch = outcome_chips($v->{body});
              $piece .= '<div class="qchips">' . join('', @ch) . '</div>' if @ch;
            } elsif (exists $evblock{$v->{id}}) {
              $piece = render_event_node($evblock{$v->{id}}, $depth + 1, $v->{id}, undef, 0);
            } elsif (exists $game{$v->{id}}) {
              $piece = sprintf('<span data-lk="%s">%s</span>', $v->{id}, esc($game{$v->{id}}));
            }
            next unless $piece =~ /\S/;
            $vr .= sprintf('<div class="qvar"><span class="pct">%.5s%%</span>%s</div>', $p, $piece);
          }
          $inner .= '<div class="qrand">' . $vr . '</div>' if $vr;
        } else {
          my $rk = resolve_text_key("${ln}_text") // resolve_text_key($ln);
          my $r = defined $rk ? $game{$rk} : undef;
          $inner .= defined $rk
            ? sprintf('<div class="qevtext" data-lk="%s">%s</div>', $rk, esc($r))
            : '<div class="qevtext">' . esc($r) . '</div>'
            if defined $r;
        }
      }
    } else {
      # глубже 3 уровней — исходы всей ветки одной сводкой
      my @deep = outcome_chips($ch);
      $inner .= '<div class="qchips">' . join('', @deep) . '</div>' if @deep;
    }
    $lis .= sprintf('<li><div class="qchoice%s"%s>%s</div>%s</li>',
      $blue ? ' blue' : '',
      defined $ck ? ' data-lk="' . $ck . '"' : '',
      esc($ctext), $inner);
  }
  $out .= '<ol class="qchoices">' . $lis . '</ol>' if $lis;
  return $out;
}

my @qcards;
my $no_text = 0;
for my $q (@quests) {
  my $id = $q->{id};
  my @srcs = sort @{$quest_sources{$id} // []};   # порядок хэша случайный — фиксируем
  my $src = @srcs ? $srcs[0] : $id;
  my $src_key = event_text_key($src);
  my $src_text = defined $src_key ? $game{$src_key} : undef;
  my ($dst_key, $dst_text) = (undef, undef);
  if ($src ne $id) {
    $dst_key = event_text_key($id);
    $dst_text = defined $dst_key ? $game{$dst_key} : undef;
  }
  if ((!defined $src_text || !length $src_text) && defined $dst_text) {
    ($src, $src_key, $src_text) = ($id, $dst_key, $dst_text);
    ($dst_key, $dst_text) = (undef, undef);
  }
  if (!defined $src_text || !length $src_text) {
    $no_text++; print "  [!] нет текста для квеста $id (источник $src)\n";
    $src_text = base('ui_notext');
    $src_key = 'ui_notext';
  }
  my $body = defined $src_key
    ? sprintf('<div class="qbody" data-lk="%s">%s</div>', $src_key, esc($src_text))
    : '<div class="qbody">' . esc($src_text) . '</div>';
  if (defined $dst_text && length $dst_text && $dst_text ne $src_text) {
    $body .= defined $dst_key
      ? sprintf('<div class="qlabel" data-lk="ui_finale">%s</div><div class="qbody" data-lk="%s">%s</div>', esc(base('ui_finale')), $dst_key, esc($dst_text))
      : '<div class="qlabel" data-lk="ui_finale">' . esc(base('ui_finale')) . '</div><div class="qbody">' . esc($dst_text) . '</div>';
  }
  my $tree = '';
  $tree = render_event_node($evblock{$src}, 0, $src, undef, 1) if defined $evblock{$src};
  $carded{$src} = 1;
  my $kind = $q->{kind} // 'event';
  my $kcls = $kind eq 'quest' ? 'kq' : 'ke';
  my $title = base("q_$q->{id}_title");
  push @qcards, sprintf(
    '<div class="qcard" data-kind="%s"><div class="qtitle"><span class="qkind %s" data-lk="%s">%s</span><span data-lk="q_%s_title">%s</span></div><div class="qtext">%s</div>%s</div>',
    esc($kind), $kcls, $kcls eq 'kq' ? 'kind_q' : 'kind_e', esc(base($kcls eq 'kq' ? 'kind_q' : 'kind_e')), $q->{id}, esc($title), $body, $tree
  );
}

# ---------- авто-карточки: остальные события пула секторов ----------
sub auto_title_from {
  my ($txt, $max) = @_;
  return '' unless defined $txt && length $txt;
  (my $s = $txt) =~ s/\s+/ /g;
  my ($first) = $s =~ /^([^.!?…]{3,}?[.!?…])(\s|$)/;
  $first = defined $first ? $1 : $s;
  $first =~ s/[.!?…]\s*$//;
  if (length($first) > $max) {
    (my $cut = substr($first, 0, $max)) =~ s/\s+\S*\z//;
    $first = $cut;
  }
  $first =~ s/[\s,;:–—-]+\z//;
  return $first;
}

my %auto_title;
for my $src (keys %pool) {
  next if $carded{$src};
  next if $src =~ /^(NOTHING_|STORE_|START_BEACON|TUTORIAL)/;
  next unless $evblock{$src} || $pool_inline{$src};
  my $sk = event_text_key($src);
  next unless defined $sk;
  # авторский заголовок, иначе — авто-вывод из en-текста события (запасной вариант)
  my $title = exists $T{en}{"q_${src}_title"} ? $T{en}{"q_${src}_title"} : auto_title_from($game{$sk}, 48);
  next unless length $title;
  $auto_title{$src} = $title;
}

for my $src (sort { $auto_title{$a} cmp $auto_title{$b} || $a cmp $b } keys %auto_title) {
  my $blk = $evblock{$src} // $pool_inline{$src};
  my $sk = event_text_key($src);
  my $kind = ($quest_sources{$src} || $quest_targets{$src}) ? 'quest' : 'event';
  my $kcls = $kind eq 'quest' ? 'kq' : 'ke';
  my $body = sprintf('<div class="qbody" data-lk="%s">%s</div>', $sk, esc($game{$sk}));
  my $tree = render_event_node($blk, 0, $src, undef, 1);
  push @qcards, sprintf(
    '<div class="qcard" data-kind="%s"><div class="qtitle"><span class="qkind %s" data-lk="%s">%s</span><span data-lk="q_%s_title">%s</span></div><div class="qtext">%s</div>%s</div>',
    esc($kind), $kcls, $kcls eq 'kq' ? 'kind_q' : 'kind_e', esc(base($kcls eq 'kq' ? 'kind_q' : 'kind_e')), $src, esc($auto_title{$src}), $body, $tree
  );
}
printf "Авто-карточек из пула: %d (всего карточек %d)\n", scalar(keys %auto_title), scalar(@quests) + scalar(keys %auto_title);
die "слишком много квестов без текста: $no_text\n" if $no_text > 2;

# ---------- иконки ----------
my %icon64;
for my $w (@w) {
  next if exists $icon64{$w->{icon}};
  open my $if, '<:raw', "$icons_dir/$w->{icon}" or die $!;
  local $/; my $png = <$if>; close $if;
  die "$w->{icon}: не PNG\n" unless substr($png, 0, 8) eq "\x89PNG\r\n\x1a\n";
  $icon64{$w->{icon}} = 'data:image/png;base64,' . encode_base64($png, '');
}
for (@rows) { s/ICON_([A-Za-z0-9&.,_\-]+)/$icon64{$1} ? $icon64{$1} : die "нет иконки $1"/ge }

# favicon: иконка из FTLGame.exe (см. make_favicon.ps1), инлайн data-URI
my $favicon = do {
  open my $ff, '<:raw', "$icons_dir/favicon.png"
    or die "нет $icons_dir/favicon.png — запустите: pwsh src/tools/make_favicon.ps1 <корень>\n";
  local $/; my $png = <$ff>; close $ff;
  die "favicon.png: не PNG\n" unless substr($png, 0, 8) eq "\x89PNG\r\n\x1a\n";
  my ($fw, $fh) = unpack('NN', substr($png, 16, 8));   # IHDR: ширина/высота big-endian
  die "favicon.png: ожидался 64x64, получено ${fw}x${fh}\n" unless $fw == 64 && $fh == 64;
  'data:image/png;base64,' . encode_base64($png, '');
};

# ---------- HTML ----------
my $typesJs = join ',', map { sprintf '%s:%d', $_, $types->{$_} } sort { $types->{$a} <=> $types->{$b} } keys %$types;
my $typeBtns = join '', map {
  sprintf('<option value="%s" data-lk="type_%s">%s</option>', $_, $_, esc(base("type_$_")))
} sort { $types->{$a} <=> $types->{$b} } keys %$types;

# ---------- HTML: шаблон + подстановка строк и текстов ----------
my $html = load_text("$root/src/template.html");
$html =~ s/__WROWS__/join "\n", @rows/e;
$html =~ s/__MROWS__/join "\n", @mrows/e;
$html =~ s/__AROWS__/join "\n", @arows/e;
$html =~ s/__SROWS__/join "\n", @srows/e;
$html =~ s/__QCARDS__/join "\n", @qcards/e;
$html =~ s/__TYPES__/$typesJs/;

# ---------- встроенная локализация ----------
# Рукописный словарь интерфейса встраивается ЦЕЛИКОМ (условные и JS-only ключи вроде
# ui_doc_title не должны молча выпадать), предметные и игровые ключи — только используемые.
my %used;
$used{$1} = 1 while $html =~ /data-l(?:k|kt|ph|h)="([^"]+)"/g;
my %usedparts = map { my @p = split /\|/; map { $_ => 1 } @p } keys %used;
my %LOCS;
my @UI_PREFIX = qw(ui_ chip_ rlv_ rcn_ kind_ tag_ type_);
for my $l (@LANGS) {
  for my $k (keys %{$T{$l}}) {
    next unless grep { index($k, $_) == 0 } @UI_PREFIX;   # интерфейс — целиком
    $LOCS{$l}{$k} = $T{$l}{$k};
  }
  for my $k (keys %usedparts) {
    next if grep { index($k, $_) == 0 } @UI_PREFIX;       # уже вложено выше
    my $v = t($l, $k);
    $LOCS{$l}{$k} = $v if defined $v;
  }
}
# проверка полноты: у каждого используемого ключа должен быть en-текст (иначе fallback пуст)
my @noen = grep { !defined t('en', $_) } sort keys %usedparts;
die "нет английского текста для ключей: " . join(', ', @noen) . "\n" if @noen;
# предупреждение: рукописный текст затирает игровой (ожидаются только type_bomb/crystal/ion)
for my $k (sort keys %{$T{en}}) {
  next unless grep { index($k, $_) == 0 } @UI_PREFIX;
  print "  [!] i18n затирает игровой текст: $k\n" if exists $game{$k} && $T{en}{$k} ne $game{$k};
}
my $locsJson = JSON::PP->new->canonical->encode(\%LOCS);
$locsJson =~ s/</\\u003c/g;   # страховка от </script> в текстах

# ---------- селект переключателя языка: флаг текущего языка + код EN, DE, RU…
my %FLAG_CODE = (en => 'EN', de => 'DE', es => 'ES', fr => 'FR', it => 'IT', ja => 'JA',
                 pl => 'PL', pt => 'PT', ru => 'RU', 'zh-Hans' => 'ZH');
my %FLAG_SVG = (
  en => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='12' fill='#012169'/><path d='M0 0L18 12M18 0L0 12' stroke='#fff' stroke-width='2.4'/><path d='M0 0L18 12M18 0L0 12' stroke='#C8102E' stroke-width='1'/><path d='M9 0V12M0 6H18' stroke='#fff' stroke-width='4'/><path d='M9 0V12M0 6H18' stroke='#C8102E' stroke-width='2.4'/></svg>",
  de => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='4' fill='#000'/><rect y='4' width='18' height='4' fill='#DD0000'/><rect y='8' width='18' height='4' fill='#FFCE00'/></svg>",
  es => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='12' fill='#AA151B'/><rect y='3' width='18' height='6' fill='#F1BF00'/></svg>",
  fr => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='12' fill='#fff'/><rect width='6' height='12' fill='#002654'/><rect x='12' width='6' height='12' fill='#CE1126'/></svg>",
  it => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='12' fill='#fff'/><rect width='6' height='12' fill='#009246'/><rect x='12' width='6' height='12' fill='#CE2B37'/></svg>",
  ja => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='12' fill='#fff'/><circle cx='9' cy='6' r='3.4' fill='#BC002D'/></svg>",
  pl => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='6' fill='#fff'/><rect y='6' width='18' height='6' fill='#DC143C'/></svg>",
  pt => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='12' fill='#009B3A'/><polygon points='9,1.5 16,6 9,10.5 2,6' fill='#FEDF00'/><circle cx='9' cy='6' r='2.2' fill='#002776'/></svg>",
  ru => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='4' fill='#fff'/><rect y='4' width='18' height='4' fill='#0039A6'/><rect y='8' width='18' height='4' fill='#D52B1E'/></svg>",
  'zh-Hans' => "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12'><rect width='18' height='12' fill='#DE2910'/><polygon points='4.5,3 5.21,5.03 7.35,5.07 5.64,6.37 6.26,8.43 4.5,7.2 2.74,8.43 3.36,6.37 1.65,5.07 3.79,5.03' fill='#FFDE00'/></svg>",
);
my %flaguri;
for my $l (@LANGS) {
  my $svg = $FLAG_SVG{$l};
  $svg =~ s/#/%23/g;
  $svg =~ s/ /%20/g;
  $flaguri{$l} = 'data:image/svg+xml,' . $svg;
}
my $langopts = join '', map {
  sprintf('<button type="button" class="langopt" role="option" data-lang="%s"><img src="%s" alt="">%s</button>',
    esc($_), $flaguri{$_}, $FLAG_CODE{$_})
} @LANGS;
my $langcodes = JSON::PP->new->canonical->encode(\%FLAG_CODE);
my $flagsJson = JSON::PP->new->canonical->encode(\%flaguri);
$html =~ s/__LANGFLAG_EN__/$flaguri{en}/;
$html =~ s/__LOCJSON__/$locsJson/;
$html =~ s/__FLAGSJSON__/$flagsJson/;
$html =~ s/__LANGCODES__/$langcodes/;
$html =~ s/__LANGOPTS__/$langopts/;
$html =~ s/__TYPEOPTS__/$typeBtns/;
$html =~ s/__FAVICON__/$favicon/;
# тексты базового языка: __L:ключ__ — экранированный, __H:ключ__ — HTML (ссылки в подвале)
$html =~ s{__L:([A-Za-z0-9_]+)__}{ esc(base($1)) }ge;
$html =~ s{__H:([A-Za-z0-9_]+)__}{ base($1) }ge;
die "в HTML остались неразобранные плейсхолдеры\n" if $html =~ /__[A-Z][A-Z_:a-z]+__/;

# ---------- проверки перед записью ----------
my $tr_count = () = $html =~ /<tr data-tier=/g;
my $img_count = () = $html =~ /alt="[A-Za-z]/g;          # оружейные иконки: alt = англ. название
my $sec_img = () = $html =~ /class="sicon"/g;                   # кружки секторов
die "строк оружия в таблице $tr_count, ожидалось 51\n" unless $tr_count == 51;
die "иконок оружия $img_count, ожидалось 51\n" unless $img_count == 51;
die "иконок секторов $sec_img, ожидалось 19\n" unless $sec_img == 19;
my $uniq = scalar keys %icon64;
die "уникальных иконок $uniq, ожидалось 41\n" unless $uniq == 41;
my $m_count = () = $html =~ /<tr class="modrow">/g;
die "строк модулей $m_count, ожидалось ".scalar(@mods)."\n" unless $m_count == scalar @mods;
my $a_count = () = $html =~ /<tr class="augrow" data-tier=/g;
die "строк аугментаций $a_count, ожидалось ".scalar(@augs)."\n" unless $a_count == scalar @augs;
my $s_count = () = $html =~ /class="badge d-(?:easy|mid|hard|brutal)"/g;
die "строк секторов $s_count, ожидалось ".scalar(@sects)."\n" unless $s_count == scalar @sects;
my $q_count = () = $html =~ /class="qcard"/g;
my $q_expect = scalar(@quests) + scalar(keys %auto_title);
die "карточек квестов $q_count, ожидалось $q_expect\n" unless $q_count == $q_expect;
my $lk_count = () = $html =~ /data-lk(?:t)?="/g;
die "атрибутов локализации $lk_count, подозрительно мало\n" if $lk_count < 300;
my $en_keys = scalar keys %{$LOCS{en}};
my $ru_keys = scalar keys %{$LOCS{ru}};
die "в LOCS.en всего $en_keys ключей\n" unless $en_keys >= 300;
die "в LOCS.ru всего $ru_keys ключей\n" unless $ru_keys >= 300;

# статика (без <script>) должна быть на базовом языке: кириллица/CJK снаружи — ошибка
{
  my ($pre) = $html =~ /\A(.*?)<script>/s;
  if ($pre =~ /([\x{0400}-\x{04FF}\x{3000}-\x{9FFF}\x{FF00}-\x{FFEF}]+)/) {
    (my $ctx = $pre) =~ s/.*?(.{0,60}\Q$1\E.{0,60}).*/$1/s;
    die "не-латинский текст в статике вне <script>: [$1] рядом с: …$ctx…\n";
  }
}

for my $w (@w) {
  my $title = base("weapon_$w->{id}_title");
  my $c = () = $html =~ m{\Q>$title</span>\E}g;
  die "название не попало в HTML: [$w->{id}]\n" unless $c >= 1;
}
for my $m (@mods) {
  my $title = base("system_$m->{id}_title");
  my $c = () = $html =~ m{\Q>$title</span>\E}g;
  die "название модуля не попало в HTML: [$m->{id}]\n" unless $c >= 1;
}
for my $s (@sects) {
  my $t = base("sectorname_$s->{id}");
  die "название сектора не попало в HTML: [$s->{id}]\n" unless index($html, $t) >= 0;
}
for my $a (@augs) {
  my $t = base("aug_$a->{id}_title");
  die "название аугментации не попало в HTML: [$a->{id}]\n" unless index($html, esc($t)) >= 0;
}
for my $q (@quests) {
  my $t = base("q_$q->{id}_title");
  die "заголовок квеста не попал в HTML: [$q->{id}]\n" unless index($html, esc($t)) >= 0;
}

open my $hf, '>:raw', "$root/index.html" or die $!;
print {$hf} encode('UTF-8', $html); close $hf;
print "OK: $root/index.html (" . (-s "$root/index.html") . " байт; оружие 51, системы ".scalar(@mods).", модули ".scalar(@augs).", секторы ".scalar(@sects).", квесты ".scalar(@quests)."; локализация ".scalar(keys %LOCS)." яз., ключей en $en_keys)\n";
