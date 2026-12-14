
#!/bin/bash

EXCLUDES=()

exclude() {

    for arg in "$@"; do

        case "$arg" in

            --exclude=*)
                # Extraer el valor después del signo =
                paquete="${arg#*=}"

                # Validar que no esté vacío
                if [[ -z "$paquete" ]]; then
                    echo "ERROR: Debes indicar un paquete para excluir."
                    exit 1
                fi

                EXCLUDES+=("$arg")
                ;;

            *)
                echo "ERROR: Parámetro incorrecto: $arg"
                echo "Uso correcto: ./prueba.sh --exclude=paquete"
                exit 1
                ;;

        esac

    done
}

# Validar los parámetros recibidos
exclude "$@"

# Ejecutar actualización
dnf update -y "${EXCLUDES[@]}"
