#!/bin/sh
# sign-extension.sh — fait signer le bouclier anti-hameçonnage par Mozilla,
# puis l'installe dans le dépôt Codebyr OS Mobile.
#
# Usage :
#   AMO_KEY=... AMO_SECRET=... sh scripts/sign-extension.sh
set -e

REPO="${CODEBYR_REPO:-$(cd "$(dirname "$0")/.." && pwd)}"
SRC="$REPO/core/usr/share/codebyr/antiphishing"
SIGNES="$SRC/signed"
OUT="$REPO/build-signature"
IDENTIFIANTS="${CODEBYR_AMO_FICHIER:-$HOME/.codebyr-amo}"

echo "==> Bouclier anti-hameçonnage — signature Mozilla"

if command -v web-ext >/dev/null 2>&1; then
	WEBEXT="web-ext"
elif command -v npx >/dev/null 2>&1; then
	WEBEXT="npx --yes web-ext"
else
	echo "ERREUR : web-ext introuvable. Installez-le : npm install -g web-ext" >&2
	exit 1
fi

if [ -z "${AMO_KEY:-}" ] || [ -z "${AMO_SECRET:-}" ]; then
	if [ -f "$IDENTIFIANTS" ]; then
		# shellcheck disable=SC1090
		. "$IDENTIFIANTS"
	fi
fi
if [ -z "${AMO_KEY:-}" ] || [ -z "${AMO_SECRET:-}" ]; then
	echo "ERREUR : identifiants AMO_KEY / AMO_SECRET absents ($IDENTIFIANTS)." >&2
	exit 1
fi

version="$(grep '"version"' "$SRC/manifest.json" | head -n1 \
	| sed 's/.*"version"[^"]*"\([^"]*\)".*/\1/')"
[ -n "$version" ] || { echo "ERREUR : version illisible dans manifest.json." >&2; exit 1; }
echo "    Version à signer : $version"
for ancien in "$SIGNES"/*.xpi; do
	[ -e "$ancien" ] || continue
	deja="$(basename "$ancien" .xpi | sed 's/.*-//')"
	if [ "$deja" = "$version" ]; then
		echo "ERREUR : la version $version a déjà été signée ($(basename "$ancien"))." >&2
		exit 1
	fi
done

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
CODE="content.js rendu.js background.js alerte.html alerte.js filtre.js refus.html refus.js"
cp "$SRC/manifest.json" "$STAGE/"
for fichier in $CODE; do
	cp "$SRC/$fichier" "$STAGE/"
done
cp -r "$SRC/_locales" "$STAGE/"
[ -f "$SRC/.amo-upload-uuid" ] && cp "$SRC/.amo-upload-uuid" "$STAGE/"

mkdir -p "$OUT"
$WEBEXT sign --channel=unlisted \
	--source-dir "$STAGE" \
	--artifacts-dir "$OUT" \
	--api-key "$AMO_KEY" \
	--api-secret "$AMO_SECRET"

[ -f "$STAGE/.amo-upload-uuid" ] && cp "$STAGE/.amo-upload-uuid" "$SRC/"

nouveau="$(ls -1t "$OUT"/*.xpi 2>/dev/null | head -n1)"
[ -n "$nouveau" ] || { echo "ERREUR : aucun .xpi produit." >&2; exit 1; }
mkdir -p "$SIGNES"
rm -f "$SIGNES"/*.xpi
cp "$nouveau" "$SIGNES/"
echo "==> Installé : $SIGNES/$(basename "$nouveau")"

POLITIQUE="$REPO/core/usr/lib/firefox-esr/distribution/policies.json"
sed -i "s#\"install_url\": \"file:///usr/share/codebyr/antiphishing/signed/[^\"]*\"#\"install_url\": \"file:///usr/share/codebyr/antiphishing/signed/$(basename "$nouveau")\"#" "$POLITIQUE"
grep -q "signed/$(basename "$nouveau")\"" "$POLITIQUE" || {
	echo "ERREUR : la politique Firefox ne désigne pas le nouveau .xpi : $POLITIQUE" >&2
	exit 1
}
echo "    Politique Firefox : désigne $(basename "$nouveau")"
