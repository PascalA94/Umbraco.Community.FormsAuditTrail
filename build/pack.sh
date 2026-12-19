#!/usr/bin/env bash
# Packs one nupkg per Umbraco line into <outdir> (default ./artifacts), each with the client bundle. The lines are the
# second argument (for example "17 18"); without it, every line in eng/lines.txt.
# Line 19 takes its whole version from the tag, so it needs PACK_VERSION (for example PACK_VERSION=19.1.0).
# The client version files stay 0.0.0 in git; this stamps the line's package version into wwwroot/umbraco-package.json
# for the build and pack, then restores it, so the committed tree never changes (the backoffice shows that version).
# Usage: [PACK_VERSION=19.1.0] bash build/pack.sh [outdir] [lines]. Run from the repository root, after the client build and the tests.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-./artifacts}"
lines_arg="${2:-}"
proj=src/Umbraco.Community.FormsAuditTrail/Umbraco.Community.FormsAuditTrail.csproj
manifest=src/Umbraco.Community.FormsAuditTrail/wwwroot/umbraco-package.json
backup="$(mktemp)"
cp "$manifest" "$backup"
trap 'cp "$backup" "$manifest"; rm -f "$backup"' EXIT
mkdir -p "$out"

if [ -n "$lines_arg" ]; then lines="$lines_arg"; else lines="$(grep -E '^[0-9]+$' eng/lines.txt | tr '\n' ' ')"; fi

for line in $lines; do
  extra=()
  if [ "$line" = "19" ]; then
    # The 19 tag carries the whole version, so pack never guesses one from Directory.Build.props.
    [[ "${PACK_VERSION:-}" =~ ^19\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z][0-9A-Za-z.-]*)?$ ]] \
      || { echo "line 19 needs PACK_VERSION such as 19.1.0 (got '${PACK_VERSION:-}')" >&2; exit 1; }
    version="$PACK_VERSION"
    extra=("-p:Version=$version")
  else
    version="$(dotnet msbuild "$proj" "-p:UmbracoMajor=$line" -getProperty:Version | tr -d '[:space:]')"
  fi
  case "$version" in ''|*-) echo "invalid package version '$version' for line $line" >&2; exit 1;; esac
  node -e '
    const fs = require("fs"); const [f, v] = process.argv.slice(1);
    const j = JSON.parse(fs.readFileSync(f, "utf8")); j.version = v;
    fs.writeFileSync(f, JSON.stringify(j, null, 2) + "\n");' "$manifest" "$version"
  dotnet restore "$proj" "-p:UmbracoMajor=$line" --locked-mode -warnaserror:NU1903,NU1904 -v q
  dotnet build "$proj" -c Release --no-restore "-p:UmbracoMajor=$line" ${extra[@]+"${extra[@]}"} -v q
  dotnet pack "$proj" -c Release --no-build "-p:UmbracoMajor=$line" ${extra[@]+"${extra[@]}"} -o "$out" -v q
  cp "$backup" "$manifest"

  # The bundle must ship as a static web asset and no lock file may leak into the package.
  nupkg="$out/Umbraco.Community.FormsAuditTrail.$version.nupkg"
  [ -f "$nupkg" ] || { echo "expected $nupkg was not produced" >&2; exit 1; }
  listing="$(unzip -Z1 "$nupkg")"
  grep -qx 'staticwebassets/index.js' <<<"$listing" || { echo "$nupkg lacks staticwebassets/index.js" >&2; exit 1; }
  if grep -q 'lock\.json' <<<"$listing"; then echo "$nupkg contains a lock file" >&2; exit 1; fi
  echo "packed $line: $version"
done
