#!/usr/bin/perl
# ОДНОРАЗОВЫЙ исследовательский скрипт: пути заточены под момент написания,
# к текущей схеме src/data не приспособлен. В репозитории — как история происхождения данных.
# Сопоставление квестов с локальными страницами вики.
use strict; use warnings; use utf8;
use JSON::PP;
binmode STDOUT, ':encoding(UTF-8)';

my $dir = '/c/Users/tstes/AppData/Local/Temp/ftl-research/quests_wiki';
my %pages;
for my $sub ('pages', '.') {
  opendir my $dh, "$dir/$sub" or next;
  while (my $f = readdir $dh) {
    next unless $f =~ /^(q_[A-Z]|.+\.txt$)/;
    open my $pf, '<:utf8', "$dir/$sub/$f" or next;
    local $/; my $txt = <$pf>; close $pf;
    (my $name = $f) =~ s/\.txt$//;
    $pages{$name} = $txt if defined $txt && length $txt;
  }
}
print "страниц: ", scalar(keys %pages), "\n";

open my $qf, '<:raw', '/c/Users/tstes/AppData/Local/Temp/ftl-research/quests.json' or die $!;
local $/; my $qj = <$qf>; close $qf;
my @quests = @{JSON::PP::decode_json($qj)->{quests}};

for my $q (@quests) {
  my $id = $q->{id};
  # все префиксы ID по подчёркиваниям: QUEST_A_B_C → QUEST_A_B, QUEST_A
  my @variants = ($id);
  my $v = $id;
  while ($v =~ s/_[^_]+$//) { push @variants, $v if length($v) >= 8 }
  my @hits;
  for my $name (sort keys %pages) {
    my $txt = $pages{$name};
    for my $var (@variants) {
      if ($txt =~ /\Q$var\E/) { push @hits, $name; last }
    }
  }
  print "$id => ", (@hits ? join('; ', @hits) : 'НЕ НАЙДЕНО'), "\n";
}
