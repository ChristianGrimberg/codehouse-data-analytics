#!/usr/bin/env bash
# Genera un archivo SQL para revisar. Nunca ejecuta Publish ni el SQL generado.
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Uso: bash config/plan-03-entrega.sh /ruta/03.Entrega.dacpac /ruta/nuevo-plan.sql" >&2
    exit 2
fi

dacpac=$1
output=$2
if [[ ! -f "$dacpac" || "${dacpac##*/}" != '03.Entrega.dacpac' ]]; then
    echo 'Se requiere un archivo existente llamado 03.Entrega.dacpac.' >&2
    exit 2
fi
if [[ "$output" != *.sql || -e "$output" || -L "$output" ]]; then
    echo 'Elegí una ruta nueva con extensión .sql (no se sobrescriben archivos).' >&2
    exit 2
fi

# Instancia LocalDB nombrada e independiente de MSSQLLocalDB.
# No se aceptan overrides de destino, perfiles de publicación ni argumentos extra.
pending=$(mktemp -d)
trap 'rm -rf -- "$pending"' EXIT

if ! command -v sqlpackage.exe >/dev/null || ! command -v cygpath >/dev/null; then
    echo 'Ejecutá con Git Bash en Windows y SqlPackage.exe en el PATH.' >&2
    exit 2
fi

dacpac_win=$(cygpath -aw -- "$dacpac")
output_win=$(cygpath -aw -- "$pending/plan.sql")
MSYS2_ARG_CONV_EXCL='*' sqlpackage.exe /Action:Script \
    "/SourceFile:$dacpac_win" \
    '/TargetConnectionString:Server=(localdb)\CodehouseDacpacSmoke;Database=Codehouse03EntregaScratch;Integrated Security=True;Encrypt=True;TrustServerCertificate=True' \
    "/OutputPath:$output_win" \
    /p:IgnorePreDeployScript=True \
    /p:IgnorePostDeployScript=True \
    /p:CreateNewDatabase=False \
    /p:BlockOnPossibleDataLoss=True

test -s "$pending/plan.sql"
# DacFx can emit DROP DATABASE when the target catalog does not yet exist.
# Scan a temporary normalized copy (both UTF-8 and UTF-16) before exposing the plan.
LC_ALL=C tr -d '\000' < "$pending/plan.sql" > "$pending/plan-check.sql"
if LC_ALL=C grep -Eiq 'DROP[[:space:]]+DATABASE' "$pending/plan-check.sql"; then
    echo 'Plan no guardado: contiene DROP DATABASE. Creá primero la base de prueba vacía Codehouse03EntregaScratch en CodehouseDacpacSmoke.' >&2
    exit 2
fi
# noclobber protege también frente a una salida creada durante la generación.
(set -o noclobber; cat -- "$pending/plan.sql" > "$output")
printf 'Plan generado: %s. No se aplicó a la base.\n' "$output"
