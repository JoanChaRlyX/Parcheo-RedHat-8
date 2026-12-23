#!/bin/bash
############################################################
# SECCIÓN DE VARIABLES GLOBALES
############################################################

RED='\e[31m'
GREEN='\e[32m'
BLUE='\e[34m'
NC='\e[0m'  # No Color
FECHA=$(date +%d%m%Y) #Fecha actual
BACKUPS="/var/backups${FECHA}" #Crear respaldo con fecha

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

############################################################
# INICIO DEL SCRIPT
############################################################

verificar_root # Verificar permisos de root
cd
chmod u-s /bin/mount
chmod u-s /bin/umount
#permisos apache post patching
echo "Carpeta de Configuracion Apache /etc/httpd:" > "$BACKUPS"/permisos_apacheDespues.txt
echo "" >> "$BACKUPS"/permisos_apacheDespues.txt
ls -ltrR /etc/ | grep http >> "$BACKUPS"/permisos_apacheDespues.txt
echo "" >> "$BACKUPS"/permisos_apacheDespues.txt
ls -ltrR /etc/httpd >> "$BACKUPS"/permisos_apacheDespues.txt
echo ""  >> "$BACKUPS"/permisos_apacheDespues.txt
echo "Carpeta de logs Apache /var/log/httpd:" >> "$BACKUPS"/permisos_apacheDespues.txt
echo "" >> "$BACKUPS"/permisos_apacheDespues.txt
ls -ltr /var/log/ | grep httpd >> "$BACKUPS"/permisos_apacheDespues.txt
test -d /etc/httpd && ls -l /etc/httpd/conf/magic | awk '{ print $3":"$4 }' > "$BACKUPS"/httpd.despues.txt
test -f /etc/httpd/conf/magic && test -f "$BACKUPS"/httpd.despues.txt && test -f "$BACKUPS"/httpd.antes.txt && if diff -q "$BACKUPS"/httpd.antes.txt "$BACKUPS"/httpd.despues.txt >/dev/null 2>&1; then echo " "; echo "PERMISOS IGUALES ANTES/DESPUES"; echo " "; else chown -R $(cat "$BACKUPS"/httpd.antes.txt) /etc/httpd/ /var/log/httpd /usr/lib64/httpd/modules ; echo ".... PERMISOS RESTAURADOS ...."; ls -l /etc/httpd/conf/magic | awk '{ print $3":"$4 }' > "$BACKUPS"/httpd.perm_rst.txt; fi 
#Genera archivos de los servicios post reinicio
systemctl --type service|grep -v "unit" |grep -v UNIT |grep -i active|awk {'print $1'} > "$BACKUPS"/serviciosActivosDespues.txt 
echo -e "${BLUE}Borrando caché y temporales...${NC}";dnf clean all
rm -rf /var/cache/dnf
/sbin/service rpcbind start
mount -a
systemctl status firewalld > "$BACKUPS"/firewalldespues.txt
echo -e "${BLUE}Procesos Antes y Después de Redis${NC}";grep -Ei '[r]edis' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[r]edis' | wc -l
echo -e "${BLUE}Procesos Antes y Después de Java${NC}";grep -Ei '[j]ava' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[j]ava' | wc -l
echo -e "${BLUE}Procesos Antes y Después de HTTPD${NC}";grep -Ei '[h]ttpd' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[h]ttpd' | wc -l
echo -e "${BLUE}Procesos Antes y Después de WEB${NC}";grep -Ei '[w]eb' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[w]eb' | wc -l
echo -e "${BLUE}Procesos Antes y Después de MQ${NC}";grep -Ei '[m]q' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[m]q' | wc -l
echo -e "${BLUE}Procesos Antes y Después de Oracle${NC}";grep -Ei 'ora_|ora\.|oracle' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[o]ra_|[o]ra\.|[o]racle' | wc -l
echo -e "${BLUE}Listeners Activos Antes y Después${NC}";grep -Ei '[l]istener' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[l]istener' | wc -l
echo -e "${BLUE}Procesos Antes y Después de DB2${NC}";grep -Ei '[d]b2' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[d]b2' | wc -l
echo -e "${BLUE}Procesos Antes y Después de MySQL${NC}";grep -Ei '[m]ysql' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[m]ysql' | wc -l
echo -e "${BLUE}Procesos Antes y Después de MongoDB${NC}";grep -Ei '[m]ongo' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[m]ongo' | wc -l
echo -e "${BLUE}Procesos Antes y Después de PostgreSQL${NC}";grep -Ei '[p]ostgres' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[p]ostgres' | wc -l
echo -e "${BLUE}Procesos Antes y Después de Postfix${NC}";grep -Ei '[p]ostfix' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[p]ostfix' | wc -l
echo -e "${BLUE}Procesos Antes y Después de LDAP${NC}";grep -Ei '[l]dap' "$BACKUPS"/ps.txt | wc -l &&ps -ef | grep -Ei '[l]dap' | wc -l
echo -e "${BLUE}Procesos Antes y Después de EMS${NC}";grep -Ei '[e]ms' "$BACKUPS"/ps.txt | wc -l && ps -ef | grep -Ei '[e]ms' | wc -l
echo -e "${BLUE}Procesos Antes y Después de Apache${NC}";grep -i root "$BACKUPS"/permisos_apache.txt | wc -l && grep -i root "$BACKUPS"/permisos_apacheDespues.txt| wc -l
echo -e "${BLUE}Procesos Antes y Después de NFS/RPC/rpcbind/winbind${NC}";grep -ie nfs -ie rpc -ie rpcbind -ie winbind "$BACKUPS"/NFS.txt | wc -l && ps -ef | grep -ie nfs -ie rpc -ie rpcbind -ie winbind |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de smb/nmb/winbind${NC}";grep -ie smb  -ie nmb -ie winbind "$BACKUPS"/Servisamba.txt | wc -l && ps -fea | grep -ie smb  -ie nmb -ie winbind |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos en general antes y después${NC}";cat "$BACKUPS"/serviciosActivosAntes.txt | wc -l && systemctl --type service|grep -i active|awk {'print $1'}|grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Sistema de archivos tmpfs antes y después${NC}"; cat "$BACKUPS"/df.txt | grep -v tmpfs | wc -l ; df -hTP | grep -v tmpfs | wc -l
echo -e "${BLUE}Interfaces de red antes y después${NC}";cat "$BACKUPS"/ipAddr.txt | grep inet | wc -l && ip addr | grep inet |grep -vi "grep"| wc -l
echo -e "${BLUE}Servidores DNS antes y después${NC}";cat "$BACKUPS"/resolv.conf.back | wc -l && cat /etc/resolv.conf | wc -l
echo -e "${BLUE}Número de conexiones antes:${NC}"; cat "$BACKUPS"/ss.txt | wc -l; echo -e "${BLUE}Numero de conexiones despues:${NC}"; ss | wc -l
echo -e "${BLUE}Versión del SO antes:${NC}";cat "$BACKUPS"/versionRH.txt; echo -e "${BLUE}Versión del SO después:${NC}"; cat /etc/redhat-release; uname -r
echo -e "${BLUE}Procesos antes y después de firewall${NC}";cat "$BACKUPS"/serviciosActivosAntes.txt | grep -i firewall | wc -l; cat "$BACKUPS"/serviciosActivosDespues.txt | grep -i firewall | wc -l
echo -e "${BLUE}Estado y configuración antes y después de firewall${NC}";cat "$BACKUPS"/firewallantes.txt | wc -l;cat "$BACKUPS"/firewalldespues.txt | wc -l
echo -e "${BLUE}Semáforo Kernel antes y después${NC}";cat "$BACKUPS"/semaforo.txt;cat /proc/sys/kernel/sem
cat "$BACKUPS"/semaforo_id.txt;cat /proc/sys/kernel/sem_next_id
echo -e "${BLUE}Limites de Kernel antes${NC}";cat "$BACKUPS"/semaforo_kernel.txt;echo -e "${BLUE}Limites de Kernel después${NC}";ipcs -l
