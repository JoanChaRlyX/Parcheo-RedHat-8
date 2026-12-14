#!/bin/bash

############################################################
# SECCIÓN DE VARIABLES GLOBALES
############################################################

RED='\e[31m'
GREEN='\e[32m'
BLUE='\e[34m'
FECHA=$(date +%d%m%Y)
LOG="log_patching${FECHA}.log"
TMP_LOG=$(mktemp)
respuesta=1

############################################################
# SECCIÓN DE FUNCIONES
############################################################

#-----------------------------------------------------------
# Verificar permisos de superusuario
#-----------------------------------------------------------
verificar_root() {

    if [[ $EUID -ne 0 ]]; then
        echo -e "${RED}Error: No cuenta con permisos de superusuario.${NC}"
        echo -e "${RED}Ejecute el script con sudo o como root.${NC}"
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

        echo -e "${RED}ERROR: El servidor lleva más de 250 días activo.${NC}"
        echo -e "${RED}La actualización ha sido cancelada.${NC}"
        echo -e "${RED}Aplicando reinicio de sanidad...${NC}"

        reboot
    fi


    #-------------------------------------------------------
    # Validar espacio en filesystem
    #-------------------------------------------------------

    fs_lleno=$(df -hTP | awk 'NR>1 && $6+0 > 90 {print $7 " (" $6 ")"}')

    if [[ -n "$fs_lleno" ]]; then

        echo -e "${RED}ERROR: Se encontraron filesystem con más del 90% de uso:${NC}"
        echo "$fs_lleno"
        echo -e "${RED}La actualización ha sido cancelada.${NC}"

        return 1
    fi


    echo -e "${GREEN}Condiciones de actualización validadas correctamente.${NC}"

    return 0
}

#-----------------------------------------------------------
# Validar respuesta si/no
#-----------------------------------------------------------
validar_respuesta() {

    local opcion

    while true; do
        read -p "¿Excluir paquetes? (si/no): " opcion
        opcion="${opcion,,}"
        case "$opcion" in

            si)
                return 0
                ;;
            no)
                return 1
                ;;
            *)
                echo "Respuesta no válida."
                ;;
        esac
    done
}

#-----------------------------------------------------------
# Excluir paquetes
#-----------------------------------------------------------
exclude(){
    for arg in "$@"; do
        case "$arg" in
            --exclude=*) EXCLUDES+=("$arg");;
        esac
    done
}
# exclude() {
#     while true; do
#         read -ra comando -p "Inserta el comando con los paquetes a excluir (ejemplo dnf update --exclude=java* -y): "
#         case "${comando[0]}" in
#             dnf)
#                 echo "Ejecutando: ${comando[*]}"
#                 "${comando[@]}"
#                 break
#                 ;;
#             *)
#                 echo -e "${RED}Comando no permitido.${NC}"
#                 validar_respuesta
#                 if [[ $? -ne 0 ]]; then
#                     break
#                 fi
#                 ;;
#         esac
#     done
# }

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
    dnf update -y 2>&1 | tee "$TMP_LOG"
    RETORNO=${PIPESTATUS[0]}
    generar_log
}

############################################################
# INICIO DEL SCRIPT
############################################################
-----------------------------------------------------------
# Validación del entorno
-----------------------------------------------------------

# Verificar permisos de root
verificar_root

# Mostrar filesystem con 90% o más
df -hTP | egrep '9[0-9]%|100%'

# Montar filesystem
mount -a

echo -e "${BLUE}Tiempo que lleva el host activo:${NC}"
uptime

echo -e "${GREEN}Comprobaciones iniciales completadas.${NC}"

-----------------------------------------------------------
# Información del sistema operativo
-----------------------------------------------------------

echo -e "${BLUE}Versión del SO:${NC}"

cat /etc/redhat-release
uname -r

# Mostrar modelo del servidor fisico
dmidecode -s system-product-name

echo -e "${BLUE}Comprobando repositorios...${NC}"

yum repolist
yum check-update --security

