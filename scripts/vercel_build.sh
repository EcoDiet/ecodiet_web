#!/usr/bin/env bash
# Aperçu de l'app sur Vercel, dans un projet dédié à l'app (racine du dépôt).
# Le projet Vercel « ecodiet-web », lui, ne compile que server/auth.
#
# Vercel n'a pas Flutter :
#   install : télécharge Flutter (même version que deploy.yml) et les paquets ;
#   build   : compile l'app avec les variables de l'environnement Vercel.
#
# Réglages du projet Vercel (Settings > Build and Deployment), et non dans un
# vercel.json : le projet « ecodiet-web » lirait aussi un vercel.json placé à
# la racine du dépôt, et y lancerait ce script depuis server/auth.
#   Install Command    bash scripts/vercel_build.sh install
#   Build Command      bash scripts/vercel_build.sh build
#   Output Directory   build/web
#   Ignored Build Step Only build pre-production (main reste sur GitHub Pages)
#
# Variables à définir dans Vercel, pour l'environnement Preview seulement :
#   DATA_PROVIDER=supabase, SUPABASE_URL et SUPABASE_ANON_KEY (clé publique).
# Sans elles, la compilation s'arrête : ce projet sert à essayer Supabase.
set -euo pipefail

FLUTTER_VERSION="3.44.0"
FLUTTER_DIR="${FLUTTER_DIR:-$PWD/.vercel-flutter}"
FLUTTER="$FLUTTER_DIR/bin/flutter"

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

build() {
  if [ "${DATA_PROVIDER:-}" != "supabase" ] ||
    [ -z "${SUPABASE_URL:-}" ] || [ -z "${SUPABASE_ANON_KEY:-}" ]; then
    echo "Il manque DATA_PROVIDER=supabase, SUPABASE_URL ou SUPABASE_ANON_KEY" \
      "dans les variables Vercel (environnement Preview)." >&2
    exit 1
  fi
  "$FLUTTER" --suppress-analytics build web --release \
    --dart-define=DATA_PROVIDER="$DATA_PROVIDER" \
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
