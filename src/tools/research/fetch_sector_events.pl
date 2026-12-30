#!/usr/bin/perl
# ОДНОРАЗОВЫЙ исследовательский скрипт: пути заточены под момент написания,
# к текущей схеме src/data не приспособлен. В репозитории — как история происхождения данных.
# Дособирает страницы всех категорий «* Events» и повторяет сопоставление квестов.
use strict; use warnings; use utf8;
use JSON::PP;
use Encode qw(decode);
binmode STDOUT, ':encoding(UTF-8)';

my $UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36';
my $dir = '/c/Users/tstes/AppData/Local/Temp/ftl-research/quests_wiki';

sub api_get {
  my $url = shift;
  my $out = `curl -s -m 60 -A "$UA" "$url"`;
  select(undef,undef,undef,0.5);
  return decode('UTF-8', $out);
}

# 1) все категории, кончающиеся на "Events"
my @cats;
{
  my $j = api_get('https://ftl.fandom.com/api.php?action=query&list=allcategories&aclimit=500&format=json&formatversion=2');
  my $d = JSON::PP::decode_json($j);
  @cats = map { $_->{'*'} } @{$d->{query}{allcategories}};
  @cats = grep { /Events\s*$/ && !/^Events/ } @cats;
}
print "Категорий с событиями: ", scalar(@cats), "\n";
print "  $_\n" for @cats;

# 2) участники
my %titles;
for my $cat (@cats) {
  (my $enc = $cat) =~ s/ /_/g;
  my $j = api_get("https://ftl.fandom.com/api.php?action=query&list=categorymembers&cmtitle=Category:$enc&cmlimit=500&format=json&formatversion=2");
  my $d = eval { JSON::PP::decode_json($j) };
  for my $m (@{$d->{query}{categorymembers} // []}) { $titles{$m->{title}} = 1 }
}
print "Страниц всего: ", scalar(keys %titles), "\n";

# 3) скачивание
my ($ok, $miss) = (0, 0);
for my $t (sort keys %titles) {
  (my $f = "$dir/pages/$t.txt") =~ s/[^\w.\- ]/_/g;
  if (-f $f && -s $f > 50) { $ok++; next }
  (my $enc = $t) =~ s/ /_/g; $enc =~ s/\?/%3F/g;
  my $j = api_get("https://ftl.fandom.com/api.php?action=parse&page=$enc&prop=wikitext&format=json&formatversion=2&redirects=1");
  my $d = eval { JSON::PP::decode_json($j) };
  if ($d && $d->{parse}{wikitext}) {
    open my $o, '>:utf8', $f; print {$o} $d->{parse}{wikitext}; close $o;
    $ok++;
  } else { $miss++; print "  MISS: $t\n" }
}
print "Скачано всего: $ok, пропущено: $miss\n";

# 4) сопоставление (включая q_*.txt из первого захода)
open my $qf, '<:raw', '/c/Users/tstes/AppData/Local/Temp/ftl-research/quests.json' or die $!;
local $/; my $qj = <$qf>; close $qf;
my @quests = @{JSON::PP::decode_json($qj)->{quests}};

opendir my $dh, "$dir/pages" or die $!;
my %pages;
while (my $f = readdir $dh) {
  next unless $f =~ /\.txt$/;
  open my $pf, '<:utf8', "$dir/pages/$f" or next;
  local $/; my $txt = <$pf>; close $pf;
  $pages{$f} = $txt if defined $txt;
}
opendir my $dh2, $dir or die $!;
while (my $f = readdir $dh2) {
  next unless $f =~ /^q_[A-Z]/;
  open my $pf, '<:utf8', "$dir/$f" or next;
  local $/; my $txt = <$pf>; close $pf;
  $pages{$f} = $txt if defined $txt;
}

print "\n== Сопоставление ==\n";
for my $q (@quests) {
  my $id = $q->{id};
  my @hits;
  for my $f (sort keys %pages) {
    my $txt = $pages{$f};
    my $base = $id;
    $base =~ s/_(?:LIST|ARRIVE|QUEST2?|2FAKE|2REAL)$//;
    push @hits, $f if $txt =~ /\Q$id\E/ || $txt =~ /\Q$base\E/;
  }
  print "$id => ", (@hits ? join('; ', @hits) : 'НЕ НАЙДЕНО'), "\n";
}
