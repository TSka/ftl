#!/usr/bin/perl
# ОДНОРАЗОВЫЙ исследовательский скрипт: пути заточены под момент написания,
# к текущей схеме src/data не приспособлен. В репозитории — как история происхождения данных.
# Проставляет kind («квест»/«событие») в quests.json и добавляет астероидные события.
use strict; use warnings; use utf8; use JSON::PP;
use Encode qw(decode encode);
binmode STDOUT, ':encoding(UTF-8)';

my $p = '/c/Users/tstes/AppData/Local/Temp/ftl-research/quests.json';
open my $f, '<:raw', $p or die $!; local $/; my $j = <$f>; close $f;
my $d = JSON::PP::decode_json($j);

my %quest = map { $_ => 1 } qw(
  HIDDEN_FEDERATION_BASE_LIST QUEST_ESCORT_ARRIVE MERCHANT_DELIVER MERCHANT_INVESTIGATE
  MERCHANT_INVESTIGATE_DELIVER QUEST_STORE_RESCUE FEDERATION_BASE_ASSIST
  QUEST_CONSTRUCTIONYARD_LIST QUEST_CREWDEAD QUEST_MANTIS_INVASION MANTIS_NAMED_THIEF_STASH
  DONOR_MANTIS_CHASE2 ALISON_DEFECTOR_QUEST SLUG_UNLOCK_1 QUEST_SLUG_PIRATE_TRAP2
  SECRET_WORD_ABADOTH ZOLTAN_QUEST_PRIMITIVES ZOLTAN_PEACE_QUEST2 ROCK_QUEST_MARRIAGE
  ROCK_UNLOCK2 ROCK_UNLOCK3 ENGI_UNLOCK_2FAKE ENGI_UNLOCK_2REAL ENGI_UNLOCK_3 CRYSTAL_UNLOCK
  ESCORT_BEACON CIVILIAN_ASTEROIDS_BEACON ENGI_STATION_DISTRESS ZOLTAN_TRADE_HUB
);

