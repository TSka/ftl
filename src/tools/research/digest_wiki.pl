#!/usr/bin/perl
# ОДНОРАЗОВЫЙ исследовательский скрипт: пути заточены под момент написания,
# к текущей схеме src/data не приспособлен. В репозитории — как история происхождения данных.
# Компактные выдержки wikitext: без шаблонов-ссылок и служебного мусора.
use strict; use warnings; use utf8;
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
    next if $name =~ /^mod_/;
    $pages{$name} = $txt if defined $txt && length $txt;
  }
}
for my $name (sort keys %pages) {
  my $t = $pages{$name};
  $t =~ s/\{\{[^}]*\}\}//g;                # шаблоны
  $t =~ s/<ref[^>]*\/>//g;                 # сноски
  $t =~ s/<ref[^>]*>.*?<\/ref>//gs;
  $t =~ s/\[\[([^\]|]*)\|([^\]]*)\]\]/$2/g; # [[a|b]] → b
  $t =~ s/\[\[([^\]]*)\]\]/$1/g;           # [[a]] → a
  $t =~ s/'''?//g;                          # жирный/курсив
  $t =~ s/\n{3,}/\n\n/g;
  print "===== $name =====\n";
  print substr($t, 0, 1900);
  print "\n\n";
}
