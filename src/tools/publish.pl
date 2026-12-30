#!/usr/bin/perl
# Публикация index.html на GitHub Pages: ветка gh-pages (сирота) ровно из двух файлов —
# index.html (блоб из HEAD) и пустой .nojekyll (отключает Jekyll). Без переключения веток
# в рабочем дереве: git hash-object/mktree/commit-tree + push --force.
# Использование: perl src/tools/publish.pl [--no-push]
use strict;
use warnings;

my $push = !grep { $_ eq '--no-push' } @ARGV;

# 1. блоб закоммиченного index.html (рабочее дерево не участвует: сайт всегда равен main)
my $blob = `git rev-parse --verify HEAD:index.html`;
chomp $blob;
die "index.html не закоммичен (нет в HEAD) — сначала сделайте коммит\n" if $?;
die "странно: blob=$blob\n" unless $blob =~ /^[0-9a-f]{40}$/;

# 2. пустой .nojekyll
my $nojekyll = `printf '' | git hash-object -w --stdin`;
chomp $nojekyll;
die "hash-object failed\n" unless $nojekyll =~ /^[0-9a-f]{40}$/;

# 3. дерево из двух файлов
my $tree = `printf '100644 blob %s\tindex.html\n100644 blob %s\t.nojekyll\n' "$blob" "$nojekyll" | git mktree`;
chomp $tree;
die "mktree failed\n" unless $tree =~ /^[0-9a-f]{40}$/;

# 4. коммит-сирота
my $short = substr(`git rev-parse --short HEAD`, 0, 7);
my $commit = `git commit-tree "$tree" -m "GitHub Pages: index.html из main\@$short"`;
chomp $commit;
die "commit-tree failed\n" unless $commit =~ /^[0-9a-f]{40}$/;

print "blob    $blob (HEAD:index.html)\n";
print "tree    $tree (index.html + .nojekyll)\n";
print "commit  $commit (сирота)\n";

# 5. push в gh-pages (force: ветка публикуется заново целиком)
if ($push) {
  system("git push --force origin \"$commit:refs/heads/gh-pages\"") == 0
    or die "push failed\n";
  print "OK: gh-pages обновлена ($commit)\n";
  print "Если источник Pages ещё не переключён — однократно:\n";
  print "  gh api -X PUT repos/TSka/ftl/pages -f 'source[branch]=gh-pages' -f 'source[path]=/'\n";
} else {
  print "--no-push: на публикацию ушло бы\n  git push --force origin $commit:refs/heads/gh-pages\n";
}
