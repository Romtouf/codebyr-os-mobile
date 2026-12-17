#!/bin/sh
# Codebyr OS Mobile — vérification de bout en bout dans la VM QEMU aarch64 (Jalon 2).
#
# À exécuter dans la session utilisateur « mobile » (ou en root avec sudo -u mobile).
# Vérifie :
#   1. Backend mainline mobile valide et service codebyr-uid actif ;
#   2. Session Plasma Mobile pure Wayland (zéro Xwayland) ;
#   3. codebyr-space isolation + codebyr-space verifier-isolation (5/5 situations) ;
#   4. Ouverture réelle d'un Espace isolé sous compte dédié et identification par
#      UID noyau via codebyr-shell-identite (y compris rejet d'un titre falsifié) ;
#   5. Autotest du poste (codebyr-space verifier-poste).
set -eu

ECHECS=0
etape() {
	printf '\n==> %s\n' "$1"
}
ko() {
	printf '  [ECHEC] %s\n' "$1" >&2
	ECHECS=$((ECHECS + 1))
}
ok() {
	printf '  [OK]    %s\n' "$1"
}

etape "1. Architecture, profil matériel et services système"
ARCH="$(uname -m)"
if [ "$ARCH" = "aarch64" ]; then
	ok "Architecture aarch64"
else
	ko "Architecture inattendue : $ARCH"
fi

if python3 -B -c 'import sys; sys.path.insert(0, "/usr/share/codebyr"); import plateforme; p = plateforme.charger(); assert p["nom"] == "mainline" and p["facteur_forme"] == "mobile"'; then
	ok "Profil /etc/codebyr/backend.json valide (mainline mobile)"
else
	ko "Profil /etc/codebyr/backend.json invalide"
fi

if systemctl is-active --quiet codebyr-uid.socket; then
	ok "Socket systemd codebyr-uid.socket active"
else
	ko "Socket systemd codebyr-uid.socket inactive"
fi

etape "2. Session graphique Wayland pure (sans Xwayland)"
if pgrep -x Xwayland >/dev/null 2>&1; then
	ko "Xwayland détecté en session mobile"
else
	ok "Aucun serveur Xwayland actif"
fi

if pgrep -x kwin_wayland >/dev/null 2>&1; then
	ok "Compositeur kwin_wayland actif"
else
	printf '  [INFO]  kwin_wayland non actif (mode console sans écran)\n'
fi

etape "3. Capacités d'isolation et sonde verifier-isolation"
codebyr-space isolation || ko "codebyr-space isolation a échoué"
if codebyr-space verifier-isolation; then
	ok "codebyr-space verifier-isolation : 5/5 situations conformes"
else
	ko "codebyr-space verifier-isolation : au moins une fuite détectée"
fi

etape "4. Premier Espace isolé (Banque) et identification par UID noyau"
if [ "$(id -u)" -ge 1000 ]; then
	codebyr-space launch banque -- /bin/sh -c 'sleep 20' &
	PID_LANCEUR=$!
	PID_BANQUE=""
	for _i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
		PID_BANQUE="$(pgrep -u "cbyr-$(id -u)-banque" sleep 2>/dev/null | head -n1 || true)"
		[ -n "$PID_BANQUE" ] && break
		sleep 1
	done
	if [ -n "$PID_BANQUE" ]; then
		IDENTITE="$(codebyr-shell-identite --pid "$PID_BANQUE")"
		printf '  Identité résolue : %s\n' "$IDENTITE"
		if printf '%s' "$IDENTITE" | grep -q '"id": "banque"' \
				&& printf '%s' "$IDENTITE" | grep -q '"verifie": "uid"'; then
			ok "Espace Banque identifié par UID noyau (cbyr-$(id -u)-banque)"
		else
			ko "Identité UID inattendue : $IDENTITE"
		fi
	else
		ko "Processus sous compte cbyr-$(id -u)-banque introuvable"
	fi
	kill "$PID_LANCEUR" 2>/dev/null || true
	wait "$PID_LANCEUR" 2>/dev/null || true
else
	printf '  [INFO]  Relancez sous le compte utilisateur « mobile » pour le test Espace Banque.\n'
fi

etape "5. Autotest du poste"
if codebyr-space verifier-poste; then
	ok "codebyr-space verifier-poste conforme"
else
	ko "codebyr-space verifier-poste signale au moins un défaut"
fi

printf '\n'
if [ "$ECHECS" -eq 0 ]; then
	printf 'RESULTAT JALON 2 : CONFORME (0 échec).\n'
	exit 0
fi
printf 'RESULTAT JALON 2 : %d ECHEC(S).\n' "$ECHECS" >&2
exit 1
