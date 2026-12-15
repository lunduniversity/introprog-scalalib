echo "*** Generating docs and copy api to fileadmin then zip it for local download"
set -x

SCALAVERSION=3.3.7
# clean first: scaladoc does not track the -doc-root-content file (docs/index.md) as an input, so
# after editing only that file a plain `sbt doc` says "up to date" and publishes the old start page.
sbt clean doc

# fileadmin.cs.lth.se is only reachable from the LU network or via VPN (since 2026-12). Off VPN,
# ssh/scp do not fail fast: they wait for the TCP timeout, often a minute or more per call. So probe
# the ssh port first, with a 5 s limit, and skip the fileadmin copy with a hint instead of hanging.
# A plain TCP probe tests the network only, not login, so it works with any ssh auth setup.
# ConnectTimeout on ssh/scp guards against a connection that dies after the probe.
if timeout 5 bash -c '</dev/tcp/fileadmin.cs.lth.se/22' 2>/dev/null
then
  FILEADMIN_OK=yes
  ssh -o ConnectTimeout=10 $LUCATID@fileadmin.cs.lth.se rm -r pgk/api
  scp -o ConnectTimeout=10 -r target/scala-$SCALAVERSION/api $LUCATID@fileadmin.cs.lth.se:/Websites/Fileadmin/pgk/
else
  FILEADMIN_OK=no
  echo "!!! fileadmin.cs.lth.se is not reachable: turn on LU VPN (or use the LU network) and re-run."
  echo "    SKIPPING the fileadmin copy; the GitHub Pages step below still runs."
fi

# Also publish to GitHub Pages. Since 2026-12 fileadmin.cs.lth.se is only reachable from the LU
# network or via VPN, so students without VPN read the docs at https://lunduniversity.github.io/pgk/api/
# This assumes a clone of github.com/lunduniversity/lunduniversity.github.io at WEB_LOCAL_GITHUB.
WEB_LOCAL_GITHUB=../lunduniversity.github.io
WEB_DEST=pgk/api
# Pull BEFORE copying: commits pushed from elsewhere would otherwise make the push below fail with
# "rejected (fetch first)". --ff-only never merges or rewrites; if the clone has diverged it stops,
# and the GitHub Pages update is skipped with a message instead of making a mess.
if (cd $WEB_LOCAL_GITHUB && git pull --ff-only)
then
  # rsync -a --delete instead of cp -r: it also REMOVES pages that no longer exist in the new docs
  # (a renamed or deleted class), the same thing the `rm -r pgk/api` above does on fileadmin.
  # cp -r would leave such stale pages behind, still reachable. The trailing slashes matter: they
  # sync the CONTENTS of api/ into pgk/api/ instead of creating pgk/api/api/.
  rsync -a --delete target/scala-$SCALAVERSION/api/ $WEB_LOCAL_GITHUB/$WEB_DEST/
  # git add -A also stages the deletions; git commit fails (and the push is skipped) when nothing
  # changed, which is fine.
  (cd $WEB_LOCAL_GITHUB && git add -A $WEB_DEST && git commit -m "update pgk/api (introprog-scalalib docs)" && git push)
else
  echo "!!! could not fast-forward $WEB_LOCAL_GITHUB: SKIPPING the GitHub Pages update"
fi

cd target/scala-$SCALAVERSION/
zip -rv api.zip api
[ "$FILEADMIN_OK" = yes ] && scp -o ConnectTimeout=10 api.zip $LUCATID@fileadmin.cs.lth.se:/Websites/Fileadmin/pgk/
cd ../..
