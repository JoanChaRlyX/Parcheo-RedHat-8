#!/bin/bash

############################################################
# SECCIÓN DE VARIABLES GLOBALES
############################################################

RED='\e[31m' #Color de texto rojo
GREEN='\e[32m' #Color de texto verde
BLUE='\e[34m' #Color de texto azul
NC='\e[0m' #Sin color
FECHA=$(date +%d%m%Y) #Fecha actual
LOG="log_patching${FECHA}.log" #Log con fecha actual
TMP_LOG=$(mktemp) #Temporal
EXCLUDES=() #Parametro --excludes
BACKUPS="/var/backups${FECHA}" #Crear respaldo con fecha
FOTO=( #Archivos criticos para foto
    ""$BACKUPS"/serviciosActivosAntes.txt"
    ""$BACKUPS"/versionRH.txt"
    ""$BACKUPS"/ss.txt"
    ""$BACKUPS"/ipAddr.txt"
    ""$BACKUPS"/ps.txt"
    ""$BACKUPS"/semaforo_id.txt"
    ""$BACKUPS"/semaforo.txt"
    ""$BACKUPS"/semaforo_kernel.txt"
    ""$BACKUPS"/firewallantes.txt"
)
ERROR=0 #Para validar archivos criticos

############################################################
# SECCIÓN DE FUNCIONES
############################################################

#-----------------------------------------------------------
# Verificar permisos de superusuario
#-----------------------------------------------------------
verificar_root() {

    if [[ $EUID -ne 0 ]]; then
        echo -e "${RED}Error: No cuenta con permisos de superusuario.${NC}" | tee -a ""$BACKUPS"/$LOG"
        echo -e "${RED}Ejecute el script con sudo o como root.${NC}" | tee -a ""$BACKUPS"/$LOG"
        exit 1
    fi
}

#-----------------------------------------------------------
# Validar condiciones antes de actualizar
#-----------------------------------------------------------
validar_condiciones_actualizacion() {

    local dias_activo
    local fs_lleno

    echo -e "${BLUE}Validando condiciones para la actualización...${NC}"

    # Obtener días que lleva activo el servidor
    dias_activo=$(awk '{print int($1/86400)}' /proc/uptime)

    echo "El servidor lleva $dias_activo días activo."

    #-------------------------------------------------------
    # Validar uptime
    #-------------------------------------------------------

    if [[ $dias_activo -gt 250 ]]; then

        echo -e "${RED}ERROR: El servidor lleva más de 250 días activo.${NC}" | tee -a ""$BACKUPS"/$LOG"
        echo -e "${RED}La actualización ha sido cancelada.${NC}" | tee -a ""$BACKUPS"/$LOG"
        echo -e "${RED}Aplicando reinicio de sanidad...${NC}" | tee -a ""$BACKUPS"/$LOG"
        reboot
    fi


    #-------------------------------------------------------
    # Validar espacio utilizado >90% en filesystem
    #-------------------------------------------------------

    fs_lleno=$(df -hTP | awk 'NR>1 && $6+0 > 90 {print $7 " (" $6 ")"}')

    if [[ -n "$fs_lleno" ]]; then

        echo -e "${RED}ERROR: Se encontraron filesystem con más del 90% de uso:${NC}" | tee -a ""$BACKUPS"/$LOG"
        echo "$fs_lleno" | tee -a ""$BACKUPS"/$LOG"
        echo -e "${RED}La actualización ha sido cancelada.${NC}" | tee -a ""$BACKUPS"/$LOG"
	exit 1
    fi

    echo -e "${GREEN}Condiciones de actualización validadas correctamente.${NC}"
    return 0
}

#-----------------------------------------------------------
# Excluir paquetes
#-----------------------------------------------------------
exclude() {
#Validar parametro --exclude
    for arg in "$@"; do

        case "$arg" in

            --exclude=*)
                # Extraer el valor después del signo =
                paquete="${arg#*=}"

                # Validar que no esté vacío
                if [[ -z "$paquete" ]]; then
                    echo -e "${RED}ERROR: Debes indicar un paquete para excluir.${NC}" | tee -a ""$BACKUPS"/$LOG"
                    exit 1
                fi

                EXCLUDES+=("$arg")
                ;;

            *)
              	echo -e "${RED}ERROR: Parámetro incorrecto: $arg${NC}" | tee -a ""$BACKUPS"/$LOG"
                echo -e "${RED}Uso correcto: ./prueba.sh --exclude=paquete${NC}" | tee -a ""$BACKUPS"/$LOG"
                exit 1
                ;;

        esac
done
}

#-----------------------------------------------------------
# Generar log
#-----------------------------------------------------------

generar_log() {

    if [[ $RETORNO -eq 0 ]]; then
        echo -e "${GREEN}Actualización finalizada correctamente.${NC}"
        rm -f "$TMP_LOG"
    else
        mv "$TMP_LOG" "$LOG"
        echo -e "${RED}Se produjo un error durante la actualización.${NC}"
        echo -e "${RED}Revise el archivo: $LOG${NC}"
    fi
}


