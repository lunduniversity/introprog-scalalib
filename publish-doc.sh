echo "*** Generating docs and copy api to fileadmin then zip it for local download"
set -x

SCALAVERSION=3.3.7
# clean first: scaladoc does not track the -doc-root-content file (docs/index.md) as an input, so
# after editing only that file a plain `sbt doc` says "up to date" and publishes the old start page.
sbt clean doc

ssh $LUCATID@fileadmin.cs.lth.se rm -r pgk/api

scp -r target/scala-$SCALAVERSION/api $LUCATID@fileadmin.cs.lth.se:/Websites/Fileadmin/pgk/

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
scp api.zip $LUCATID@fileadmin.cs.lth.se:/Websites/Fileadmin/pgk/
cd ../..
