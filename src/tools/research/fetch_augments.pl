#!/usr/bin/perl
# ОДНОРАЗОВЫЙ исследовательский скрипт: пути заточены под момент написания,
# к текущей схеме src/data не приспособлен. В репозитории — как история происхождения данных.
# Скачивает страницу вики «Augments» (эффекты скрытых аугментаций) в aug_wiki/.
use strict; use warnings; use utf8;
use JSON::PP;
use Encode qw(decode);
binmode STDOUT, ':encoding(UTF-8)';

my $UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36';
my $dir = '/c/Users/tstes/AppData/Local/Temp/ftl-research/aug_wiki';
mkdir $dir unless -d $dir;

sub api_get {
  my $url = shift;
  my $out = `curl -s -m 60 -A "$UA" "$url"`;
  select(undef,undef,undef,0.4);
  return decode('UTF-8', $out);
}

for my $t ('Augments', 'Augmentations') {
  my $j = api_get("https://ftl.fandom.com/api.php?action=parse&page=$t&prop=wikitext&format=json&formatversion=2&redirects=1");
  my $d = eval { JSON::PP::decode_json($j) };
  if ($d && $d->{parse}{wikitext}) {
    open my $o, '>:utf8', "$dir/$t.txt"; print {$o} $d->{parse}{wikitext}; close $o;
    print "OK: $t (", length($d->{parse}{wikitext}), " знаков)\n";
  } else {
    print "MISS: $t\n";
  }
}
