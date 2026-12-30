#!/usr/bin/perl
# ОДНОРАЗОВЫЙ исследовательский скрипт: пути заточены под момент написания,
# к текущей схеме src/data не приспособлен. В репозитории — как история происхождения данных.
# Скачивает страницы категории «Events with Quest Markers» (+категории кораблей)
# и сопоставляет их с ID квестов из quests.json.
use strict; use warnings; use utf8;
use JSON::PP;
use Encode qw(decode);
binmode STDOUT, ':encoding(UTF-8)';

my $UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36';
my $dir = '/c/Users/tstes/AppData/Local/Temp/ftl-research/quests_wiki';
mkdir $dir unless -d $dir;
mkdir "$dir/pages" unless -d "$dir/pages";

sub api_get {
  my $url = shift;
  my $out = `curl -s -m 60 -A "$UA" "$url"`;
  select(undef,undef,undef,0.4);
  return decode('UTF-8', $out);
}

# 1) участники категории
my %titles;
for my $cat ('Events_with_Quest_Markers', 'Ship_Unlocking_Events') {
  my $cont = '';
  while (1) {
    my $j = api_get("https://ftl.fandom.com/api.php?action=query&list=categorymembers&cmtitle=Category:$cat&cmlimit=500&cmcontinue=$cont&format=json&formatversion=2");
    my $d = eval { JSON::PP::decode_json($j) };
    die "категория $cat: ответ не JSON\n" unless $d;
    for my $m (@{$d->{query}{categorymembers} // []}) { $titles{$m->{title}} = 1 }
    my $c2 = $d->{continue}{cmcontinue} // '';
    last unless $c2;
    $cont = $c2; $cont =~ s/&/%26/g; $cont = "%7C" . $cont if $cont !~ /%7C/;
    last if $cont eq '%7C';
  }
}
print "Страниц в категориях: ", scalar(keys %titles), "\n";

# 2) скачивание wikitext
my %page_text;
my $n = 0;
for my $t (sort keys %titles) {
  my $f = "$dir/pages/$t.txt";
  $f =~ s/[\/]/_/g; $f =~ s/[^\w.\- ]/_/g;
  if (-f $f && -s $f > 50) { $n++; next }
  my $enc = $t; $enc =~ s/ /_/g; $enc =~ s/\?/%3F/g;
  my $j = api_get("https://ftl.fandom.com/api.php?action=parse&page=$enc&prop=wikitext&format=json&formatversion=2&redirects=1");
  my $d = eval { JSON::PP::decode_json($j) };
  if ($d && $d->{parse}{wikitext}) {
    open my $o, '>:utf8', $f; print {$o} $d->{parse}{wikitext}; close $o;
    $n++;
  } else {
    print "  MISS: $t\n";
  }
}
print "Скачано: $n\n";

# 3) сопоставление с ID квестов
open my $qf, '<:raw', '/c/Users/tstes/AppData/Local/Temp/ftl-research/quests.json' or die $!;
local $/; my $qj = <$qf>; close $qf;
my @quests = @{JSON::PP::decode_json($qj)->{quests}};
print "\n== Сопоставление квестов ==\n";
for my $q (@quests) {
  my $id = $q->{id};
  my @hits;
  for my $t (sort keys %titles) {
    my $f = "$dir/pages/$t.txt"; $f =~ s/[\/]/_/g; $f =~ s/[^\w.\- ]/_/g;
    next unless -f $f;
    open my $pf, '<:utf8', $f; local $/; my $txt = <$pf>; close $pf;
    next unless defined $txt;
    my $base = $id;
    $base =~ s/_(?:LIST|ARRIVE|QUEST2?|2FAKE|2REAL)$//;   # суффиксы цепочек
    push @hits, $t if $txt =~ /\Q$id\E/ || $txt =~ /\Q$base\E/;
  }
  print "$id => ", (@hits ? join('; ', @hits) : 'НЕ НАЙДЕНО'), "\n";
}
