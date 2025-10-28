#!/bin/bash

# Colores para mensajes
GREEN="\e[32m"
RED="\e[31m"
YELLOW="\e[33m"
RESET="\e[0m"

# Ruta del log
LOG="./registro_instalacion.log"

# Función para registrar eventos con timestamp
function log_event() {
    echo "$(date "+%Y-%m-%d %H:%M:%S") - $1" >> "$LOG"
}

function activar_ufw() {
    echo -e "${YELLOW}Verificando estado del cortafuegos UFW...${RESET}"
    log_event "Verificando estado de UFW"
    ufw status | grep -q "Status: active"
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}UFW ya está activo.${RESET}"
        log_event "UFW ya estaba activo"
    else
        echo -e "${RED}UFW está inactivo. Activando...${RESET}"
        sudo ufw enable
        echo -e "${GREEN}UFW activado.${RESET}"
        log_event "UFW fue activado correctamente"
    fi
}

function configurar_grupos_usuario() {
    log_event "Verificando grupos de admin.security"
    echo -e "${YELLOW}Verificando que el usuario admin.security pertenezca a los grupos kesladmin y sudo...${RESET}"

    if ! id "admin.security" &>/dev/null; then
        echo -e "${RED}El usuario admin.security no existe.${RESET}"
        log_event "ERROR: admin.security no existe"
        return
    fi

    if ! getent group kesladmin &>/dev/null; then
        echo -e "${RED}Grupo kesladmin no existe. Creándolo...${RESET}"
        sudo groupadd kesladmin
        log_event "Grupo kesladmin creado"
    fi

    if id -nG admin.security | grep -qw kesladmin; then
        echo -e "${GREEN}admin.security ya pertenece a kesladmin.${RESET}"
        log_event "admin.security ya estaba en kesladmin"
    else
        sudo usermod -aG kesladmin admin.security
        echo -e "${GREEN}Agregado a kesladmin.${RESET}"
        log_event "admin.security agregado a kesladmin"
    fi

    if id -nG admin.security | grep -qw sudo; then
        echo -e "${GREEN}admin.security ya pertenece a sudo.${RESET}"
        log_event "admin.security ya estaba en sudo"
    else
        sudo usermod -aG sudo admin.security
        echo -e "${GREEN}Agregado a sudo.${RESET}"
        log_event "admin.security agregado a sudo"
    fi
}

function aplicar_reglas_ufw() {
    log_event "Aplicando reglas UFW"
    echo -e "${YELLOW}Aplicando reglas de cortafuegos...${RESET}"
    reglas=(
        "ufw allow from 172.17.163.0/24 to any port 22 proto tcp"
        "ufw allow from 172.17.160.0/23 to any port 631 proto tcp"
        "ufw allow from 172.17.163.0/24 to any port 139 proto tcp"
        "ufw allow from 172.17.163.0/24 to any port 445 proto tcp"
        "ufw allow from 172.17.163.248 to any port 3322 proto tcp"
        "ufw allow from 172.17.163.249 to any port 3322 proto tcp"
        "ufw allow from 172.17.163.250 to any port 3322 proto tcp"
    )

    for regla in "${reglas[@]}"; do
        if sudo ufw status | grep -Fq "$regla"; then
            echo -e "${GREEN}Regla ya aplicada: $regla${RESET}"
            log_event "Regla ya aplicada: $regla"
        else
            echo -e "${RED}Aplicando: $regla${RESET}"
            sudo $regla
            log_event "Regla aplicada: $regla"
        fi
    done
}

function habilitar_escritorio_remoto() {
    log_event "Iniciando configuración de escritorio remoto GRD en puerto 3322"
    echo -e "${YELLOW}Configurando escritorio remoto GRD en puerto 3322...${RESET}"

    if dpkg -l | grep -qw xrdp; then
        echo -e "${GREEN}xrdp ya está instalado.${RESET}"
        log_event "xrdp ya estaba instalado"
    else
        echo -e "${RED}xrdp no está instalado. Instalando...${RESET}"
        sudo apt-get update
        sudo apt-get install -y xrdp
        log_event "xrdp instalado correctamente"
    fi

    sudo sed -i 's/port=.*/port=3322/' /etc/xrdp/xrdp.ini
    sudo systemctl restart xrdp
    echo -e "${GREEN}Escritorio remoto habilitado en puerto 3322.${RESET}"
    log_event "Escritorio remoto habilitado en puerto 3322"
}

function copiar_claves_ciberseguridad() {
    log_event "Instalando claves ciberseguridad"
    echo -e "${YELLOW}Instalando claves públicas en admin.security...${RESET}"
    usuario="admin.security"
    destino="/home/$usuario/.ssh"
    archivos=("id_dvhcsg_l1.pub" "id_dvhcsg_l2.pub")

    if ! id "$usuario" &>/dev/null; then
        echo -e "${RED}El usuario $usuario no existe.${RESET}"
        log_event "ERROR: $usuario no existe"
        return
    fi

    sudo mkdir -p "$destino"
    sudo touch "$destino/authorized_keys"

    for archivo in "${archivos[@]}"; do
        if [ -f "$archivo" ]; then
            if [ -s "$archivo" ]; then
                if sudo grep -qxFf "$archivo" "$destino/authorized_keys"; then
                    echo -e "${GREEN}Clave ya presente: $archivo${RESET}"
                    log_event "Clave ya presente: $archivo"
                else
                    sudo cat "$archivo" >> "$destino/authorized_keys"
                    echo -e "${GREEN}Clave agregada: $archivo${RESET}"
                    log_event "Clave agregada: $archivo"
                fi
            else
                echo -e "${RED}Archivo vacío: $archivo${RESET}"
                log_event "ERROR: Archivo vacío: $archivo"
            fi
        else
            echo -e "${RED}Archivo no encontrado: $archivo${RESET}"
            log_event "ERROR: Archivo no encontrado: $archivo"
        fi
    done

    sudo chmod 700 "$destino"
    sudo chmod 600 "$destino/authorized_keys"
    sudo chown -R "$usuario:$usuario" "$destino"
    log_event "Finalizada instalación de claves ciberseguridad"
}

