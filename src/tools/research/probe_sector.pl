# ОДНОРАЗОВЫЙ исследовательский скрипт: пути заточены под момент написания,
# к текущей схеме src/data не приспособлен. В репозитории — как история происхождения данных.
use strict; use warnings; use utf8;
binmode STDOUT, ':encoding(UTF-8)';
my $dat = "/e/Games/Steam Games/steamapps/common/FTL Faster Than Light/ftl.dat";
open my $f, '<:raw', $dat or die $!; local $/; my $raw = <$f>; close $f;
my $q = index($raw, '<event name="NEUTRAL_ENGI" min=');
my $chunk = substr($raw, $q - 700, 1400);
$chunk =~ s/\r//g; $chunk =~ s/\n+/\n/g;
print $chunk;
