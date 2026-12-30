#!/usr/bin/perl
# Собирает index.html: вкладки «Оружие», «Системы», «Модули» (аугментации), «Секторы», «Квесты».
# Локализация: 10 языков игры, переключатель на странице (по умолчанию en, запоминается).
# Русские названия/описания/тексты извлекаются из локализации игры (ftl.dat).
# Использование: perl build.pl <папка-проекта> <путь-к-ftl.dat>
use strict;
use warnings;
use utf8;                 # исходник в UTF-8: русские литералы — строки-символы, а не байты
use JSON::PP;
use MIME::Base64 qw(encode_base64);
use Encode qw(decode encode);
binmode STDOUT, ':encoding(UTF-8)';

my ($proj, $dat) = @ARGV;
defined $proj && defined $dat or die "Использование: perl build.pl <папка-проекта> <ftl.dat>\n";
my $icons_dir = "$proj/icons";

# ---------- данные из JSON ----------
sub load_json { my $p = shift; open my $f, '<:raw', $p or die "нет $p: $!\n"; local $/; my $d = <$f>; close $f; return JSON::PP::decode_json($d) }
my $wj  = load_json("$proj/weapons.json");
my $mj  = load_json("$proj/modules.json");
my $sj  = load_json("$proj/sectors.json");
my $qj  = load_json("$proj/quests.json");
my $aj  = load_json("$proj/augments.json");

# ---------- переводы авторского текста и интерфейса ----------
my %T;   # lang => { key => text }
for my $f ("$proj/i18n_ui.json", "$proj/i18n_en.json", "$proj/i18n_de.json", "$proj/i18n_es.json",
           "$proj/i18n_fr.json", "$proj/i18n_it.json", "$proj/i18n_ja.json", "$proj/i18n_pl.json",
           "$proj/i18n_pt.json", "$proj/i18n_zh.json") {
  die "нет файла $f\n" unless -f $f;
  my $d = load_json($f);
  for my $l (keys %$d) { $T{$l}{$_} = $d->{$l}{$_} for keys %{$d->{$l}} }
}
die "в i18n нет английского\n" unless keys %{$T{en}} >= 300;
sub tr_ru { my $k = shift; return $T{ru}{$k} // die "нет ru-текста для $k\n" }

# ---------- механический перевод зарядки и урона оружия ----------
my %CH_SUF  = (en => 's', de => ' s', es => 's', fr => ' s', it => 's', pl => ' s', pt => 's', ja => '秒', 'zh-Hans' => '秒');
my %CH_LOAD = (en => '/charge', de => '/Ladung', es => '/carga', fr => '/charge', it => '/carica', pl => '/ładunek', pt => '/carga', ja => '/チャージ', 'zh-Hans' => '/充能');
sub tr_charge {
  my ($lang, $s) = @_;
  return $s unless $CH_SUF{$lang};
  $s =~ s/ с\/заряд/$CH_LOAD{$lang}/g;
  $s =~ s/ с/$CH_SUF{$lang}/g;
  return $s;
}
my @DMG_COMMON = (
  ['пробивает 1 щит', 'пробивает 1 щит'],
);
my %DMG = (
  de => [['пробивает 1 щит','durchschlägt 1 Schild'],['(×2 по пустым)','(×2 gegen leere Räume)'],
         ['блокирует отсек','blockiert einen Raum'],['урона экипажу','Schaden an Besatzung'],
         ['лечение экипажа','heilt Besatzung'],['ремонт системы','repariert ein System'],
         ['оглушение','Betäubung'],['осколков','Splitter'],['ур.','Schaden.'],
         ['/отсек','/Raum'],[' сист.',' Sys.'],[' экип.',' Bes.'],
         ['· 1 ракета','· 1 Rakete'],['иона','Ionen'],['ион','Ion'],
         ['пробоина','Riss'],['поджог','setzt in Brand'],['пожар','Brand']],
  es => [['пробивает 1 щит','atraviesa 1 escudo'],['(×2 по пустым)','(×2 a salas vacías)'],
         ['блокирует отсек','bloquea una sala'],['урона экипажу','de daño a la tripulación'],
         ['лечение экипажа','cura a la tripulación'],['ремонт системы','repara un sistema'],
         ['оглушение','aturdimiento'],['осколков','perdigones'],['ур.','daño'],
         ['/отсек','/sala'],[' сист.',' sist.'],[' экип.',' trip.'],
         ['· 1 ракета','· 1 misil'],['иона','iones'],['ион','ion'],
         ['пробоина','brecha'],['поджог','incendia'],['пожар','incendio']],
  fr => [['пробивает 1 щит','perce 1 bouclier'],['(×2 по пустым)','(×2 contre salles vides)'],
         ['блокирует отсек','verrouille une salle'],['урона экипажу','dégâts à l\'équipage'],
         ['лечение экипажа','soigne l\'équipage'],['ремонт системы','répare un système'],
         ['оглушение','étourdissement'],['осколков','éclats'],['ур.','dég.'],
         ['/отсек','/salle'],[' сист.',' syst.'],[' экип.',' éq.'],
         ['· 1 ракета','· 1 missile'],['иона','ions'],['ион','ion'],
         ['пробоина','brèche'],['поджог','enflamme'],['пожар','incendie']],
  it => [['пробивает 1 щит','perfora 1 scudo'],['(×2 по пустым)','(×2 alle stanze vuote)'],
         ['блокирует отсек','blocca una stanza'],['урона экипажу','danni all\'equipaggio'],
         ['лечение экипажа','cura l\'equipaggio'],['ремонт системы','ripara un sistema'],
         ['оглушение','stordimento'],['осколков','frammenti'],['ур.','danno'],
         ['/отсек','/stanza'],[' сист.',' sist.'],[' экип.',' eq.'],
         ['· 1 ракета','· 1 missile'],['иона','ioni'],['ион','ion'],
         ['пробоина','breccia'],['поджог','appicca un incendio'],['пожар','incendio']],
  pl => [['пробивает 1 щит','przebija 1 tarczę'],['(×2 по пустым)','(×2 do pustych)'],
         ['блокирует отсек','blokuje pomieszczenie'],['урона экипажу','obrażeń załogi'],
         ['лечение экипажа','leczy załogę'],['ремонт системы','naprawia system'],
         ['оглушение','ogłusza'],['осколков','pocisków'],['ур.','obr.'],
         ['/отсек','/pom.'],[' сист.',' sys.'],[' экип.',' zał.'],
         ['· 1 ракета','· 1 rakieta'],['иона','jonów'],['ион','jon'],
         ['пробоина','dziura'],['поджог','podpala'],['пожар','pożar']],
  pt => [['пробивает 1 щит','perfura 1 escudo'],['(×2 по пустым)','(×2 a salas vazias)'],
         ['блокирует отсек','bloqueia uma sala'],['урона экипажу','de dano à tripulação'],
         ['лечение экипажа','cura a tripulação'],['ремонт системы','repara um sistema'],
         ['оглушение','atordoa'],['осколков','estilhaços'],['ур.','dano'],
         ['/отсек','/sala'],[' сист.',' sist.'],[' экип.',' trip.'],
         ['· 1 ракета','· 1 míssil'],['иона','íons'],['ион','íon'],
         ['пробоина','brecha'],['поджог','incendeia'],['пожар','incêndio']],
  ja => [['пробивает 1 щит','シールド1層を貫通'],['(×2 по пустым)','(空室に×2)'],
         ['блокирует отсек','部屋を封鎖'],['урона экипажу','乗員ダメージ'],
         ['лечение экипажа','乗員を治療'],['ремонт системы','システムを修理'],
         ['оглушение','スタン'],['осколков','弾丸'],['ур.','ダメージ'],
         ['/отсек','/部屋'],[' сист.',' システム'],[' экип.',' 乗員'],
         ['· 1 ракета','· ミサイル1'],['иона','イオン'],['ион','イオン'],
         ['пробоина','破孔'],['поджог','発火'],['пожар','火災']],
  'zh-Hans' => [['пробивает 1 щит','穿透1层护盾'],['(×2 по пустым)','(对空室×2)'],
         ['блокирует отсек','封锁房间'],['урона экипажу','船员伤害'],
         ['лечение экипажа','治疗船员'],['ремонт системы','修理系统'],
         ['оглушение','眩晕'],['осколков','弹片'],['ур.','伤害'],
         ['/отсек','/房间'],[' сист.',' 系统'],[' экип.',' 船员'],
         ['· 1 ракета','· 导弹1'],['иона','离子'],['ион','离子'],
         ['пробоина','破口'],['поджог','引燃'],['пожар','火灾']],
);
sub tr_dmg {
  my ($lang, $s) = @_;
  my $list = $DMG{$lang} or return $s;
  for my $pair (@$list) { my ($from, $to) = @$pair; $s =~ s/\Q$from\E/$to/g }
  $s =~ s/ с/$CH_SUF{$lang}/g if $CH_SUF{$lang};
  return $s;
}
my @w     = @{$wj->{weapons}};
my @mods  = @{$mj->{modules}};
my @sects = @{$sj->{sectors}};
my @quests = @{$qj->{quests}};
my @augs  = @{$aj->{augments}};
my $types = $wj->{meta}{types};
my $tiers = $wj->{meta}{tiers};

die "В weapons.json ".scalar(@w)." записей, ожидалось 51\n" unless @w == 51;
for my $w (@w) {
  die "[$w->{id}] неизвестный тир $w->{tier}\n" unless exists $tiers->{$w->{tier}};
  die "[$w->{id}] неизвестный тип $w->{type}\n" unless exists $types->{$w->{type}};
  die "[$w->{id}] нет файла иконки $icons_dir/$w->{icon}\n" unless -f "$icons_dir/$w->{icon}";
}

# ---------- локализация игры: все языки ----------
my @LANGS = ('en', 'de', 'es', 'fr', 'it', 'ja', 'pl', 'pt', 'ru', 'zh-Hans');
my %LANGNAMES = (
  en => 'English', de => 'Deutsch', es => 'Español', fr => 'Français', it => 'Italiano',
  ja => '日本語', pl => 'Polski', pt => 'Português', ru => 'Русский', 'zh-Hans' => '中文',
);
print "Извлекаю локализации из ftl.dat (10 языков, один проход)...\n";
my %loc;      # ru — рабочий язык сборки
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
      $loc{$k} = $v if $lang eq 'ru' && !exists $loc{$k};
      $locall{$lang}{$k} = $v unless exists $locall{$lang}{$k};
    }
    $tail = length($data) > $OVER ? substr($data, -$OVER) : $data;
    last if $got == 0;
  }
  close $df;
  my $n = scalar keys %loc;
  print "Локализация: $n строк (ru)\n";
  die "слишком мало строк локализации\n" if $n < 3000;
  for my $l (@LANGS) { die "язык $l не найден в данных\n" unless keys %{$locall{$l}} >= 3000 }
}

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
  return $ref if exists $loc{$ref};
  if (my $items = $textlist{$ref}) {
    for my $it (@$items) {
      my $k = $it->{id} // $it->{tid};
      return $k if defined $k && exists $loc{$k};
    }
  }
  return undef;
}