my %new = (
  HELP_MINERS               => ['Добывающая колония на астероиде', 'событие'],
  ASTEROID_EXPLORE          => ['Астероидное поле', 'событие'],
  ASTEROID_DERELICT_SHIP    => ['Заброшенный корабль в астероидном поле', 'событие'],
  CIVILIAN_ASTEROIDS_BEACON => ['Гражданские в астероидном поле', 'квест'],
  LANIUS_HARVESTER          => ['Комбайн ланиусов', 'событие'],
  LANIUS_FIGHT_ASTEROID     => ['Ланиусы у шахтёрского посёлка', 'событие'],
  # семейство «сигналы бедствия»
  DISTRESS_ENGI_REBEL       => ['Сигнал бедствия энджи: бой с повстанцами', 'событие'],
  DISTRESS_ENGI_REACTOR     => ['Руины исследовательской станции энджи', 'событие'],
  ENGI_STATION_DISTRESS     => ['Сигнал бедствия станции энджи', 'квест'],
  DISTRESS_SATELLITE_DEFENSE=> ['Маяк у станции с оборонительным спутником', 'событие'],
  SLUG_DISTRESS_ROCK        => ['Бедствие: слизни и валунники', 'событие'],
  SLUG_DISTRESS_QUESTION    => ['Бедствие: подозрительный сигнал слизней', 'событие'],
  SLUG_DISTRESS_MANTIS      => ['Бедствие: слизни и богомолы', 'событие'],
  SLUG_DISTRESS_TRICK       => ['Бедствие: уловка слизней', 'событие'],
  SLUG_DISTRESS_RESCUE      => ['Бедствие: спасение слизней', 'событие'],
  ZOLTAN_DISTRESS_MANTIS    => ['Бедствие: золтан и богомолы', 'событие'],
  ZOLTAN_DISTRESS_SHELL     => ['Бедствие: золтанский щит', 'событие'],
  LANIUS_DISTRESS_FIGHT     => ['Бедствие ланиусов: бой', 'событие'],
  LANIUS_DISTRESS_EMPTY     => ['Бедствие ланиусов: пустой сигнал', 'событие'],
  LANIUS_DISTRESS_TOOLATE   => ['Бедствие ланиусов: опоздали', 'событие'],
  LANIUS_DISTRESS_TRAP      => ['Бедствие ланиусов: ловушка', 'событие'],
  LANIUS_SLUG_DISTRESS      => ['Бедствие ланиусов: слизни', 'событие'],
  LANIUS_MANTIS_DISTRESS    => ['Бедствие ланиусов: богомолы', 'событие'],
  LANIUS_ROCK_DISTRESS      => ['Бедствие ланиусов: валунники', 'событие'],
  # семейство «события туманности»
  NEBULA_ZOLTAN_EYE         => ['Великий глаз золтанцев', 'событие'],
  NEBULA_ZOLTAN_ROCK        => ['Валунники в туманности золтан', 'событие'],
  NEBULA_AUTO_DEFENSE_ITEM  => ['Малая станция в туманности', 'событие'],
  NEBULA_AUTO_WARNING       => ['Предупреждение автоматической станции', 'событие'],
  NEBULA_LOST_SHIP          => ['Заблудший корабль в туманности', 'событие'],
  NEBULA_MANTIS_CHOICE      => ['Встреча с богомолами в туманности', 'событие'],
  NEBULA_PIRATE_SMUGGLE     => ['Пиратский контрабандист в туманности', 'событие'],
  NEBULA_REBEL_BOARDING     => ['Абордажники повстанцев в туманности', 'событие'],
  NEBULA_REBEL_CHASE        => ['Погоня повстанцев в туманности', 'событие'],
  NEBULA_REBEL_UNDETECTED   => ['Незамеченными мимо повстанцев', 'событие'],
  NEBULA_ROCK_RACIST        => ['Валунник-ксенофоб', 'событие'],
  NEBULA_SLUG_CHOOSE_DEATH  => ['Опасный корабль слизней', 'событие'],
  NEBULA_SLUG_DOORS         => ['Слизни: проверка на прочность', 'событие'],
  NEBULA_SLUG_HULLFIX       => ['Ремонтная станция слизней', 'событие'],
  NEBULA_SLUG_MANTIS        => ['Корабль богомолов в туманности', 'событие'],
  NEBULA_SLUG_MEDBAY        => ['Медотсек слизней', 'событие'],
  NEBULA_SLUG_OXYGEN        => ['Тактика слизней: вакуум', 'событие'],
  NEBULA_SLUG_PIRATE        => ['Слизни-пираты', 'событие'],
  NEBULA_TRADER             => ['Странствующий торговец в туманности', 'событие'],
  NEBULA_WEAPONS_TRADER     => ['Подпольный торговец оружием', 'событие'],
  # торговые события и станции
  TRADER_UPGRADES           => ['Улучшение реактора за припасы', 'событие'],
  ZOLTAN_TRADE_HUB          => ['Большая торговая станция', 'квест'],
  FUEL_TRADER               => ['Торговец топливом', 'событие'],
  REFUEL_STATION            => ['Заправочная станция', 'событие'],
  REPAIR_STATION            => ['Автоматизированная ремонтная станция', 'событие'],
  SELL_DRONES_STATION       => ['Разрушенная гражданская станция', 'событие'],
  SELL_MISSILES_STATION     => ['Чёрный рынок', 'событие'],
  FUELING_STATION           => ['Заправочная платформа', 'событие'],
  LANIUS_FUELING_STATION    => ['Заправочная платформа ланиусов', 'событие'],
  AUTO_REFUEL_STATION       => ['Автоматическая станция дозаправки', 'событие'],
  SQUAT_REFUEL_STATION      => ['Захваченная станция дозаправки', 'событие'],
  PIRATE_STATION_CROPS      => ['Пираты блокируют станцию', 'событие'],
  STATION_SICK              => ['Больная исследовательская станция', 'событие'],
  REFUGEE_TRADER            => ['Торговец-беженец', 'событие'],
  TRADER_CIV                => ['Гражданский торговец', 'событие'],
  LANIUS_TRADER             => ['Торговец ланиусов', 'событие'],
  # события Последнего рубежа (финальный сектор)
  BOSS_SCOUT_RESCUE         => ['Повстанцы атакуют гражданских', 'событие'],
  BOSS_SCOUT                => ['Разведчики повстанцев: Последний рубеж', 'событие'],
  BOSS_FLEETS_BOTH_FIGHT    => ['Сражение двух флотилий', 'событие'],
  BOSS_FLEETS_FED           => ['Флот Федерации в Последнем рубеже', 'событие'],
  BOSS_REPAIR_STATION       => ['Верфь Последнего рубежа', 'событие'],
);

my %have = map { $_->{id} => 1 } @{$d->{quests}};
for my $q (@{$d->{quests}}) {
  $q->{kind} = $quest{$q->{id}} ? 'квест' : 'событие';
}
for my $id (sort keys %new) {
  next if $have{$id};
  push @{$d->{quests}}, { id => $id, title => $new{$id}[0], kind => $new{$id}[1] };
}

my $out = JSON::PP->new->canonical(0)->pretty(1)->encode($d);
$out =~ s/\n+$//;
open my $o, '>:raw', $p; print {$o} encode('UTF-8', $out); close $o;
printf "OK: %d записей (%d квестов, %d событий)\n",
  scalar @{$d->{quests}},
  scalar(grep { $_->{kind} eq 'квест' } @{$d->{quests}}),
  scalar(grep { $_->{kind} ne 'квест' } @{$d->{quests}});
