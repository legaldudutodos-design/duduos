#!/bin/bash
# Grava o DuduOS 3.11 direto num pendrive (apaga o pendrive). Rodar no DuduOS do DVD:
#   sudo bash p
principal() {
BASE=${BASE:-https://raw.githubusercontent.com/legaldudutodos-design/duduos/v3.11}
SOMA=9e3eaaa4686e1122f45137e2cdfdea14d60e099aa51bb637c4c3f0716b65fbaa
TOTAL=1153433600
PEDACO=30408704
erro() { echo; echo "ERRO: $*"; exit 1; }
[ "$(id -u)" = 0 ] || erro "Faltou o sudo no comando."
grep -qw boot=casper /proc/cmdline || erro "Rode isto no DuduOS ligado pelo DVD."

DVD=$(findmnt -no SOURCE /cdrom)
DVD=$(lsblk -no PKNAME "$DVD" 2>/dev/null | head -1 | grep . || basename "$DVD")
mapfile -t DISCOS < <(lsblk -dnpo NAME,TYPE,TRAN | awk -v d="/dev/$DVD" '$2=="disk" && $3=="usb" && $1!=d {print $1}')
[ ${#DISCOS[@]} -gt 0 ] || erro "Não achei pendrive. Coloque o pendrive e tente de novo."
[ ${#DISCOS[@]} = 1 ] || erro "Tem mais de um disco USB. Deixe só o pendrive."
D=${DISCOS[0]}
TAM=$(blockdev --getsize64 $D)
[ "$TAM" -ge 3500000000 ] || erro "Pendrive pequeno. Use um de 4 GB ou mais."
[ "$TAM" -le 70000000000 ] || erro "Esse disco é grande demais para ser o pendrive. Não mexi em nada."

echo; echo "Achei este pendrive:"; echo
lsblk -po NAME,SIZE,MODEL,LABEL $D
echo; echo "TUDO que está nele será APAGADO."
r=${CONFIRMA:-}
[ -n "$r" ] || read -rp "Digite SIM para gravar: " r </dev/tty
[ "${r^^}" = SIM ] || erro "Cancelado, nada foi mudado."

for x in $(lsblk -lnpo NAME $D); do umount "$x" 2>/dev/null; done
for x in $(lsblk -lnpo NAME $D); do
    python3 -c 'import os,sys; os.close(os.open(sys.argv[1], os.O_RDONLY|os.O_EXCL))' "$x" 2>/dev/null ||
        erro "O pendrive está em uso. Desligue, tire o pendrive, ligue pelo DVD e só depois coloque ele."
done
for x in $(lsblk -lnpo NAME $D | tail -n +2); do wipefs -aqf "$x"; done
wipefs -aqf $D || erro "Não consegui apagar o pendrive."
udevadm settle

n=$(( (TOTAL + PEDACO - 1) / PEDACO ))
tmp=$(mktemp)
for i in $(seq 1 $n); do
    f=$(printf 'parte.%03d' $i)
    quer=$PEDACO; [ $i = $n ] && quer=$(( TOTAL - (n-1)*PEDACO ))
    ok=0
    for vez in 1 2 3 4 5; do
        python3 -c 'import sys,urllib.request as u; open(sys.argv[2],"wb").write(u.urlopen(sys.argv[1],timeout=60).read())' "$BASE/$f" $tmp 2>/dev/null && [ "$(stat -c %s $tmp)" = $quer ] && ok=1 && break
        sleep 5
    done
    [ $ok = 1 ] || erro "A internet falhou. Veja o Wi-Fi e rode o comando de novo."
    dd if=$tmp of=$D bs=1M seek=$(( (i-1)*PEDACO )) oflag=seek_bytes conv=notrunc,fsync status=none ||
        erro "Não consegui gravar no pendrive."
    echo "Gravando... $(( i*100/n ))%"
done
rm -f $tmp
echo "Conferindo..."
sync; echo 3 > /proc/sys/vm/drop_caches
[ "$(head -c $TOTAL $D | sha256sum | cut -c1-64)" = $SOMA ] || erro "A cópia não ficou igual. Rode de novo ou troque o pendrive."
blockdev --rereadpt $D 2>/dev/null
echo; echo "PRONTO! Desligue, tire o DVD, deixe o pendrive e ligue escolhendo o USB."
}
principal