-----------------------------------------------------------
# LIMPIEZA DE ARCHIVOS TEMPORALES
-----------------------------------------------------------

rm -f /var/tmp/*.txt
rm -f /var/tmp/*.conf
rm -f /var/tmp/*.cfg
rm -f /var/tmp/*.back
sleep 1

-----------------------------------------------------------
# INICIO DE FOTO
-----------------------------------------------------------

echo -e "${BLUE}Iniciando foto...${NC}"

# PAM
lsattr -Ra /etc/pam.d/ > /var/tmp/lsattr-pam-antes.txt 2>/dev/null
chattr -i /etc/pam.d/passwd
chattr -i /etc/pam.d/su
touch /forcefsck

# Exports
cat /etc/exports > /var/tmp/export.txt

# Samba
cat /etc/samba/smb.conf.master | grep path > /var/tmp/smbconf.txt

ps -fea | grep -ie smb -ie nmb -ie winbind | grep -v "color=auto|grep -i" > /var/tmp/Servisamba.txt

# Chrony
echo "Servicio Chrony" > /var/tmp/chrony.txt
echo " " >> /var/tmp/chrony.txt

systemctl status chronyd >> /var/tmp/chrony.txt
echo " " >> /var/tmp/chrony.txt
cp -fp /etc/chrony.conf /var/tmp/chrony.conf.back

# Hosts
cat /etc/hosts >> /var/tmp/hosts.txt

echo -e "${BLUE}Completado 1 de 4...${NC}"

sleep 1

-----------------------------------------------------------
# CONFIGURACIÓN DNS Y APACHE
-----------------------------------------------------------
cp -fp /etc/resolv.conf /var/tmp/resolv.conf.back
echo "Carpeta de Configuracion Apache /etc/httpd:" > /var/tmp/permisos_apache.txt
echo "" >> /var/tmp/permisos_apache.txt
ls -ltrR /etc/ |grep http >> /var/tmp/permisos_apache.txt
echo "" >> /var/tmp/permisos_apache.txt
ls -ltrR /etc/httpd >> /var/tmp/permisos_apache.txt
echo "" >> /var/tmp/permisos_apache.txt
echo "Carpeta de logs Apache /var/log/httpd:" >> /var/tmp/permisos_apache.txt
echo "" >> /var/tmp/permisos_apache.txt
ls -ltr /var/log/ | grep httpd >> /var/tmp/permisos_apache.txt
mkdir -p /var/log/httpd_backup
cd /var/log/httpd_backup || exit 1
tar -zcvf var_log_httpd.tar.gz /var/log/httpd
tar -zcvf etc_httpd.tar.gz /etc/httpd
cd || exit 1
ls -ld /etc/httpd/conf | awk '{ print $3":"$4 }' > /var/tmp/httpd.antes.txt
echo -e "${BLUE}Completado 2 de 4...${NC}"
sleep 1

-----------------------------------------------------------
# SERVICIOS Y CONFIGURACIONES
-----------------------------------------------------------
systemctl --type service | grep -v "unit" | grep -v UNIT | grep -i active | awk '{print $1}' > /var/tmp/serviciosActivosAntes.txt
uname -r > /var/tmp/versionRH.txt
cat /etc/redhat-release >> /var/tmp/versionRH.txt
rpm -qa | grep compat-libstdc* > /var/tmp/compatLibstdc.txt
cat /etc/fstab > /var/tmp/fstab.txt
cat /etc/fstab | wc -l
cat /etc/mtab > /var/tmp/mtab.txt
lsof -i > /var/tmp/lsof.txt
hostname > /var/tmp/hostname.txt
netstat -r > /var/tmp/netstat.txt
netstat -nr > /var/tmp/netstat_nr.txt
ifconfig -a > /var/tmp/ifconfig.txt
ip addr > /var/tmp/ipAddr.txt
ip link show > /var/tmp/ipLinkShow.txt
pvscan > /var/tmp/pvscan.txt
vgscan > /var/tmp/vgscan.txt
lvscan > /var/tmp/lvscan.txt
lvs > /var/tmp/lvs.txt
java -version > /var/tmp/Java-Version.txt 2>&1
ip a | grep inet
ip a > /var/tmp/ip_a.txt
cat /etc/sysctl.conf | grep net.ipv4.tcp_mem

# Interfaces de red
cat /etc/sysconfig/network-scripts/ifcfg-* > /var/tmp/ifcfg.txt

cat /etc/sysconfig/network > /var/tmp/network.txt

# Procesos por consumo de RAM
ps -e -orss=,args= |sort -b -k1,1n | tee /var/tmp/consumoram.txt > /dev/null

# Kernel y filesystem
cat /proc/sys/kernel/shmall > /var/tmp/parametroshmall.txt
cat /proc/mounts > /var/tmp/mounts.txt
cp -fr /etc/sysconfig/network-scripts/ /var/tmp
echo -e "${BLUE}Completado 3 de 4...${NC}"
sleep 1

-----------------------------------------------------------
# GRUB Y CONFIGURACIÓN FINAL
-----------------------------------------------------------
cat /etc/default/grub > /var/tmp/default-grub.txt
ls -l /etc/default/grub > /var/tmp/ls-etc-grub.txt
ls -l /boot/grub2/grub.cfg > /var/tmp/ls-boot-grub.txt
cat /boot/grub2/grub.cfg > /var/tmp/grub2.cfg
cat /boot/grub/grub.conf > /var/tmp/grub.conf
cat /boot/efi/EFI/redhat/grub.cfg > /var/tmp/fgrub.cfg
cat /boot/grub2/grub.cfg
cat /boot/grub/grub.conf
cat /boot/efi/EFI/redhat/grub.conf
uptime > /var/tmp/uptime.txt
ps -fea > /var/tmp/ps.txt
ps -fea | grep -ie nfs -ie rpc -ie rpcbind -ie winbind | grep -v "color=auto|grep -i" > /var/tmp/NFS.txt

# Kernel
cat /etc/sysctl.conf > /var/tmp/backupsysctlconf.txt
sysctl -a > /var/tmp/backup_sysctl-a_antes.txt
cat /proc/sys/kernel/sem_next_id > /var/tmp/semaforo_id.txt
cat /proc/sys/kernel/sem > /var/tmp/semaforo
ipcs -l > /var/tmp/semaforo_kernel

# Paquetes instalados
rpm -qa --last > /var/tmp/rpm.txt

# Directorio raíz
ls -l / > /var/tmp/ls.txt

# Espacio de disco
df -i > /var/tmp/inodos.txt
df -hTP > /var/tmp/df.txt
df -hTP | grep gpfs*
df -hTP | grep cifs
df -hTP | grep nfs
df -hTP | grep ocfs*


# Actualizaciones disponibles
yum check-update --security | grep -i needed > /var/tmp/needed.txt
cat /var/tmp/needed.txt


# Apache
test -d /etc/httpd && ls -l /etc/httpd/conf/magic | awk '{ print $3":"$4 }' > /var/tmp/httpd.antes.txt

# Modelo
dmidecode -s system-product-name > /var/tmp/tipo.txt

# Discos
blkid > /var/tmp/result-blkid.txt
lsblk > /var/tmp/result-lsblk.txt

# Firewall
systemctl status firewalld > /var/tmp/firewallantes.txt
echo -e "${GREEN}Completado 4 de 4...${NC}"
sleep 1

############################################################
# VALIDACIONES ANTES DE ACTUALIZAR
############################################################

validar_condiciones_actualizacion

if [[ $? -ne 0 ]]; then

    # Eliminar archivo temporal si no se va a utilizar
    rm -f "$TMP_LOG"
    exit 1

fi


############################################################
# FLUJO DE ACTUALIZACIÓN
############################################################

validar_respuesta
respuesta=$?
if [[ $respuesta -eq 0 ]]; then

    exclude

fi

actualizar