#-----------------------------------------------------------
# Actualizar sistema
#-----------------------------------------------------------
actualizar() {
    echo -e "${BLUE}Actualizando...${NC}"
    dnf update -y "${EXCLUDES[@]}" 2>&1 | tee -a ""$BACKUPS"/$LOG"
    RETORNO=${PIPESTATUS[0]}
    generar_log
}

############################################################
# INICIO DEL SCRIPT
############################################################
#-----------------------------------------------------------
# Validación del entorno
#-----------------------------------------------------------

verificar_root # Verificar permisos de root
validar_condiciones_actualizacion #Validar dias activo y suficiente espacio en FS
exclude "$@" #Validar parametro --exclude

mount -a
echo -e "${BLUE}Tiempo que lleva el host activo:${NC}"
uptime
echo -e "${GREEN}Comprobaciones iniciales completadas.${NC}"

#-----------------------------------------------------------
# Información del sistema operativo
#-----------------------------------------------------------

echo -e "${BLUE}Versión del SO:${NC}"
cat /etc/redhat-release
uname -r
# Mostrar modelo del servidor fisico
dmidecode -s system-product-name
echo -e "${BLUE}Comprobando repositorios...${NC}"
dnf repolist
dnf check-update

#-----------------------------------------------------------
# INICIO DE FOTO
#-----------------------------------------------------------
echo -e "${BLUE}Iniciando foto...${NC}"
mkdir -p "$BACKUPS"
# Archivo de configuración del servidor NFS donde defines qué directorios compartes, qué clientes pueden montarlos y bajo qué permisos.
cat /etc/exports > "$BACKUPS"/export.txt

# Samba
cat /etc/samba/smb.conf.master | grep path > "$BACKUPS"/smbconf.txt
ps -fea | grep -Ei '[s]mb|[n]mb|[w]inbind' > "$BACKUPS"/Servisamba.txt

# Chrony
echo "Servicio Chrony" > "$BACKUPS"/chrony.txt
echo " " >> "$BACKUPS"/chrony.txt
systemctl status chronyd >> "$BACKUPS"/chrony.txt
echo " " >> "$BACKUPS"/chrony.txt
cp -fp /etc/chrony.conf "$BACKUPS"/chrony.conf.back

# Hosts
cat /etc/hosts >> "$BACKUPS"/hosts.txt
echo -e "${BLUE}Completado 1 de 4...${NC}"
sleep 1

#-----------------------------------------------------------
# CONFIGURACIÓN DNS Y APACHE
#-----------------------------------------------------------
cp -fp /etc/resolv.conf "$BACKUPS"/resolv.conf.back
echo "Carpeta de Configuracion Apache /etc/httpd:" > "$BACKUPS"/permisos_apache.txt
echo "" >> "$BACKUPS"/permisos_apache.txt
ls -ltrR /etc/ |grep http >> "$BACKUPS"/permisos_apache.txt
echo "" >> "$BACKUPS"/permisos_apache.txt
ls -ltrR /etc/httpd >> "$BACKUPS"/permisos_apache.txt
echo "" >> "$BACKUPS"/permisos_apache.txt
echo "Carpeta de logs Apache /var/log/httpd:" >> "$BACKUPS"/permisos_apache.txt
echo "" >> "$BACKUPS"/permisos_apache.txt
ls -ltr /var/log/ | grep httpd >> "$BACKUPS"/permisos_apache.txt
mkdir -p /var/log/httpd_backup
cd /var/log/httpd_backup || exit 1
tar -zcvf var_log_httpd.tar.gz /var/log/httpd
tar -zcvf etc_httpd.tar.gz /etc/httpd
cd || exit 1
ls -ld /etc/httpd/conf | awk '{ print $3":"$4 }' > "$BACKUPS"/httpd.antes.txt
echo -e "${BLUE}Completado 2 de 4...${NC}"
sleep 1

#-----------------------------------------------------------
# SERVICIOS Y CONFIGURACIONES
#-----------------------------------------------------------
systemctl --type service | grep -v "unit" | grep -v UNIT | grep -i active | awk '{print $1}' > "$BACKUPS"/serviciosActivosAntes.txt
uname -r > "$BACKUPS"/versionRH.txt
cat /etc/redhat-release >> "$BACKUPS"/versionRH.txt
rpm -qa | grep compat-libstdc* > "$BACKUPS"/compatLibstdc.txt
cat /etc/fstab > "$BACKUPS"/fstab.txt
cat /etc/fstab | wc -l
cat /etc/mtab > "$BACKUPS"/mtab.txt
lsof -i > "$BACKUPS"/lsof.txt
hostname > "$BACKUPS"/hostname.txt
ss > "$BACKUPS"/ss.txt
ip addr > "$BACKUPS"/ipAddr.txt
ip link show > "$BACKUPS"/ipLinkShow.txt
pvscan > "$BACKUPS"/pvscan.txt
vgscan > "$BACKUPS"/vgscan.txt
lvscan > "$BACKUPS"/lvscan.txt
lvs > "$BACKUPS"/lvs.txt
java -version > "$BACKUPS"/Java-Version.txt 2>&1
ip a | grep inet
ip a > "$BACKUPS"/ip_a.txt
cat /etc/sysctl.conf | grep net.ipv4.tcp_mem

