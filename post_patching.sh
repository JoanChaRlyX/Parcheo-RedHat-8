#!/bin/bash
############################################################
# SECCIÓN DE VARIABLES GLOBALES
############################################################

RED='\e[31m'
GREEN='\e[32m'
BLUE='\e[34m'
NC='\e[0m'  # No Color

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
echo "Carpeta de Configuracion Apache /etc/httpd:" > /var/tmp/permisos_apacheDespues.txt
echo "" >> /var/tmp/permisos_apacheDespues.txt
ls -ltrR /etc/ | grep http >> /var/tmp/permisos_apacheDespues.txt
echo "" >> /var/tmp/permisos_apacheDespues.txt
ls -ltrR /etc/httpd >> /var/tmp/permisos_apacheDespues.txt
echo ""  >> /var/tmp/permisos_apacheDespues.txt
echo "Carpeta de logs Apache /var/log/httpd:" >> /var/tmp/permisos_apacheDespues.txt
echo "" >> /var/tmp/permisos_apacheDespues.txt
ls -ltr /var/log/ | grep httpd >> /var/tmp/permisos_apacheDespues.txt
test -d /etc/httpd && ls -l /etc/httpd/conf/magic | awk '{ print $3":"$4 }' > /var/tmp/httpd.despues.txt
test -f /etc/httpd/conf/magic && test -f /var/tmp/httpd.despues.txt && test -f /var/tmp/httpd.antes.txt && if $(diff /var/tmp/httpd.antes.txt /var/tmp/httpd.despues.txt >/dev/null 2>&1); then echo " "; echo "PERMISOS IGUALES ANTES/DESPUES"; echo " "; else chown -R $(cat /var/tmp/httpd.antes.txt) /etc/httpd/ /var/log/httpd /usr/lib64/httpd/modules ; echo ".... PERMISOS RESTAURADOS ...."; ls -l /etc/httpd/conf/magic | awk '{ print $3":"$4 }' > /var/tmp/httpd.perm_rst.txt; fi 
#Genera archivos de los servicios post reinicio
systemctl --type service|grep -v "unit" |grep -v UNIT |grep -i active|awk {'print $1'} > /var/tmp/serviciosActivosDespues.txt 
echo -e "${BLUE}Borrando caché y temporales...${NC}";dnf clean all
rm -rf /var/cache/dnf
/sbin/service rpcbind start
mount -a
systemctl status firewalld > /var/tmp/firewalldespues.txt
echo -e "${BLUE}Procesos Antes y Después de redis${NC}";grep -i redis /var/tmp/ps.txt | wc -l && ps -ef | grep -i redis|grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de java${NC}";grep -i java /var/tmp/ps.txt | wc -l && ps -ef | grep -i java |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de httpd${NC}";grep -i httpd /var/tmp/ps.txt | wc -l && ps -ef | grep -i httpd |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de web${NC}";grep -i web /var/tmp/ps.txt | wc -l && ps -ef | grep -i web |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de mq${NC}";grep -i mq /var/tmp/ps.txt | wc -l && ps -ef | grep -i mq |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de oracle${NC}";grep -i ora /var/tmp/ps.txt | wc -l && ps -ef | grep -i ora |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Listeners Activos Antes y Después${NC}";grep -i listen /var/tmp/ps.txt | wc -l && ps -ef | grep -i listen |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de db2${NC}";grep -i db2 /var/tmp/ps.txt | wc -l && ps -ef | grep -i db2 |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de mysql${NC}";grep -i mysql /var/tmp/ps.txt | wc -l && ps -ef | grep -i mysql |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de mongo${NC}";grep -i mongo* /var/tmp/ps.txt | wc -l && ps -ef | grep -i mongo* | grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de postgres${NC}";grep -i postgres /var/tmp/ps.txt | wc -l && ps -ef | grep -i postgres |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de postfix${NC}";grep -i postfix /var/tmp/ps.txt | wc -l && ps -ef | grep -i postfix |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de ldap${NC}";grep -i ldap /var/tmp/ps.txt | wc -l && ps -ef | grep -i ldap |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de ems${NC}";grep -i ems /var/tmp/ps.txt | wc -l && ps -ef | grep -i ems|grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de Apache${NC}";grep -i root /var/tmp/permisos_apache.txt | wc -l && grep -i root /var/tmp/permisos_apacheDespues.txt| wc -l
echo -e "${BLUE}Procesos Antes y Después de NFS/RPC/rpcbind/winbind${NC}";grep -ie nfs -ie rpc -ie rpcbind -ie winbind /var/tmp/NFS.txt | wc -l && ps -ef | grep -ie nfs -ie rpc -ie rpcbind -ie winbind |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos Antes y Después de smb/nmb/winbind${NC}";grep -ie smb  -ie nmb -ie winbind /var/tmp/Servisamba.txt | wc -l && ps -fea | grep -ie smb  -ie nmb -ie winbind |grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Procesos en general antes y después${NC}";cat /var/tmp/serviciosActivosAntes.txt | wc -l && systemctl --type service|grep -i active|awk {'print $1'}|grep -v "color=auto\|grep -i"| wc -l
echo -e "${BLUE}Sistema de archivos tmpfs antes y después${NC}"; cat /var/tmp/df.txt | grep -v tmpfs | wc -l ; df -hTP | grep -v tmpfs | wc -l
echo -e "${BLUE}Interfaces de red antes y después${NC}";cat /var/tmp/ipAddr.txt | grep inet | wc -l && ipAddr | grep inet |grep -vi "grep"| wc -l
echo -e "${BLUE}Servidores DNS antes y después${NC}";cat /var/tmp/resolv.conf.back | wc -l && cat /etc/resolv.conf | wc -l
echo -e "${BLUE}Número de conexiones antes:${NC}"; cat /var/tmp/ss.txt | wc -l; cat /var/tmp/ss.txt; echo -e "${BLUE}Numero de conexiones despues:${NC}"; ss | wc -l; ss
echo -e "${BLUE}Versión del SO antes:${NC}";cat /var/tmp/versionRH.txt; echo -e "${BLUE}Versión del SO después:${NC}"; cat /etc/redhat-release; uname -r
echo -e "${BLUE}Procesos antes y después de firewall${NC}";cat /var/tmp/serviciosActivosAntes.txt | grep -i firewall | wc -l; cat /var/tmp/serviciosActivosDespues.txt | grep -i firewall | wc -l
echo -e "${BLUE}Estado y configuración antes y después de firewall${NC}";cat /var/tmp/firewallantes.txt | wc -l;cat /var/tmp/firewalldespues.txt | wc -l
echo -e "${BLUE}Semáforo Kernel antes y después${NC}";cat /var/tmp/semaforo.txt;cat /proc/sys/kernel/sem
cat /var/tmp/semaforo_id.txt;cat /proc/sys/kernel/sem_next_id
echo -e "${BLUE}Limites de Kernel antes${NC}";cat /var/tmp/semaforo_kernel.txt;echo -e "${BLUE}Limites de Kernel después${NC}";ipcs -l