function deshabilitar_password_ssh() {
    log_event "Deshabilitando autenticación por contraseña SSH"
    echo -e "${YELLOW}Deshabilitando autenticación por contraseña en SSH...${RESET}"
    sudo sed -i 's/^#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
    sudo sed -i 's/^PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
    sudo systemctl restart ssh
    echo -e "${GREEN}Autenticación por contraseña deshabilitada.${RESET}"
    log_event "Autenticación por contraseña deshabilitada en SSH"
}

function habilitar_grd_gnome() {
    log_event "Iniciando configuración de GNOME Remote Desktop en puerto 3322"
    echo -e "${YELLOW}Configurando GNOME Remote Desktop (GRD) por RDP en puerto 3322...${RESET}"

    if pgrep -x "gnome-session" &>/dev/null; then
        echo -e "${GREEN}Entorno GNOME detectado.${RESET}"
        log_event "Entorno GNOME detectado"

        gsettings set org.gnome.desktop.remote-desktop.rdp enable true
        gsettings set org.gnome.desktop.remote-desktop.rdp view-only false
        gsettings set org.gnome.desktop.remote-desktop.rdp authentication-methods "['password']"
        gsettings set org.gnome.desktop.remote-desktop.rdp port 3322
        echo -n 'remoto*123' | base64 | gsettings set org.gnome.desktop.remote-desktop.rdp password
        log_event "GRD habilitado en puerto 3322 con contraseña remoto*123"

        if id "remoto" &>/dev/null; then
            echo -e "${GREEN}El usuario remoto ya existe.${RESET}"
            log_event "Usuario remoto ya existía"
        else
            sudo useradd -m -s /bin/bash remoto
            echo "remoto:remoto*123" | sudo chpasswd
            echo -e "${GREEN}Usuario remoto creado con contraseña remoto*123.${RESET}"
            log_event "Usuario remoto creado con contraseña remoto*123"
        fi

        echo -e "${GREEN}GNOME Remote Desktop configurado correctamente.${RESET}"
    else
        echo -e "${RED}GNOME no está activo. Esta función requiere sesión gráfica GNOME.${RESET}"
        log_event "ERROR: GNOME no activo. No se configuró GRD"
    fi
}

function copiar_clave_netmain() {
    log_event "Instalando clave netmain"
    echo -e "${YELLOW}Instalando clave pública de netmain...${RESET}"
    clave_local="./netmain.pub"
    destino="/home/netmain/.ssh/authorized_keys"

    if ! id "netmain" &>/dev/null; then
        echo -e "${RED}El usuario netmain no existe.${RESET}"
        log_event "ERROR: netmain no existe"
        return
    fi

    if [ -f "$clave_local" ] && [ -s "$clave_local" ]; then
        sudo mkdir -p /home/netmain/.ssh
        sudo touch "$destino"
        if ! sudo grep -qxFf "$clave_local" "$destino"; then
            sudo cat "$clave_local" >> "$destino"
            echo -e "${GREEN}Clave agregada a authorized_keys.${RESET}"
            log_event "Clave netmain agregada a authorized_keys"
        else
            echo -e "${GREEN}La clave ya estaba presente en authorized_keys.${RESET}"
            log_event "Clave netmain ya estaba en authorized_keys"
        fi
        sudo chmod 700 /home/netmain/.ssh
        sudo chmod 600 "$destino"
        sudo chown -R netmain:netmain /home/netmain/.ssh
    else
        echo -e "${RED}Archivo netmain.pub no encontrado o vacío.${RESET}"
        log_event "ERROR: netmain.pub no encontrado o vacío"
    fi
}

function mostrar_menu() {
    echo -e "${YELLOW}Seleccione una acción:${RESET}"
    echo "1) Verificar y activar cortafuegos"
    echo "2) Verificar grupos del usuario admin.security"
    echo "3) Aplicar reglas de cortafuegos"
    echo "4) Configurar escritorio remoto en puerto 3322"
    echo "5) Instalar clave pública de netmain en su usuario"
    echo "6) Instalar claves del grupo de ciberseguridad en admin.security"
    echo "7) Deshabilitar autenticación por contraseña en SSH"
    echo "0) Salir"
    read -p "Opción: " opcion

    case $opcion in
        1) activar_ufw ;;
        2) configurar_grupos_usuario ;;
        3) aplicar_reglas_ufw ;;
        4) habilitar_grd_gnome ;;
        5) copiar_clave_netmain ;;
        6) copiar_claves_ciberseguridad ;;
        7) deshabilitar_password_ssh ;;
        0)
            mostrar_resumen
            echo "Saliendo..."
            exit 0
            ;;
        *) echo -e "${RED}Opción inválida.${RESET}" ;;
    esac
}

function mostrar_resumen() {
    echo -e "${YELLOW}Resumen de ejecución:${RESET}"
    if [ -f "$LOG" ]; then
        echo -e "${GREEN}Últimos eventos registrados:${RESET}"
        tail -n 20 "$LOG"
    else
        echo -e "${RED}No se encontró el archivo de log. No hay eventos registrados.${RESET}"
    fi
}

# Bucle principal
while true; do
    mostrar_menu
    echo ""
    read -p "Presione Enter para continuar..."
done
