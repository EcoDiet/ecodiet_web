#!/usr/bin/env bash
# Site bêta de l'app sur Vercel (projet ecodiet_app), compilé depuis la
# branche beta. Le site public reste sur GitHub Pages, compilé depuis main.
#
# Vercel n'a pas Flutter :
#   install : télécharge Flutter (même version que deploy.yml) et les paquets ;
#   build   : contrôle le code (mise en forme, analyse, tests), puis compile
#             l'app avec les variables de l'environnement Vercel. Au moindre
#             échec, rien n'est publié : la version précédente reste en ligne.
#
# Réglages du projet Vercel (Settings > Build and Deployment), et non dans un
# vercel.json : tout autre projet Vercel relié au dépôt lirait aussi un
# vercel.json placé à la racine, et y lancerait ce script depuis son propre
# dossier (constaté avec l'ancien projet de server/auth).
#   Install Command    bash scripts/vercel_build.sh install
#   Build Command      bash scripts/vercel_build.sh build
#   Output Directory   build/web
#   Ignored Build Step Only build production
# Et dans Settings > Environments > Production : branche « beta ». Seule cette
# branche est donc compilée ; les autres branches ne déclenchent rien.
#
# Variables à définir dans Vercel, pour l'environnement Production :
#   SUPABASE_URL (projet Supabase bêta) et SUPABASE_ANON_KEY (sa clé
#   publique). Sans elles, la compilation s'arrête.
set -euo pipefail

FLUTTER_VERSION="3.44.0"
FLUTTER_DIR="${FLUTTER_DIR:-$PWD/.vercel-flutter}"
FLUTTER="$FLUTTER_DIR/bin/flutter"
DART="$FLUTTER_DIR/bin/dart"

install() {
  if ! command -v unzip >/dev/null 2>&1; then
    dnf install -y unzip
  fi
  if [ ! -x "$FLUTTER" ]; then
    git clone --quiet --depth 1 --branch "$FLUTTER_VERSION" \
      https://github.com/flutter/flutter.git "$FLUTTER_DIR"
  fi
  "$FLUTTER" --suppress-analytics --version
  "$FLUTTER" --suppress-analytics pub get
}

# Mêmes contrôles que deploy.yml pour le site public. La mise en forme se
# vérifie après « pub get » (fait par install) : le style dépend de la version
# du langage, que dart lit dans les fichiers créés par cette commande.
check() {
  "$DART" --suppress-analytics format --output=none --set-exit-if-changed \
    lib test
  "$FLUTTER" --suppress-analytics analyze
  "$FLUTTER" --suppress-analytics test
}

build() {
  if [ -z "${SUPABASE_URL:-}" ] || [ -z "${SUPABASE_ANON_KEY:-}" ]; then
    echo "Il manque SUPABASE_URL ou SUPABASE_ANON_KEY" \
      "dans les variables Vercel (environnement Production)." >&2
    exit 1
  fi
  # La valeur finit dans le JavaScript de l'app : seule la clé publique y a
  # sa place. Le message ne montre jamais la valeur reçue.
  case "$SUPABASE_ANON_KEY" in
    sb_publishable_*) ;;
    sb_secret_*)
      echo "SUPABASE_ANON_KEY contient une clé SECRÈTE de Supabase : elle ne" \
        "doit jamais aller dans l'app. Mettre la clé publique (sb_publishable_…)," \
        "puis remplacer la clé secrète dans Supabase, car elle a circulé." >&2
      exit 1
      ;;
    *)
      echo "SUPABASE_ANON_KEY n'est pas une clé publique Supabase : elle doit" \
        "commencer par sb_publishable_ (Supabase > Project Settings > API Keys)." >&2
      exit 1
      ;;
  esac
  case "$SUPABASE_URL" in
    https://*.supabase.co) ;;
    *)
      echo "SUPABASE_URL doit être de la forme https://<ref>.supabase.co." >&2
      exit 1
      ;;
  esac
  check
  "$FLUTTER" --suppress-analytics build web --release \
    --dart-define=SUPABASE_URL="$SUPABASE_URL" \
    --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY"
}

case "${1:-}" in
  install) install ;;
  build) build ;;
  *)
    echo "usage : $0 install|build" >&2
    exit 2
    ;;
esac
