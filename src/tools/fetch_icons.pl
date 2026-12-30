#!/usr/bin/perl
# Скачивает иконки оружия с FTL Wiki (Fandom) в указанную папку
# и проверяет каждую: сигнатура PNG + размеры из IHDR совпадают с ожидаемыми.
# Использование: perl src/tools/fetch_icons.pl src/icons
# (иконки оружия лежат в src/icons; папка указывается аргументом)
use strict;
use warnings;
use URI::Escape qw(uri_escape_utf8);

my $outdir = shift @ARGV or die "Использование: perl fetch_icons.pl <папка-иконок>\n";
die "Нет папки $outdir\n" unless -d $outdir;

my $UA     = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';
my $REF    = 'https://ftl.fandom.com/wiki/Weapons';
my $ACCEPT = 'image/png,image/*;q=0.8,*/*;q=0.5';

# файл | хеш-путь на CDN | ожидаемая ширина x высота (из API imageinfo)
my @icons = (
  ['Basic_Laser.png',                   '9/99', 49, 16],
  ['Burst_Laser_I.png',                 '8/8e', 53, 16],
  ['Burst_Laser_II.png',                '9/95', 59, 21],
  ['Burst_Laser_III.png',               '6/66', 62, 23],
  ['Heavy_Laser_I.png',                 '1/14', 58, 26],
  ['Heavy_Laser_II.png',                '9/95', 67, 28],
  ['Hull_Laser_1&2.png',                'e/e1', 63, 22],
  ['Chain_Laser_Weapon_2-1.png',        '1/14', 48, 22],
  ['Chain_Vulcan.png',                  '8/81', 67, 28],
  ['Laser_Charger_I.png',               '5/5c', 49, 27],
  ['Charge_Laser_II_Weapon.png',        '0/0e', 47, 37],
  ['Flak_Gun_I.png',                    '6/64', 51, 37],
  ['Flak_Gun_II.png',                   '9/99', 53, 37],
  ['Minibeam.png',                      '8/83', 33, 24],
  ['Pike_Beam.png',                     '7/73', 71, 26],
  ['Hull_Beam.png',                     '4/4a', 62, 26],
  ['Halberd_Beam.png',                  'd/d9', 41, 30],
  ['Glaive.png',                        'e/e9', 75, 33],
  ['Fire_Beam.png',                     '4/47', 52, 28],
  ['Antibiobeam.png',                   'f/f7', 46, 30],
  ['Ion_Blast.png',                     '5/5d', 43, 25],
  ['Ion_Blast_2.png',                   'e/ec', 54, 27],
  ['Heavy_Ion.png',                     '2/2e', 50, 27],
  ['Ion_Stunner_Weapon.png',            'd/dd', 43, 27],
  ['Charge_Ion_Weapon.png',             'a/a9', 38, 33],
  ['Chain_Ion.png',                     'c/cb', 54, 31],
  ['Artemis,_Pegasus_Missiles.png',     '4/40', 44, 25],
  ['Hermes,_Breach,_Hull_Missiles.png', '9/95', 55, 26],
  ['Swarm.png',                         '1/1e', 45, 27],
  ['S._Bomb.png',                       '4/4a', 44, 30],
  ['Breach_Bomb_1&2.png',               'f/fb', 47, 31],
  ['Firebomb.png',                      'b/b0', 46, 30],
  ['Ion_Bomb.png',                      'e/eb', 46, 31],
  ['Stun_Bomb_n.png',                   'b/b3', 46, 31],
  ['Healing_Burst.png',                 '9/9e', 46, 30],
  ['Repair_Burst.png',                  '0/0e', 44, 30],
  ['FTL_Lock_B..png',                   'a/a2', 46, 33],
  ['FTL_Crystal_B._l.png',              '9/9e', 52, 24],
  ['Crystal_Burst_2.png',               'a/a6', 61, 35],
  ['Heavy_Crystal_1.png',               '2/21', 63, 37],
  ['Heavy_Crystal_2.png',               '2/23', 69, 47],
);

my ($ok, $fail) = (0, 0);
for my $e (@icons) {
  my ($name, $path, $w, $h) = @$e;
  my $enc   = uri_escape_utf8($name);
  my $url   = "https://static.wikia.nocookie.net/ftl/images/$path/$enc/revision/latest?format=original";
  my $dest  = "$outdir/$name";

  system('curl', '-s', '-m', '60', '-A', $UA,
         '-H', "Referer: $REF", '-H', "Accept: $ACCEPT",
         '-o', $dest, $url) == 0 or do { print "FAIL(curl)  $name\n"; $fail++; select(undef,undef,undef,0.3); next };
  select(undef,undef,undef,0.3);   # пауза между запросами

  unless (-f $dest && -s $dest) { print "FAIL(empty) $name\n"; $fail++; next }
  open my $fh, '<:raw', $dest or do { print "FAIL(open)  $name\n"; $fail++; next };
  local $/; my $data = <$fh>; close $fh;

  unless (substr($data, 0, 8) eq "\x89PNG\r\n\x1a\n") { print "FAIL(png)   $name\n"; $fail++; next }
  my ($gw, $gh) = unpack('NN', substr($data, 16, 8));
  if ($gw == $w && $gh == $h) { print "OK  $name  ${w}x${h}\n"; $ok++ }
  else { printf "FAIL(dims)  %s  ждём %dx%d, получили %dx%d\n", $name, $w, $h, $gw, $gh; $fail++ }
}
print "\nИтого: OK=$ok FAIL=$fail (всего ".scalar(@icons).")\n";
exit($fail ? 1 : 0);