sub event_text_key {
  my $e = shift;
  return "event_${e}_text" if exists $loc{"event_${e}_text"};
  return "event_${e}_1_text" if exists $loc{"event_${e}_1_text"};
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
  my $ru = tr_ru($key);
  if (defined $arg && $ru =~ /%s/) { (my $a = $arg) =~ s/&/&amp;/g; $ru =~ s/%s/$a/ }
  return sprintf('<span data-lk="%s"%s>%s</span>', $key,
    defined $arg && $arg ne '' ? ' data-ca="' . esc($arg) . '"' : '', esc($ru));
}
sub name_chip {
  my ($prefix_key, $lk, $ru_name) = @_;
  return chip_span($prefix_key) . sprintf('<span data-lk="%s">«%s»</span>', $lk, esc($ru_name));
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
    next if $1 eq 'RANDOM' || !exists $loc{"weapon_${1}_title"};
    $add->(name_chip('chip_weapon', "weapon_${1}_title", $loc{"weapon_${1}_title"})) or return @chips;
  }
  while ($sub =~ /<drone name="([A-Za-z0-9_]+)"/g) {
    next if $1 eq 'RANDOM' || !exists $loc{"drone_${1}_title"};
    $add->(name_chip('chip_drone', "drone_${1}_title", $loc{"drone_${1}_title"})) or return @chips;
  }
  while ($sub =~ /<augment name="([A-Za-z0-9_]+)"/g) {
    next if $1 eq 'RANDOM' || !exists $loc{"aug_${1}_title"};
    $add->(name_chip('chip_aug', "aug_${1}_title", $loc{"aug_${1}_title"})) or return @chips;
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

# ---------- строки оружия (как раньше) ----------
my (%tierCount, @rows, %ARU);   # %ARU: авторские ru-значения для словаря переводов
for my $w (sort {
    $tiers->{$a->{tier}} <=> $tiers->{$b->{tier}}
      || $types->{$a->{type}}{order} <=> $types->{$b->{type}}{order}
      || $a->{power} <=> $b->{power}
      || $a->{en} cmp $b->{en}
  } @w) {
  my $t = $w->{tier};
  $tierCount{$t}++;
  my ($priceMain, $priceSub) = $w->{price} =~ /^([^·]+?)(?:\s*·\s*(.+))?$/ ? ($1, $2) : ($w->{price}, undef);
  $priceMain =~ s/\s+$//;
  my $tip = esc($loc{"weapon_$w->{id}_desc"} . "\n" . $loc{"weapon_$w->{id}_tooltip"});
  my $chargeNum = num($w->{charge});
  my $priceNum  = $w->{price} =~ /^(\d+)/ ? $1 + 0 : 0;
  $ARU{"w_$w->{id}_note"} = $w->{note};
  $ARU{"w_$w->{id}_pricemain"} = $priceMain if $priceMain !~ /^\d+/;
  push @rows, sprintf(
    '<tr data-tier="%s" data-type="%s" data-power="%d" data-charge="%s" data-price="%d">'
    . '<td><span class="badge t%s">%s</span></td>'
    . '<td title="%s" data-lkt="weapon_%s_desc|weapon_%s_tooltip"><div class="wname"><img src="%s" alt="%s"><div><span class="ru" data-lk="weapon_%s_title">%s</span><span class="en">%s</span></div></div></td>'
    . '<td class="type" data-lk="type_%s">%s</td>'
    . '<td class="num">%d<small>⚡</small></td>'
    . '<td class="num" data-lk="w_%s_charge">%s</td>'
    . '<td data-lk="w_%s_damage">%s</td>'
    . '<td class="price">%s%s</td>'
    . '<td class="note" data-lk="w_%s_note">%s</td>'
    . '</tr>',
    $t, $w->{type}, $w->{power}, $chargeNum, $priceNum,
    $t, $t,
    $tip,
    $w->{id}, $w->{id},
    'ICON_'.$w->{icon}, esc($w->{en}),
    $w->{id}, esc($loc{"weapon_$w->{id}_title"}), esc($w->{en}),
    $w->{type}, esc($types->{$w->{type}}{ru}),
    $w->{power},
    $w->{id}, esc($w->{charge}),
    $w->{id}, esc($w->{damage}),
    ($priceMain =~ /^\d+/ ? esc($priceMain) : sprintf('<span data-lk="w_%s_pricemain">%s</span>', $w->{id}, esc($priceMain))),
    !defined $priceSub ? '' : $priceSub =~ /^редк\. (\d+)$/
      ? '<small><span data-lk="ui_rarity">' . esc(tr_ru('ui_rarity')) . '</span> ' . $1 . '</small>'
      : '<small data-lk="' . ($priceSub =~ /кристальные/ ? 'ui_hidden_crystal' : 'ui_rock_sectors_only') . '">' . esc($priceSub) . '</small>',
    $w->{id}, esc($w->{note}),
  );
}

# ---------- строки модулей ----------
my @mrows;
for my $m (sort { $tiers->{$a->{tier}} <=> $tiers->{$b->{tier}} || $a->{id} cmp $b->{id} } @mods) {
  my $id = $m->{id};
  # артиллерия — особая система: имя в ключе "artillery", описание в "tooltip_artillery"
  my $title = $loc{"system_${id}_title"} // ($id eq 'artillery' ? ucfirst($loc{"artillery"} // '') : '');
  die "нет русского названия системы $id\n" unless length($title // '');
  my $desc  = $loc{"system_${id}_desc"} // ($id eq 'artillery' ? ($loc{"tooltip_artillery"} // '') : '');
  my $st = $sys{$id} or die "нет чертежа системы $id\n";
  $ARU{"m_$id\_note"} = $m->{note};
  {
    my $ui = 0;
    for my $u (@{$m->{upgrades} // []}) { $ui++; $ARU{"m_${id}_upg_$ui"} = $u }
  }
  push @mrows, sprintf(
    '<tr class="modrow"><td><span class="badge t%s">%s</span></td>'
    . '<td title="%s" data-lkt="system_%s_desc"><div class="wname"><div><span class="ru" data-lk="system_%s_title">%s</span><span class="en">%s</span></div></div></td>'
    . '<td class="type" data-lk="%s">%s</td>'
    . '<td class="num">%d → %d<small>⚡</small></td>'
    . '<td class="num">%s</td>'
    . '<td class="upg">%s</td>'
    . '<td class="note" data-lk="m_%s_note">%s</td></tr>',
    $m->{tier}, $m->{tier},
    esc($desc),
    $id, $id, esc($title), esc($id),
    $m->{kind} eq 'system' ? ('kind_system', esc(tr_ru('kind_system'))) : ('kind_subsystem', esc(tr_ru('kind_subsystem'))),
    $st->{sp}, $st->{mp},
    $st->{cost} > 0
      ? $st->{cost} . '<small><span data-lk="ui_scrap">' . esc(tr_ru('ui_scrap')) . '</span></small>'
      : '—',
    do {
      my $upg = ''; my $ui = 0;
      for my $u (@{$m->{upgrades} // []}) { $ui++; $upg .= sprintf('<div data-lk="m_%s_upg_%d">%s</div>', $id, $ui, esc($u)) }
      $upg
    },
    $id, esc($m->{note}),
  );
}

# ---------- строки аугментаций (вкладка «Модули») ----------
my @arows;
for my $a (sort { $tiers->{$a->{tier}} <=> $tiers->{$b->{tier}} || $a->{id} cmp $b->{id} } @augs) {
  my $id = $a->{id};
  my $ab = $aug{$id} or die "нет чертежа аугментации $id\n";
  my $title = exists $a->{ru} ? $a->{ru} : ($loc{"aug_${id}_title"} // '');
  die "нет русского названия аугментации $id\n" unless length $title;
  my $desc  = exists $a->{desc} ? $a->{desc} : ($loc{"aug_${id}_desc"} // '');
  $ARU{"a_$id\_note"} = $a->{note};
  my $price = $ab->{rarity} > 0
    ? $ab->{cost} . '<small><span data-lk="ui_scrap">' . esc(tr_ru('ui_scrap')) . '</span> · <span data-lk="ui_rarity">' . esc(tr_ru('ui_rarity')) . '</span> ' . $ab->{rarity} . '</small>'
    : '<span data-lk="ui_event_start">' . esc(tr_ru('ui_event_start')) . '</span>';
  push @arows, sprintf(
    '<tr class="augrow" data-tier="%s"><td><span class="badge t%s">%s</span></td>'
    . '<td title="%s" data-lkt="aug_%s_desc"><div class="wname"><div><span class="ru" data-lk="aug_%s_title">%s</span></div></div></td>'
    . '<td class="note" data-lk="aug_%s_desc">%s</td>'
    . '<td class="num">%s</td>'
    . '<td class="note" data-lk="a_%s_note">%s</td></tr>',
    $a->{tier}, $a->{tier}, $a->{tier},
    esc($desc),
    $id, $id, esc($title),
    $id, length($desc) ? esc($desc) : '—',
    $price,
    $id, esc($a->{note}),
  );
}

# ---------- строки секторов ----------
sub diff_color { my $d = shift; return $d <= 2 ? 'd-easy' : $d <= 4 ? 'd-mid' : $d <= 6 ? 'd-hard' : 'd-brutal' }
my %sec_icon;
for my $s (@sects) {
  my $p = "$icons_dir/sector_$s->{id}.png";
  die "нет иконки сектора $p — запустите tools/make_sector_icons.ps1\n" unless -f $p;
  open my $f, '<:raw', $p or die $!; local $/; my $png = <$f>; close $f;
  $sec_icon{$s->{id}} = 'data:image/png;base64,' . encode_base64($png, '');
}
my @srows;
for my $s (sort { $a->{diff} <=> $b->{diff} } @sects) {
  my $name = $loc{"sectorname_$s->{id}"} or die "нет русского названия сектора $s->{id}\n";
  $ARU{"sec_$s->{id}_desc"} = $s->{desc};
  push @srows, sprintf(
    '<tr data-diff="%d" data-tag="%s"><td><span class="badge %s">%d/8</span></td>'
    . '<td><div class="wname"><img src="%s" alt="" class="sicon"><div><span class="ru" data-lk="sectorname_%s">%s</span></div></div></td>'
    . '<td class="type" data-lk="tag_%s">%s</td>'
    . '<td class="note" data-lk="sec_%s_desc">%s</td></tr>',
    $s->{diff}, esc($s->{tag}), diff_color($s->{diff}), $s->{diff},
    $sec_icon{$s->{id}}, $s->{id}, esc($name), $s->{tag}, esc($s->{tag}), $s->{id}, esc($s->{desc}),
  );
}

# ---------- карточки квестов ----------
# Карта источников (кто ставит маркер) и целей вычислена выше, при пуле событий
my %carded;
my %QT;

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
  if ($ch =~ /<text\s+id="([A-Za-z0-9_\-]+)"\s*\/>/)  { return $1 if exists $loc{$1} }
  if ($ch =~ /<text\s+load="([A-Za-z0-9_\-]+)"\s*\/>/) { return $1 if exists $loc{$1} }
  if (!defined $prefix) {
    my $fb = "event_${root}_c${ci}_choice";
    return $fb if exists $loc{$fb};
  }
  return undef;
}

sub render_event_node {
  my ($block, $depth, $root, $prefix, $skip_text) = @_;
  my $out = '';
  if (!$skip_text) {
    my $tk = event_text_key_from_block($block);
    my $t = defined $tk ? $loc{$tk} : undef;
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
    my $ctext = defined $ck ? $loc{$ck} : undef;
    if (!defined $ctext || !length $ctext) { $ck = 'ui_act'; $ctext = tr_ru('ui_act') }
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
              my $tt = defined $v->{tid} ? $loc{$v->{tid}} : undef;
              $piece .= defined($v->{tid}) && exists $loc{$v->{tid}}
                ? sprintf('<div class="qevtext" data-lk="%s">%s</div>', $v->{tid}, esc($tt))
                : '<div class="qevtext">' . esc($tt) . '</div>'
                if defined $tt && length $tt;
              my @ch = outcome_chips($v->{body});
              $piece .= '<div class="qchips">' . join('', @ch) . '</div>' if @ch;
            } elsif (exists $evblock{$v->{id}}) {
              $piece = render_event_node($evblock{$v->{id}}, $depth + 1, $v->{id}, undef, 0);
            } elsif (exists $loc{$v->{id}}) {
              $piece = sprintf('<span data-lk="%s">%s</span>', $v->{id}, esc($loc{$v->{id}}));
            }
            next unless $piece =~ /\S/;
            $vr .= sprintf('<div class="qvar"><span class="pct">%.5s%%</span>%s</div>', $p, $piece);
          }
          $inner .= '<div class="qrand">' . $vr . '</div>' if $vr;
        } else {
          my $rk = resolve_text_key("${ln}_text") // resolve_text_key($ln);
          my $r = defined $rk ? $loc{$rk} : undef;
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
  my @srcs = @{$quest_sources{$id} // []};
  my $src = @srcs ? $srcs[0] : $id;
  my $src_key = event_text_key($src);
  my $src_text = defined $src_key ? $loc{$src_key} : undef;
  my ($dst_key, $dst_text) = (undef, undef);
  if ($src ne $id) {
    $dst_key = event_text_key($id);
    $dst_text = defined $dst_key ? $loc{$dst_key} : undef;
  }
  if ((!defined $src_text || !length $src_text) && defined $dst_text) {
    ($src, $src_key, $src_text) = ($id, $dst_key, $dst_text);
    ($dst_key, $dst_text) = (undef, undef);
  }
  if (!defined $src_text || !length $src_text) {
    $no_text++; print "  [!] нет текста для квеста $id (источник $src)\n";
    $src_text = tr_ru('ui_notext');
    $src_key = 'ui_notext';
  }
  my $body = defined $src_key
    ? sprintf('<div class="qbody" data-lk="%s">%s</div>', $src_key, esc($src_text))
    : '<div class="qbody">' . esc($src_text) . '</div>';
  if (defined $dst_text && length $dst_text && $dst_text ne $src_text) {
    $body .= defined $dst_key
      ? sprintf('<div class="qlabel" data-lk="ui_finale">%s</div><div class="qbody" data-lk="%s">%s</div>', esc(tr_ru('ui_finale')), $dst_key, esc($dst_text))
      : '<div class="qlabel" data-lk="ui_finale">' . esc(tr_ru('ui_finale')) . '</div><div class="qbody">' . esc($dst_text) . '</div>';
  }
  my $tree = '';
  $tree = render_event_node($evblock{$src}, 0, $src, undef, 1) if defined $evblock{$src};
  $carded{$src} = 1;
  $QT{$q->{id}} = { ru => $q->{title}, en => undef };
  my $kind = $q->{kind} // 'событие';
  my $kcls = $kind eq 'квест' ? 'kq' : 'ke';
  push @qcards, sprintf(
    '<div class="qcard" data-kind="%s"><div class="qtitle"><span class="qkind %s" data-lk="%s">%s</span><span data-lk="q_%s_title">%s</span></div><div class="qtext">%s</div>%s</div>',
    esc($kind), $kcls, $kcls eq 'kq' ? 'kind_q' : 'kind_e', esc($kind), $q->{id}, esc($q->{title}), $body, $tree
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

my %auto_ru;
for my $src (keys %pool) {
  next if $carded{$src};
  next if $src =~ /^(NOTHING_|STORE_|START_BEACON|TUTORIAL)/;
  next unless $evblock{$src} || $pool_inline{$src};
  my $sk = event_text_key($src);
  next unless defined $sk;
  my $t = auto_title_from($loc{$sk}, 48);
  next unless length $t;
  $auto_ru{$src} = $t;
}

for my $src (sort { $auto_ru{$a} cmp $auto_ru{$b} || $a cmp $b } keys %auto_ru) {
  my $blk = $evblock{$src} // $pool_inline{$src};
  my $sk = event_text_key($src);
  my $kind = ($quest_sources{$src} || $quest_targets{$src}) ? 'квест' : 'событие';
  my $kcls = $kind eq 'квест' ? 'kq' : 'ke';
  my $en_t = auto_title_from($locall{en}{$sk}, 48);
  $QT{$src} = { ru => $auto_ru{$src}, en => $en_t };
  my $body = sprintf('<div class="qbody" data-lk="%s">%s</div>', $sk, esc($loc{$sk}));
  my $tree = render_event_node($blk, 0, $src, undef, 1);
  push @qcards, sprintf(
    '<div class="qcard" data-kind="%s"><div class="qtitle"><span class="qkind %s" data-lk="%s">%s</span><span data-lk="q_%s_title">%s</span></div><div class="qtext">%s</div>%s</div>',
    esc($kind), $kcls, $kcls eq 'kq' ? 'kind_q' : 'kind_e', esc($kind), $src, esc($auto_ru{$src}), $body, $tree
  );
}
printf "Авто-карточек из пула: %d (всего карточек %d)\n", scalar(keys %auto_ru), scalar(@quests) + scalar(keys %auto_ru);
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

# ---------- HTML ----------
my $typesJs = join ',', map { sprintf '%s:%d', $_, $types->{$_}{order} } sort { $types->{$a}{order} <=> $types->{$b}{order} } keys %$types;
my $typeBtns = join '', map {
  sprintf('<option value="%s" data-lk="type_%s">%s</option>', $_, $_, esc($types->{$_}{ru}))
} sort { $types->{$a}{order} <=> $types->{$b}{order} } keys %$types;

my $html = <<'HTML';
<!doctype html>
<html lang="ru">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Тирлист FTL: оружие, модули, секторы, квесты</title>
<style>
:root {
  --bg: #0e1420; --panel: #17202f; --line: #26334a; --text: #cdd7e4;
  --dim: #7d8ca3; --accent: #4fc3f7;
  --tS: #ff4d5a; --tA: #ff9a3d; --tB: #ffd24a; --tC: #a6d953; --tD: #4cb878;
}
* { box-sizing: border-box }
body { margin: 0; background: var(--bg); color: var(--text);
  font: 15px/1.45 "Segoe UI", system-ui, sans-serif; }
.wrap { max-width: 1280px; margin: 0 auto; padding: 20px 16px 40px; position: relative }
h1 { font-size: 26px; margin: 6px 0 4px; letter-spacing: .3px; color: #eef4fb }
h1 small { color: var(--accent); font-weight: 600 }
.sub { color: var(--dim); margin: 0 0 14px; font-size: 13.5px }
.langbox { position: absolute; top: 16px; right: 16px; z-index: 60 }
.langcur { display: inline-flex; align-items: center; gap: 7px; background: var(--panel);
  color: var(--text); border: 1px solid var(--line); border-radius: 6px; padding: 4px 9px;
  font: inherit; font-size: 13px; font-weight: 600; letter-spacing: .5px; cursor: pointer }
.langcur:hover { border-color: var(--accent) }
.langcur img, .langopt img { width: 17px; height: 11px; display: block; border-radius: 2px;
  outline: 1px solid rgba(255,255,255,.18) }
.langcur .caret { color: var(--dim); font-size: 10px; margin-left: 2px }
.langbox.open .langcur { border-color: var(--accent); background: #1f3550 }
.langpanel { display: none; position: absolute; top: calc(100% + 4px); right: 0; min-width: 92px;
  background: var(--panel); border: 1px solid var(--line); border-radius: 8px; padding: 4px;
  box-shadow: 0 8px 24px rgba(0,0,0,.5) }
.langbox.open .langpanel { display: block }
.langopt { display: flex; align-items: center; gap: 8px; width: 100%; background: none;
  color: var(--text); border: 0; border-radius: 5px; padding: 5px 9px; font: inherit;
  font-size: 12.5px; font-weight: 600; letter-spacing: .5px; cursor: pointer; text-align: left }
.langopt:hover { background: #1f3550 }
.langopt.on { background: #1f3550; color: #fff; box-shadow: inset 2px 0 0 var(--accent) }
mark.hl { background: rgba(79,195,247,.22); color: inherit; border-radius: 3px; padding: 0 1px }
.tabs { display: flex; flex-wrap: wrap; gap: 8px; margin: 0 0 16px }
.tabbtn { background: var(--panel); color: var(--text); border: 1px solid var(--line);
  border-radius: 8px; padding: 8px 16px; font: inherit; font-size: 14px; font-weight: 600; cursor: pointer }
.tabbtn:hover { border-color: var(--accent) }
.tabbtn.on { background: #1f3550; border-color: var(--accent); color: #fff }
.controls { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-bottom: 14px }
.legend { color: var(--dim); font-size: 12.5px; margin: -6px 0 10px }
.controls select { background: var(--panel); color: var(--text); border: 1px solid var(--line);
  border-radius: 6px; padding: 6px 8px; font: inherit; font-size: 13px; cursor: pointer }
.controls select:hover, .controls select:focus { border-color: var(--accent); outline: none }
#q, #qquests, #qaug { flex: 1 1 220px; min-width: 200px; background: var(--panel); color: var(--text);
  border: 1px solid var(--line); border-radius: 8px; padding: 8px 12px; font: inherit; outline: none }
#q:focus, #qquests:focus, #qaug:focus { border-color: var(--accent) }
.tablewrap { overflow-x: auto; border: 1px solid var(--line); border-radius: 10px; background: var(--panel) }
table { border-collapse: collapse; width: 100%; min-width: 1080px }
thead th { position: sticky; top: 0; background: #1b2637; color: #9fb2cb; font-size: 12.5px;
  text-transform: uppercase; letter-spacing: .6px; padding: 10px; text-align: left;
  border-bottom: 1px solid var(--line); white-space: nowrap; z-index: 2 }
thead th[data-k] { cursor: pointer; user-select: none }
thead th[data-k]:hover { color: var(--accent) }
thead th .arr { font-size: 10px; color: var(--accent) }
tbody td { padding: 9px 10px; border-bottom: 1px solid #1e2a3d; vertical-align: middle }
tbody tr:hover { background: #1c2739 }
tbody tr:last-child td { border-bottom: none }
.badge { display: inline-block; min-width: 34px; height: 34px; line-height: 34px; text-align: center;
  font-weight: 800; font-size: 15px; border-radius: 8px; color: #10141c; padding: 0 6px }
.tS { background: var(--tS) } .tA { background: var(--tA) } .tB { background: var(--tB) }
.tC { background: var(--tC) } .tD { background: var(--tD) }
.d-easy { background: var(--tD) } .d-mid { background: var(--tB) }
.d-hard { background: var(--tA) } .d-brutal { background: var(--tS) }
.wname { display: flex; align-items: center; gap: 12px; min-width: 220px }
.wname img { max-height: 44px; max-width: 118px; image-rendering: pixelated; flex: 0 0 auto }
.wname img.sicon { max-height: 20px; max-width: 20px; image-rendering: auto }
.wname .ru { display: block; font-weight: 600; color: #e8eef7 }
.wname .en { display: block; color: var(--dim); font-size: 12.5px }
.type { color: var(--dim); white-space: nowrap }
.upg { font-size: 12.5px; color: #9fb2cb; min-width: 190px }
.upg div { margin-bottom: 3px }
.num { white-space: nowrap }
.num small { color: var(--dim); font-style: normal; margin-left: 2px }
.price { white-space: nowrap }
.price small { display: block; color: var(--dim); font-size: 12px }
.note { color: #a8b6c9; font-size: 13.5px; min-width: 230px }
#empty, #qempty, #aempty { display: none; padding: 26px; text-align: center; color: var(--dim) }
.qcard { background: var(--panel); border: 1px solid var(--line); border-radius: 10px;
  padding: 12px 16px; margin-bottom: 10px }
.qtitle { font-weight: 700; color: #e8eef7; font-size: 15.5px; margin-bottom: 6px }
.qkind { display: inline-block; vertical-align: 1px; font-size: 11px; font-weight: 600;
  border-radius: 5px; padding: 1px 7px; margin-right: 8px; border: 1px solid var(--line) }
.qkind.kq { color: #7fd0ff; border-color: #2b4f6e; background: #14293c }
.qkind.ke { color: var(--dim); background: #1a2334 }
.qtext { color: #a8b6c9; font-size: 13.5px; margin-bottom: 8px }
.qwiki { color: #9fb2cb; font-size: 13px }
.qchoices { margin: 0; padding-left: 20px }
.qchoices li { margin-bottom: 7px }
.qchoices .qchoices { margin: 6px 0 2px; padding-left: 14px; border-left: 2px solid var(--line) }
.qevtext { color: #8fa1b8; font-style: italic; font-size: 13px; margin: 5px 0 4px }
.qrand { margin: 5px 0 2px }
.qvar { color: #a8b6c9; font-size: 13px; margin-bottom: 3px; padding-left: 8px }
.qvar .pct { display: inline-block; min-width: 38px; color: #d9b13b; font-weight: 700; font-size: 12px }
.qlabel { margin-top: 10px; font-size: 11.5px; text-transform: uppercase; letter-spacing: .6px;
  color: var(--accent); font-weight: 700 }
.qchoice { color: var(--text) }
.qchoice.blue { color: var(--accent) }
.qchoice.blue::before { content: "◆ "; font-size: 11px; vertical-align: 2px }
.qchips { display: flex; flex-wrap: wrap; gap: 6px; margin: 4px 0 2px }
.qchips span { background: #1e2a3d; border-radius: 6px; padding: 2px 8px; font-size: 12px; color: #9fb2cb }
footer { margin-top: 18px; color: var(--dim); font-size: 12.5px; line-height: 1.6 }
footer a { color: var(--accent); text-decoration: none }
footer a:hover { text-decoration: underline }
@media (max-width: 700px) { h1 { font-size: 21px } .note { min-width: 0 } }
</style>
</head>
<body>
<div class="wrap">
<header>
  <div class="langbox" id="langbox">
    <button type="button" class="langcur" id="langcur" aria-haspopup="listbox" aria-expanded="false" aria-label="Language">
      <img id="langflag" src="__LANGFLAG_EN__" alt=""><span id="langcode">EN</span><span class="caret">▾</span>
    </button>
    <div class="langpanel" id="langpanel" role="listbox">__LANGOPTS__</div>
  </div>
  <h1><span data-lk="ui_h1">FAQ</span> <small>FTL: Faster Than Light</small></h1>
  <p class="sub" data-lk="ui_sub">Актуально для FTL 1.6.14</p>
  <nav class="tabs">
    <button class="tabbtn on" data-tab="weapons" data-lk="ui_tab_weapons">Оружие</button>
    <button class="tabbtn" data-tab="modules" data-lk="ui_tab_modules">Системы</button>
    <button class="tabbtn" data-tab="augments" data-lk="ui_tab_augments">Модули</button>
    <button class="tabbtn" data-tab="sectors" data-lk="ui_tab_sectors">Секторы</button>
    <button class="tabbtn" data-tab="quests" data-lk="ui_tab_quests">Квесты и события</button>
  </nav>
</header>

<section class="tab" id="tab-weapons">
  <div class="controls">
    <input id="q" type="search" data-lph="ui_search_weapons" placeholder="Поиск (рус/англ); | = или…">
    <select id="typesel" aria-label="__UI_ALL_TYPES__">
      <option value="all" data-lk="ui_all_types">__UI_ALL_TYPES__</option>__TYPEOPTS__
    </select>
    <select id="powersel" aria-label="__UI_ALL_POWER__">
      <option value="all" data-lk="ui_all_power">__UI_ALL_POWER__</option>
      <option value="1">1⚡</option><option value="2">2⚡</option>
      <option value="3">3⚡</option><option value="4">4⚡</option>
    </select>
  </div>
  <div class="legend" data-lk="ui_legend_tiers">Тиры: S — меняет игру · A — отличный выбор · B — хорош с оговорками · C — нишевое · D — балласт</div>
  <div class="tablewrap">
  <table id="tbl">
  <thead><tr>
    <th data-k="tier" data-lk="ui_h_tier">Тир</th><th data-lk="ui_h_weapon">Оружие</th><th data-k="type" data-lk="ui_h_type">Тип</th>
    <th data-k="power" data-lk="ui_h_power">Энергия</th><th data-k="charge" data-lk="ui_h_charge">Зарядка</th>
    <th data-lk="ui_h_damage">Урон</th><th data-k="price" data-lk="ui_h_price">Цена</th><th data-lk="ui_h_why">Почему так</th>
  </tr></thead>
  <tbody>
__WROWS__
  </tbody>
  </table>
  <div id="empty">Ничего не найдено — измените фильтр или запрос.</div>
  </div>
</section>

<section class="tab" id="tab-modules">
  <div class="tablewrap">
  <table id="tblmod">
  <div class="legend" data-lk="ui_legend_tiers">Тиры: S — меняет игру · A — отличный выбор · B — хорош с оговорками · C — нишевое · D — балласт</div>
  <div class="tablewrap">
  <table id="tblmod">
  <thead><tr><th data-lk="ui_h_tier">Тир</th><th data-lk="ui_h_system">Система</th><th data-lk="ui_h_kind">Вид</th><th data-lk="ui_h_power_range">Энергия (старт → макс)</th><th data-lk="ui_h_full_upg">Полное улучшение</th><th data-lk="ui_h_levels">Что даёт уровни</th><th data-lk="ui_h_why">Почему так</th></tr></thead>
  <tbody>
__MROWS__
  </tbody>
  </table>
  </div>
</section>

<section class="tab" id="tab-augments">
  <div class="controls">
    <input id="qaug" type="search" data-lph="ui_search_augs" placeholder="Поиск по модулям (рус/англ); | = или…">
  </div>
  <div class="legend" data-lk="ui_legend_tiers">Тиры: S — меняет игру · A — отличный выбор · B — хорош с оговорками · C — нишевое · D — балласт</div>
  <div class="tablewrap">
  <table id="tblaug">
  <thead><tr><th data-lk="ui_h_tier">Тир</th><th data-lk="ui_h_aug">Модуль</th><th data-lk="ui_h_effect">Эффект</th><th data-lk="ui_h_cost_src">Цена / где взять</th><th data-lk="ui_h_why">Почему так</th></tr></thead>
  <tbody>
__AROWS__
  </tbody>
  </table>
  <div id="aempty" data-lk="ui_empty_generic">Ничего не найдено — измените фильтр или запрос.</div>
  </div>
</section>

<section class="tab" id="tab-sectors">
  <div class="legend" data-lk="ui_legend_diff">Сложность: 1–2 лёгкий · 3–4 средний · 5–6 сложный · 7–8 брутальный</div>
  <div class="tablewrap">
  <table id="tblsec">
  <thead><tr><th data-k="diff" data-lk="ui_h_diff">Сложность</th><th data-k="name" data-lk="ui_h_sector">Сектор</th><th data-k="tag" data-lk="ui_h_type">Тип</th><th data-lk="ui_h_expect">Что ждать</th></tr></thead>
  <tbody>
__SROWS__
  </tbody>
  </table>
  </div>
</section>

<section class="tab" id="tab-quests">
  <div class="controls">
    <input id="qquests" type="search" data-lph="ui_search_quests" placeholder="Поиск по квестам и событиям (текст, выборы, исходы); | = или…">
  </div>
  <div id="qlist">
__QCARDS__
  </div>
  <div id="qempty" data-lk="ui_empty_generic">Ничего не найдено — измените запрос.</div>
</section>

<footer>
  <div data-lk="ui_footer_1">Названия, описания, характеристики, тексты квестов и исходы — из файлов игры (Subset Games, FTL 1.6.14, официальная локализация); сводка исходов квестов — автоматическая, по тегам событий.</div>
  <div data-lh="ui_footer_2">Иконки — <a href="https://ftl.fandom.com/wiki/Weapons_(tables)">FTL Wiki (ftl.fandom.com)</a>, © Subset Games, лицензия вики CC BY-SA 3.0.</div>
  <div data-lk="ui_footer_3">Тиры и оценки сложности секторов — субъективные (шкала 1–8). Правки вносятся в weapons.json / modules.json / augments.json / sectors.json / quests.json и пересобираются через tools/build.pl.</div>
</footer>
</div>
<script>
(function () {
  function each(list, fn) { for (var i = 0; i < list.length; i++) fn(list[i], i) }
  // поиск: «|» работает как ИЛИ («лазер|щит»)
  function matchAny(lowerText, query) {
    if (!query) return true;
    var parts = query.split('|');
    for (var i = 0; i < parts.length; i++) {
      var p = parts[i].replace(/^\s+|\s+$/g, '');
      if (p && lowerText.indexOf(p) !== -1) return true;
    }
    return parts.length === 0;
  }

  // ---------- переключатель языка (кастомный дропдаун с флагами) ----------
  var LOCS = __LOCJSON__;
  var FLAGS = __FLAGSJSON__;
  var LANGCODES = __LANGCODES__;
  var langbox = document.getElementById('langbox');
  var langcur = document.getElementById('langcur');
  var langflag = document.getElementById('langflag');
  var langcode = document.getElementById('langcode');
  var langopts = document.querySelectorAll('.langopt');
  var filtersReady = false;
  function closeLang() {
    langbox.classList.remove('open');
    langcur.setAttribute('aria-expanded', 'false');
  }
  function locVal(dict, k) {
    if (dict[k] != null) return dict[k];
    if (LOCS.en && LOCS.en[k] != null) return LOCS.en[k];   // нет перевода — английский, как в игре
    return null;
  }
  function applyLang(l) {
    var dict = LOCS[l] || {};
    each(document.querySelectorAll('[data-lk]'), function (el) {
      var v = locVal(dict, el.getAttribute('data-lk'));
      if (v == null) return;
      var ca = el.getAttribute('data-ca');
      el.textContent = (ca != null && v.indexOf('%s') !== -1) ? v.replace('%s', ca) : v;
    });
    each(document.querySelectorAll('[data-lh]'), function (el) {
      var v = locVal(dict, el.getAttribute('data-lh'));
      if (v != null) el.innerHTML = v;
    });
    each(document.querySelectorAll('[data-lph]'), function (el) {
      var v = locVal(dict, el.getAttribute('data-lph'));
      if (v != null) el.setAttribute('placeholder', v);
    });
    each(document.querySelectorAll('[data-lkt]'), function (el) {
      var keys = el.getAttribute('data-lkt').split('|'), parts = [];
      for (var i = 0; i < keys.length; i++) {
        var v = locVal(dict, keys[i]);
        if (v != null && v !== '') parts.push(v);
      }
      if (parts.length) el.setAttribute('title', parts.join('\n'));
    });
    if (langflag && FLAGS[l]) langflag.src = FLAGS[l];
    if (langcode && LANGCODES[l]) langcode.textContent = LANGCODES[l];
    each(langopts, function (b) {
      if (b.getAttribute('data-lang') === l) b.classList.add('on');
      else b.classList.remove('on');
    });
    var dt = LOCS[l] && LOCS[l]['ui_doc_title'];
    if (dt) document.title = dt;
    document.documentElement.setAttribute('lang', l);
    try { localStorage.setItem('ftlLang', l) } catch (e) {}
    if (filtersReady) { apply(); applyA(); qq.oninput(); }   // пересобрать подсветку поиска
  }
  var savedLang = 'en';
  try { savedLang = localStorage.getItem('ftlLang') || 'en' } catch (e) {}
  var langOk = false;
  each(langopts, function (b) { if (b.getAttribute('data-lang') === savedLang) langOk = true });
  if (!langOk) savedLang = 'en';
  applyLang(savedLang);
  langcur.onclick = function () {
    if (langbox.classList.contains('open')) closeLang();
    else { langbox.classList.add('open'); langcur.setAttribute('aria-expanded', 'true') }
  };
  each(langopts, function (b) {
    b.onclick = function () { closeLang(); applyLang(b.getAttribute('data-lang')) };
  });
  document.addEventListener('click', function (e) {
    if (langbox.classList.contains('open') && !langbox.contains(e.target)) closeLang();
  });
  document.addEventListener('keydown', function (e) {
    if ((e.key === 'Escape' || e.keyCode === 27) && langbox.classList.contains('open')) closeLang();
  });

  // ---------- подсветка найденного (мягкая) ----------
  function parseTerms(q) {
    var out = [], parts = (q || '').split('|');
    for (var i = 0; i < parts.length; i++) {
      var p = parts[i].replace(/^\s+|\s+$/g, '');
      if (p.length >= 2) out.push(p);
    }
    return out;
  }
  function unmark(root) {
    var marks = root.querySelectorAll('mark.hl');
    for (var i = marks.length - 1; i >= 0; i--) {
      var m = marks[i], p = m.parentNode;
      p.replaceChild(document.createTextNode(m.textContent), m);
      p.normalize();
    }
  }
  function markTerm(node, term, nodes) {
    var cur = node;
    var pos = cur.textContent.toLowerCase().indexOf(term);
    while (pos !== -1) {
      var parent = cur.parentNode;
      var tail = cur.splitText(pos);            // tail = от совпадения до конца узла
      var after = tail.splitText(term.length);  // tail = ровно совпадение, after = остаток
      var m = document.createElement('mark');
      m.className = 'hl';
      m.appendChild(parent.removeChild(tail));  // переносим текст узла внутрь <mark>, без копии
      parent.insertBefore(m, after);
      if (nodes) nodes.push(after);
      cur = after;
      pos = cur.textContent.toLowerCase().indexOf(term);
    }
  }
  function highlight(root, terms) {
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, null, false);
    var nodes = [];
    while (walker.nextNode()) nodes.push(walker.currentNode);
    for (var t = 0; t < terms.length; t++) {
      var term = terms[t].toLowerCase();
      if (term.length < 2) continue;
      for (var i = 0; i < nodes.length; i++) markTerm(nodes[i], term, nodes);
    }
  }

  var tabs = document.querySelectorAll('.tabbtn');
  // стартовое состояние: активна вкладка «Оружие», остальные скрыты
  each(document.querySelectorAll('.tab'), function (s) {
    s.style.display = (s.id === 'tab-weapons') ? '' : 'none';
  });
  each(tabs, function (b) {
    b.onclick = function () {
      each(tabs, function (x) { x.classList.remove('on') });
      b.classList.add('on');
      var id = b.getAttribute('data-tab');
      each(document.querySelectorAll('.tab'), function (s) {
        s.style.display = (s.id === 'tab-' + id) ? '' : 'none';
      });
      // поиск локален для вкладки: при переключении сбрасываем её поиск/фильтры
      if (id === 'weapons') { q.value = ''; typesel.value = 'all'; powersel.value = 'all'; curType = 'all'; curPower = 'all'; apply(); }
      if (id === 'augments') { resetAfilter(); }
      if (id === 'quests')  { qq.value = ''; qq.oninput(); }
    };
  });
  var tierOrder = { S: 0, A: 1, B: 2, C: 3, D: 4 };
  var typeOrder = {__TYPES__};
  var rows = Array.prototype.slice.call(document.querySelectorAll('#tbl tbody tr'));
  var tbody = document.querySelector('#tbl tbody');
  var q = document.getElementById('q');
  var typesel = document.getElementById('typesel');
  var powersel = document.getElementById('powersel');
  var curType = 'all', curPower = 'all', sortKey = null, sortDir = 1;

  function apply() {
    var s = q.value.toLowerCase(), shown = 0, i, r;
    var terms = parseTerms(q.value);
    unmark(tbody);
    for (i = 0; i < rows.length; i++) {
      r = rows[i];
      var okT = curType === 'all' || r.getAttribute('data-type') === curType;
      var okP = curPower === 'all' || r.getAttribute('data-power') === curPower;
      var okQ = matchAny(r.textContent.toLowerCase(), s);
      var on = okT && okP && okQ;
      r.style.display = on ? '' : 'none';
      if (on) { shown++; if (terms.length) highlight(r, terms) }
    }
    document.getElementById('empty').style.display = shown ? 'none' : 'block';
  }
  function sortRows() {
    if (!sortKey) return;
    var sorted = rows.slice().sort(function (a, b) {
      var va, vb;
      if (sortKey === 'tier') { va = tierOrder[a.getAttribute('data-tier')]; vb = tierOrder[b.getAttribute('data-tier')] }
      else if (sortKey === 'type') { va = typeOrder[a.getAttribute('data-type')]; vb = typeOrder[b.getAttribute('data-type')] }
      else { va = parseFloat(a.getAttribute('data-' + sortKey)); vb = parseFloat(b.getAttribute('data-' + sortKey)) }
      return (va - vb) * sortDir ||
        (a.getAttribute('data-tier') < b.getAttribute('data-tier') ? -1 : a.getAttribute('data-tier') > b.getAttribute('data-tier') ? 1 : 0);
    });
    for (var i = 0; i < sorted.length; i++) tbody.appendChild(sorted[i]);
  }

  typesel.onchange = function () { curType = typesel.value; apply() };
  powersel.onchange = function () { curPower = powersel.value; apply() };
  q.oninput = apply;
  each(document.querySelectorAll('#tbl thead th[data-k]'), function (th) {
    th.onclick = function () {
      var k = th.getAttribute('data-k');
      if (sortKey === k) sortDir = -sortDir; else { sortKey = k; sortDir = 1 }
      each(document.querySelectorAll('#tbl thead th .arr'), function (a) { a.parentNode.removeChild(a) });
      var arr = document.createElement('span'); arr.className = 'arr';
      arr.appendChild(document.createTextNode(sortDir > 0 ? ' ▲' : ' ▼'));
      th.appendChild(arr);
      sortRows();
    };
  });

  var secRows = Array.prototype.slice.call(document.querySelectorAll('#tblsec tbody tr'));
  var secTbody = document.querySelector('#tblsec tbody');
  var tagOrder = { 'мирный': 0, 'нейтральный': 1, 'туманность': 2, 'враждебный': 3, 'особый': 4, 'финал': 5 };
  var secKey = null, secDir = 1;
  function secName(r) { var e = r.querySelector('.wname .ru'); return e ? e.textContent : '' }
  function sortSectors() {
    if (!secKey) return;
    var sorted = secRows.slice().sort(function (a, b) {
      var va, vb;
      if (secKey === 'diff') { va = parseFloat(a.getAttribute('data-diff')); vb = parseFloat(b.getAttribute('data-diff')); return (va - vb) * secDir }
      if (secKey === 'tag')  { va = tagOrder[a.getAttribute('data-tag')]; vb = tagOrder[b.getAttribute('data-tag')]; return (va - vb) * secDir }
      va = secName(a); vb = secName(b);
      return va < vb ? -secDir : va > vb ? secDir : 0;
    });
    for (var i = 0; i < sorted.length; i++) secTbody.appendChild(sorted[i]);
  }
  each(document.querySelectorAll('#tblsec thead th[data-k]'), function (th) {
    th.onclick = function () {
      var k = th.getAttribute('data-k');
      if (secKey === k) secDir = -secDir; else { secKey = k; secDir = 1 }
      each(document.querySelectorAll('#tblsec thead th .arr'), function (a) { a.parentNode.removeChild(a) });
      var arr = document.createElement('span'); arr.className = 'arr';
      arr.appendChild(document.createTextNode(secDir > 0 ? ' ▲' : ' ▼'));
      th.appendChild(arr);
      sortSectors();
    };
  });

  var qq = document.getElementById('qquests');
  var qcards = Array.prototype.slice.call(document.querySelectorAll('.qcard'));
  var qlistEl = document.getElementById('qlist');
  qq.oninput = function () {
    var s = qq.value.toLowerCase(), shown = 0, i;
    var terms = parseTerms(qq.value);
    unmark(qlistEl);
    for (i = 0; i < qcards.length; i++) {
      var on = matchAny(qcards[i].textContent.toLowerCase(), s);
      qcards[i].style.display = on ? '' : 'none';
      if (on) { shown++; if (terms.length) highlight(qcards[i], terms) }
    }
    document.getElementById('qempty').style.display = shown ? 'none' : 'block';
  };

  // ---------- фильтр вкладки «Модули» ----------
  var qa = document.getElementById('qaug');
  var arows = Array.prototype.slice.call(document.querySelectorAll('#tblaug tbody tr'));
  var atbody = document.querySelector('#tblaug tbody');
  function applyA() {
    var s = qa.value.toLowerCase(), shown = 0;
    var terms = parseTerms(qa.value);
    unmark(atbody);
    for (var i = 0; i < arows.length; i++) {
      var r = arows[i];
      var on = matchAny(r.textContent.toLowerCase(), s);
      r.style.display = on ? '' : 'none';
      if (on) { shown++; if (terms.length) highlight(r, terms) }
    }
    document.getElementById('aempty').style.display = shown ? 'none' : 'block';
  }
  function resetAfilter() {
    qa.value = '';
    applyA();
  }
  qa.oninput = applyA;
  filtersReady = true;
})();
</script>
</body>
</html>
HTML

$html =~ s/__TYPEBTNS__/$typeBtns/;
$html =~ s/__WROWS__/join "\n", @rows/e;
$html =~ s/__MROWS__/join "\n", @mrows/e;
$html =~ s/__AROWS__/join "\n", @arows/e;
$html =~ s/__SROWS__/join "\n", @srows/e;
$html =~ s/__QCARDS__/join "\n", @qcards/e;
$html =~ s/__TYPES__/$typesJs/;

# ---------- встроенная локализация: только ключи, используемые страницей ----------
my %used;
$used{$1} = 1 while $html =~ /data-l(?:k|kt|ph|h)="([^"]+)"/g;
my %LOCS;
my %missing;
for my $k (keys %used) {
  for my $part (split /\|/, $k) {
    for my $l (@LANGS) {
      $LOCS{$l}{$part} = $locall{$l}{$part} if exists $locall{$l}{$part};
      $LOCS{$l}{$part} //= $T{$l}{$part} if exists $T{$l}{$part};
    }
    $missing{$part} = 1 unless exists $locall{en}{$part} || exists $T{en}{$part};
  }
}
# скрытые аугменты (нет в локализации): en — из инлайн-текстов чертежей, ru — авторские
for my $a (@augs) {
  my ($tk, $dk) = ("aug_$a->{id}_title", "aug_$a->{id}_desc");
  $LOCS{ru}{$tk} //= $a->{ru};
  $LOCS{en}{$tk} //= $aug{$a->{id}}{en_title} // $a->{ru};
  $LOCS{ru}{$dk} //= ($a->{desc} // '');
  $LOCS{en}{$dk} //= $aug{$a->{id}}{en_desc} // '';
}
# заголовки карточек: авторские из quests.json/i18n_en, авто — из текста события
for my $id (keys %QT) {
  my $k = "q_${id}_title";
  my $en = exists $T{en}{$k} ? $T{en}{$k}
         : exists $T{en}{"q_$id"} ? $T{en}{"q_$id"}
         : ($QT{$id}{en} // $QT{$id}{ru});
  $LOCS{ru}{$k} = $QT{$id}{ru};
  $LOCS{en}{$k} = $en;
}
# авторские ru-значения (заметки оружия/систем/модулей/секторов) — иначе на ru
# сработает en-fallback и затрёт русский текст английским
for my $k (keys %ARU) { $LOCS{ru}{$k} = $ARU{$k} }
# артиллерия: ключей system_artillery_* в игре нет — маппим на "artillery"/"tooltip_artillery"
for my $l (@LANGS) {
  $LOCS{$l}{"system_artillery_title"} = ucfirst($locall{$l}{"artillery"}) if exists $locall{$l}{"artillery"};
  $LOCS{$l}{"system_artillery_desc"} = $locall{$l}{"tooltip_artillery"} if exists $locall{$l}{"tooltip_artillery"};
}
# зарядка/урон: механический перевод на языки без авторских
# зарядка/урон: механический перевод на языки без авторских (значения из weapons.json)
my %wdata = map { $_->{id} => $_ } @w;
for my $k (keys %used) {
  next unless $k =~ /^w_([A-Z0-9_]+)_(charge|damage)$/;
  my ($id, $what) = ($1, $2);
  my $wd = $wdata{$id} // next;
  my $ru = $wd->{$what} // next;
  for my $l (@LANGS) {
    next if $l eq 'ru' || exists $LOCS{$l}{$k};
    $LOCS{$l}{$k} = $what eq 'charge' ? tr_charge($l, $ru) : tr_dmg($l, $ru);
  }
}
delete @missing{grep { /^aug_[A-Z_]+_(?:title|desc)$/ || /^q_[A-Z0-9_]+_title$/ || /^system_artillery_(?:title|desc)$/ } keys %missing};
die "нет английского перевода для ключей: " . join(', ', sort keys %missing) . "\n" if %missing;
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
$html =~ s/__UI_ALL_TYPES__/esc(tr_ru('ui_all_types'))/ge;
$html =~ s/__UI_ALL_POWER__/esc(tr_ru('ui_all_power'))/ge;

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
my $q_expect = scalar(@quests) + scalar(keys %auto_ru);
die "карточек квестов $q_count, ожидалось $q_expect\n" unless $q_count == $q_expect;
my $lk_count = () = $html =~ /data-lk(?:t)?="/g;
die "атрибутов локализации $lk_count, подозрительно мало\n" if $lk_count < 300;
my $en_keys = scalar keys %{$LOCS{en}};
my $ru_keys = scalar keys %{$LOCS{ru}};
die "в LOCS.en всего $en_keys ключей\n" unless $en_keys >= 300;
die "в LOCS.ru всего $ru_keys ключей\n" unless $ru_keys >= 300;

for my $w (@w) {
  my $t = $loc{"weapon_$w->{id}_title"};
  my $c = () = $html =~ m{\Q>$t</span>\E}g;
  die "название не попало в HTML: [$w->{id}]\n" unless $c >= 1;
}
for my $m (@mods) {
  my $t = $loc{"system_$m->{id}_title"} // ($m->{id} eq 'artillery' ? ucfirst($loc{"artillery"}) : undef);
  my $c = () = $html =~ m{\Q>$t</span>\E}g;
  die "название модуля не попало в HTML: [$m->{id}]\n" unless $c >= 1;
}
for my $s (@sects) {
  my $t = $loc{"sectorname_$s->{id}"};
  die "название сектора не попало в HTML: [$s->{id}]\n" unless index($html, $t) >= 0;
}
for my $a (@augs) {
  my $t = exists $a->{ru} ? $a->{ru} : ($loc{"aug_$a->{id}_title"} // '');
  die "название аугментации не попало в HTML: [$a->{id}]\n" unless index($html, esc($t)) >= 0;
}
for my $q (@quests) {
  die "заголовок квеста не попал в HTML: [$q->{id}]\n" unless index($html, esc($q->{title})) >= 0;
}

open my $hf, '>:raw', "$proj/index.html" or die $!;
print {$hf} encode('UTF-8', $html); close $hf;
print "OK: $proj/index.html (" . (-s "$proj/index.html") . " байт; оружие 51, системы ".scalar(@mods).", модули ".scalar(@augs).", секторы ".scalar(@sects).", квесты ".scalar(@quests)."; локализация ".scalar(keys %LOCS)." яз., ключей en $en_keys)\n";
