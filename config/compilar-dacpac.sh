#!/usr/bin/env bash
set -euo pipefail

# Compila el esquema de cada proyecto, sin conectarse a SQL Server.
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
shopt -s nullglob
projects=(Modules/*/*.sqlproj)
if (("${#projects[@]}" == 0)); then
    echo "No se encontraron proyectos SQL." >&2
    exit 1
fi

output="$PWD/bin/dacpac"
mkdir -p "$output"
for project in "${projects[@]}"; do
    name="$(basename "$project" .sqlproj)"
    rm -f -- "$output/$name.dacpac"
    # La versión del SDK SQL del proyecto falla con el host de tareas separado de .NET 10 en Linux.
    dotnet build "$project" --configuration Release --output "$output" --no-incremental -p:UseTaskHostFactory=false
    test -s "$output/$name.dacpac" || { echo "Falta el DACPAC de $name." >&2; exit 1; }
done
