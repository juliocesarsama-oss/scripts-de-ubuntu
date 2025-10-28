#!/bin/bash

# Colores para mensajes
GREEN="\e[32m"
RED="\e[31m"
YELLOW="\e[33m"
RESET="\e[0m"

function activar_ufw() {
    echo -e "${YELLOW}Verificando estado del cortafuegos UFW...${RESET}"
    ufw status | grep -q "Status: active"
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}UFW ya está activo.${RESET}"
    else
        echo -e "${RED}UFW está inactivo. Activando...${RESET}"
        sudo ufw enable
        echo -e "${GREEN}UFW activado.${RESET}"
    fi
}

function configurar_grupos_usuario() {
    echo -e "${YELLOW}Verificando que el usuario admin.security pertenezca a los grupos kesladmin y sudo...${RESET}"

    if ! id "admin.security" &>/dev/null; then
        echo -e "${RED}El usuario admin.security no existe. Verifica que esté autenticado por dominio.${RESET}"
        return
    fi

    if ! getent group kesladmin &>/dev/null; then
        echo -e "${RED}Grupo kesladmin no existe. Creándolo...${RESET}"
        sudo groupadd kesladmin
    fi

    if id -nG admin.security | grep -qw kesladmin; then
        echo -e "${GREEN}admin.security ya pertenece al grupo kesladmin.${RESET}"
    else
        echo -e "${RED}Agregando admin.security al grupo kesladmin...${RESET}"
        sudo usermod -aG kesladmin admin.security
    fi

    if id -nG admin.security | grep -qw sudo; then
        echo -e "${GREEN}admin.security ya pertenece al grupo sudo.${RESET}"
    else
        echo -e "${RED}Agregando admin.security al grupo sudo...${RESET}"
        sudo usermod -aG sudo admin.security
    fi

    echo -e "${GREEN}Verificación y asignación de grupos completada.${RESET}"
}

function aplicar_reglas_ufw() {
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
        else
            echo -e "${RED}Aplicando: $regla${RESET}"
            sudo $regla
        fi
    done
    echo -e "${GREEN}Todas las reglas verificadas/aplicadas.${RESET}"
}

function configurar_escritorio_remoto() {
    echo -e "${YELLOW}Configurando escritorio remoto en puerto 3322...${RESET}"
    sudo apt-get install -y xrdp
    sudo sed -i 's/port=.*/port=3322/' /etc/xrdp/xrdp.ini
    sudo systemctl restart xrdp

    if ! id "remoto" &>/dev/null; then
        echo -e "${RED}Creando usuario remoto...${RESET}"
        sudo useradd -m -s /bin/bash remoto
        echo "remoto:Cambiar*123" | sudo chpasswd
        echo -e "${GREEN}Usuario remoto creado con contraseña Cambiar*123.${RESET}"
    fi

    echo -e "${GREEN}Escritorio remoto habilitado en puerto 3322.${RESET}"
}

function copiar_clave_netmain() {
    echo -e "${YELLOW}Instalando clave pública de netmain en el usuario netmain...${RESET}"
    clave_local="./netmain.pub"
    destino="/home/netmain/.ssh/authorized_keys"

    if ! id "netmain" &>/dev/null; then
        echo -e "${RED}El usuario netmain no existe. Verifica antes de continuar.${RESET}"
        return
    fi

    if [ -f "$clave_local" ]; then
        if [ -s "$clave_local" ]; then
            sudo mkdir -p /home/netmain/.ssh
            sudo touch "$destino"
            sudo grep -qxFf "$clave_local" "$destino" || sudo cat "$clave_local" >> "$destino"
            sudo chmod 700 /home/netmain/.ssh
            sudo chmod 600 "$destino"
            sudo chown -R netmain:netmain /home/netmain/.ssh
            echo -e "${GREEN}Clave pública instalada correctamente en $destino.${RESET}"
        else
            echo -e "${RED}El archivo $clave_local está vacío. Verifica su contenido.${RESET}"
        fi
    else
        echo -e "${RED}No se encontró el archivo $clave_local. Asegúrate de que esté en el mismo directorio.${RESET}"
    fi
}

function deshabilitar_password_ssh() {
    echo -e "${YELLOW}Deshabilitando autenticación por contraseña en SSH...${RESET}"
    sudo sed -i 's/^#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
    sudo sed -i 's/^PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
    sudo systemctl restart ssh
    echo -e "${GREEN}Autenticación por contraseña deshabilitada.${RESET}"
}

function mostrar_menu() {
    echo -e "${YELLOW}Seleccione una acción:${RESET}"
    echo "1) Verificar y activar cortafuegos"
    echo "2) Verificar grupos del usuario admin.security"
    echo "3) Aplicar reglas de cortafuegos"
    echo "4) Configurar escritorio remoto en puerto 3322"
    echo "5) Instalar clave pública de netmain en su usuario"
    echo "6) Deshabilitar autenticación por contraseña en SSH"
    echo "0) Salir"
    read -p "Opción: " opcion

    case $opcion in
        1) activar_ufw ;;
        2) configurar_grupos_usuario ;;
        3) aplicar_reglas_ufw ;;
        4) configurar_escritorio_remoto ;;
        5) copiar_clave_netmain ;;
        6) deshabilitar_password_ssh ;;
        0) echo "Saliendo..."; exit 0 ;;
        *) echo -e "${RED}Opción inválida.${RESET}" ;;
    esac
}

# Bucle principal
while true; do
    mostrar_menu
    echo ""
    read -p "Presione Enter para continuar..."
done