# Interfaces de red
cat /etc/sysconfig/network-scripts/ifcfg-* > "$BACKUPS"/ifcfg.txt

cat /etc/sysconfig/network > "$BACKUPS"/network.txt

# Procesos por consumo de RAM
ps -e -orss=,args= |sort -b -k1,1n | tee "$BACKUPS"/consumoram.txt > /dev/null

# Kernel y filesystem
cat /proc/sys/kernel/shmall > "$BACKUPS"/parametroshmall.txt
cat /proc/mounts > "$BACKUPS"/mounts.txt
cp -fr /etc/sysconfig/network-scripts/ /var/tmp
echo -e "${BLUE}Completado 3 de 4...${NC}"
sleep 1

#-----------------------------------------------------------
# GRUB Y CONFIGURACIÓN FINAL
#-----------------------------------------------------------
cat /etc/default/grub > "$BACKUPS"/default-grub.txt
ls -l /etc/default/grub > "$BACKUPS"/ls-etc-grub.txt
ls -l /boot/grub2/grub.cfg > "$BACKUPS"/ls-boot-grub.txt
cat /boot/grub2/grub.cfg > "$BACKUPS"/grub2.cfg
cat /boot/efi/EFI/redhat/grub.cfg > "$BACKUPS"/fgrub.cfg
uptime > "$BACKUPS"/uptime.txt
ps -fea > "$BACKUPS"/ps.txt
ps -fea | grep -Ei '[n]fs|[r]pc|[w]inbind' > "$BACKUPS"/NFS.txt

# Kernel
cat /etc/sysctl.conf > "$BACKUPS"/backupsysctlconf.txt
sysctl -a > "$BACKUPS"/backup_sysctl-a_antes.txt
cat /proc/sys/kernel/sem_next_id > "$BACKUPS"/semaforo_id.txt
cat /proc/sys/kernel/sem > "$BACKUPS"/semaforo.txt
ipcs -l > "$BACKUPS"/semaforo_kernel.txt

# Paquetes instalados
rpm -qa --last > "$BACKUPS"/rpm.txt

# Directorio raíz
ls -l / > "$BACKUPS"/ls.txt

# Espacio de disco
df -i > "$BACKUPS"/inodos.txt
df -hTP > "$BACKUPS"/df.txt
df -hTP | grep gpfs*
df -hTP | grep cifs
df -hTP | grep nfs
df -hTP | grep ocfs*


# Actualizaciones disponibles
dnf check-update | grep -i needed > "$BACKUPS"/needed.txt
cat "$BACKUPS"/needed.txt


# Apache
test -d /etc/httpd && ls -l /etc/httpd/conf/magic | awk '{ print $3":"$4 }' > "$BACKUPS"/httpd.antes.txt

# Modelo
dmidecode -s system-product-name > "$BACKUPS"/tipo.txt

# Discos
blkid > "$BACKUPS"/result-blkid.txt
lsblk > "$BACKUPS"/result-lsblk.txt

# Firewall
systemctl status firewalld > "$BACKUPS"/firewallantes.txt

for ARCHIVO in "${FOTO[@]}"; do

    if [[ ! -e "$ARCHIVO" ]]; then
        echo -e "${RED}ERROR: El archivo $ARCHIVO no existe.${NC}" | tee -a ""$BACKUPS"/$LOG"
        ERROR=1

    elif [[ ! -f "$ARCHIVO" ]]; then
        echo -e "${RED}ERROR: $ARCHIVO no es un archivo regular.${NC}" | tee -a ""$BACKUPS"/$LOG"
        ERROR=1

    elif [[ ! -s "$ARCHIVO" ]]; then
        echo -e "${RED}ERROR: El archivo $ARCHIVO se encuentra vacío.${NC}" | tee -a ""$BACKUPS"/$LOG"
        ERROR=1
    fi

done

if [[ $ERROR -eq 1 ]]; then
    exit 1
else
    echo "FOTO OK" | tee -a ""$BACKUPS"/$LOG"
fi

echo -e "${GREEN}Completado 4 de 4...${NC}"
sleep 1

if [[ $? -ne 0 ]]; then

    # Eliminar archivo temporal si no se va a utilizar
    rm -f "$TMP_LOG"
    exit 1

fi


############################################################
# FLUJO DE ACTUALIZACIÓN
############################################################

actualizar
