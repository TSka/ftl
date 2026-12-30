# ОДНОРАЗОВЫЙ исследовательский скрипт: пути заточены под момент написания,
# к текущей схеме src/data не приспособлен. В репозитории — как история происхождения данных.
use strict; use warnings; use utf8;
use Encode qw(decode);
binmode STDOUT, ':encoding(UTF-8)';
my $dat = "/e/Games/Steam Games/steamapps/common/FTL Faster Than Light/ftl.dat";
open my $f, '<:raw', $dat or die $!; local $/; my $raw = <$f>; close $f;
my %keys;
while ($raw =~ /name="((?:text_|event_)?BOSS_[A-Z0-9_]+)" language="ru">([^<]{1,100})/g) {
  $keys{$1} = $2;
}
for my $k (sort keys %keys) { print "$k :: ", decode("UTF-8", substr($keys{$k}, 0, 88)), "\n" }
