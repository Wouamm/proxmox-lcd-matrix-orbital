#!/bin/bash

# 🛠️ CONFIGURATION
GITHUB_USER="Wouamm"
REPO_NAME="proxmox-lcd-matrix-orbital"
BRANCH="main"

SCRIPT_NAME="proxmox-lcd-matrix-orbital.py"
INSTALL_DIR="/root/scripts"
URL_RAW="https://raw.githubusercontent.com/$GITHUB_USER/$REPO_NAME/$BRANCH"
PYTHON_SCRIPT="$INSTALL_DIR/$SCRIPT_NAME"

echo "📂 Verification du dossier d'installation..."
mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR" || exit 1

echo "🚀 Installation des pre-requis systeme et des modules Python (APT)..."
apt update && apt install python3-serial python3-psutil smartmontools lm-sensors curl -y

# ------------------------------------------------------------------------------
# 🔍 DETECT EXISTING INSTALLATION & RECOVER VALUES
# ------------------------------------------------------------------------------
PREV_INSTALLED=false
if [ -f "$PYTHON_SCRIPT" ]; then
    PREV_INSTALLED=true
    echo "🔍 Ancienne installation detectee dans $PYTHON_SCRIPT !"
    
    EXISTING_LANG=$(grep -E "^LANGUAGE\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' "' || echo "FR")
    EXISTING_TEMP=$(grep -E "^TEMPERATURE_UNIT\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' "' || echo "C")
    EXISTING_DATE=$(grep -E "^DATE_FORMAT\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' "' || echo "%d/%m/%Y")
    EXISTING_DEFAULT_BRIGHT=$(grep -E "^DEFAULT_BRIGHTNESS\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' ' || echo "200")
    EXISTING_CLOCK_BRIGHT=$(grep -E "^CLOCK_BRIGHTNESS\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' ' || echo "1")
    EXISTING_NIGHT_BRIGHT=$(grep -E "^NIGHT_BRIGHTNESS\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' ' || echo "40")
    EXISTING_SCHEDULE_MODE=$(grep -E "^SCHEDULE_MODE\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' "' || echo "DISABLED")
    
    EXISTING_PORT=$(grep -E "^SERIAL_PORT\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d " '" || echo "/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0")
    EXISTING_CLUSTER=$(grep -E "^ENABLE_CLUSTER_MENU\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' ' || echo "True")
    EXISTING_IP_02=$(grep -E "^IP_PVE_02\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' "' || echo "192.168.1.51")
    EXISTING_NAME_02=$(grep -E "^NAME_PVE_02\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' "' || echo "PVE-02")
    EXISTING_IP_03=$(grep -E "^IP_PVE_03\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' "' || echo "192.168.1.52")
    EXISTING_NAME_03=$(grep -E "^NAME_PVE_03\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' "' || echo "PVE-03")
    EXISTING_RETENTION=$(grep -E "^ALERT_RETENTION_DAYS\s*=" "$PYTHON_SCRIPT" | cut -d'=' -f2 | tr -d ' ' || echo "30")

    echo ""
    echo "📋 CONFIGURATION ACTUELLE DETECTEE :"
    echo "  - Langue : $EXISTING_LANG"
    echo "  - Unite temp. : °$EXISTING_TEMP"
    echo "  - Port Serie : $EXISTING_PORT"
    echo "  - Luminosite active par defaut : $EXISTING_DEFAULT_BRIGHT / 255"
    echo "  - Luminosite horloge jour par defaut : $EXISTING_CLOCK_BRIGHT / 255"
    echo "  - Mode variation horloge nuit : $EXISTING_SCHEDULE_MODE (Nuit: $EXISTING_NIGHT_BRIGHT/255)"
    echo "  - Menu Cluster : $EXISTING_CLUSTER"
    if [ "$EXISTING_CLUSTER" == "True" ]; then
        echo "    * Noeud 1 : $EXISTING_NAME_02 ($EXISTING_IP_02)"
        echo "    * Noeud 2 : $EXISTING_NAME_03 ($EXISTING_IP_03)"
        echo "    * Retention des alertes : $EXISTING_RETENTION jours"
    fi
    echo ""

    PS3="👉 Que souhaitez-vous faire ? "
    REPLY=""
    select MODE_CHOICE in "Conserver la configuration existante (Mettre a jour le script uniquement)" "Reconfigurer partiellement / totalement"; do
        case $REPLY in
            1) 
                KEEP_CONFIG=true
                echo "✅ Conservation de la configuration actuelle."
                break 
                ;;
            2) 
                KEEP_CONFIG=false
                echo "🔄 Passage a l'assistant de reconfiguration..."
                break 
                ;;
            *) echo "❌ Choix invalide." ;;
        esac
    done
fi

echo "📥 Telechargement de la derniere version de $SCRIPT_NAME..."
curl -sSL "$URL_RAW/$SCRIPT_NAME" -o "$SCRIPT_NAME"

if [ ! -f "$SCRIPT_NAME" ] || [ ! -s "$SCRIPT_NAME" ]; then
    echo "❌ Erreur: Echec du telechargement depuis GitHub. Veuillez verifier l'URL ou le depot."
    exit 1
fi

if [ "$KEEP_CONFIG" == "true" ]; then
    echo "⚙️ Reapplication de votre configuration enregistree dans le nouveau script..."
    SELECTED_LANG=${EXISTING_LANG:-FR}
    SELECTED_TEMP=${EXISTING_TEMP:-C}
    SELECTED_DATE=${EXISTING_DATE:-"%d/%m/%Y"}
    SELECTED_BRIGHTNESS=${EXISTING_DEFAULT_BRIGHT:-200}
    SELECTED_CLOCK_BRIGHTNESS=${EXISTING_CLOCK_BRIGHT:-1}
    SELECTED_SCHEDULE_MODE=${EXISTING_SCHEDULE_MODE:-DISABLED}
    SELECTED_NIGHT_BRIGHT=${EXISTING_NIGHT_BRIGHT:-40}
    SELECTED_PORT=${EXISTING_PORT:-"/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0"}
    SELECTED_CLUSTER=${EXISTING_CLUSTER:-True}
    INPUT_IP_02=${EXISTING_IP_02:-"192.168.1.51"}
    INPUT_NAME_02=${EXISTING_NAME_02:-"PVE-02"}
    INPUT_IP_03=${EXISTING_IP_03:-"192.168.1.52"}
    INPUT_NAME_03=${EXISTING_NAME_03:-"PVE-03"}
    SELECTED_RETENTION=${EXISTING_RETENTION:-30}
else
    echo "===================================================="
    echo "🎯 ASSISTANT DE CONFIGURATION INTERACTIF"
    echo "===================================================="

    # 🌐 1. LANGUE
    echo "🌐 Choix de la langue d'affichage..."
    PS3="👉 Veuillez selectionner la langue : "
    REPLY=""
    select LANG_CHOICE in "English (EN)" "French (FR)"; do
        case $REPLY in
            1) SELECTED_LANG="EN"; break ;;
            2) SELECTED_LANG="FR"; break ;;
            *) echo "❌ Selection invalide." ;;
        esac
    done
    echo "✅ Langue selectionnee : $SELECTED_LANG"
    echo ""

    # 🌡️ 1b. UNITE DE TEMPERATURE
    echo "🌡️ Choix de l'unite de temperature..."
    PS3="👉 Veuillez selectionner l'unite : "
    REPLY=""
    select TEMP_CHOICE in "Celsius (°C)" "Fahrenheit (°F)"; do
        case $REPLY in
            1) SELECTED_TEMP="C"; break ;;
            2) SELECTED_TEMP="F"; break ;;
            *) echo "❌ Selection invalide." ;;
        esac
    done
    echo "✅ Temperature fixee en : °$SELECTED_TEMP"
    echo ""

    # 📅 1c. FORMAT DE DATE
    echo "📅 Format de date pour l'horloge..."
    PS3="👉 Selectionnez le format souhaité : "
    REPLY=""
    select DATE_CHOICE in "Europeen Long (JJ/MM/AAAA)" "Americain Long (MM/JJ/AAAA)"; do
        case $REPLY in
            1) SELECTED_DATE="%d/%m/%Y"; break ;;
            2) SELECTED_DATE="%m/%d/%Y"; break ;;
            *) echo "❌ Selection invalide." ;;
        esac
    done
    echo ""

    # 💡 1d. LUMINOSITÉ PAR DÉFAUT
    echo "💡 Configuration des niveaux de luminosite..."
    read -p "📝 Luminosite active par defaut (0-255) [${EXISTING_DEFAULT_BRIGHT:-200}]: " INPUT_BRIGHTNESS
    SELECTED_BRIGHTNESS=${INPUT_BRIGHTNESS:-${EXISTING_DEFAULT_BRIGHT:-200}}

    read -p "📝 Luminosite de l'horloge en journee (0-255) [${EXISTING_CLOCK_BRIGHT:-1}]: " INPUT_CLOCK_BRIGHTNESS
    SELECTED_CLOCK_BRIGHTNESS=${INPUT_CLOCK_BRIGHTNESS:-${EXISTING_CLOCK_BRIGHT:-1}}
    echo ""

    # 🌙 1e. VARIATION HORAIRE DE L'HORLOGE
    echo "🌙 Variation horaire de l'horloge de veille..."
    PS3="👉 Mode de diminution horaire pour l'horloge nocturne : "
    REPLY=""
    select SCHEDULE_CHOICE in "Desactive (Luminosite veille fixe)" "Automatique Profils Ete / Hiver (CEST/CET Europe)" "Heures fixes quotidien"; do
        case $REPLY in
            1) 
                SELECTED_SCHEDULE_MODE="DISABLED"
                echo "✅ Variation horaire desactivee."
                break 
                ;;
            2) 
                SELECTED_SCHEDULE_MODE="SEASONAL"
                echo "✅ Mode saisonnier Ete/Hiver active."
                read -p "📝 Luminosite horloge nocturne (0-255) [${EXISTING_NIGHT_BRIGHT:-40}]: " INPUT_NIGHT_BRIGHT
                SELECTED_NIGHT_BRIGHT=${INPUT_NIGHT_BRIGHT:-${EXISTING_NIGHT_BRIGHT:-40}}
                
                read -p "📝 Plage Ete - Debut nuit [22:30]: " S_START
                SELECTED_SUMMER_START=${S_START:-22:30}
                read -p "📝 Plage Ete - Fin nuit / Matin [06:30]: " S_END
                SELECTED_SUMMER_END=${S_END:-06:30}
                
                read -p "📝 Plage Hiver - Debut nuit [20:00]: " W_START
                SELECTED_WINTER_START=${W_START:-20:00}
                read -p "📝 Plage Hiver - Fin nuit / Matin [07:30]: " W_END
                SELECTED_WINTER_END=${W_END:-07:30}
                break 
                ;;
            3) 
                SELECTED_SCHEDULE_MODE="FIXED"
                echo "✅ Mode heures fixes quotidiennes active."
                read -p "📝 Luminosite horloge nocturne (0-255) [${EXISTING_NIGHT_BRIGHT:-40}]: " INPUT_NIGHT_BRIGHT
                SELECTED_NIGHT_BRIGHT=${INPUT_NIGHT_BRIGHT:-${EXISTING_NIGHT_BRIGHT:-40}}
                
                read -p "📝 Heure de debut de nuit quotidienne [21:00]: " F_START
                SELECTED_FIXED_START=${F_START:-21:00}
                read -p "📝 Heure de fin de nuit / matin [07:00]: " F_END
                SELECTED_FIXED_END=${F_END:-07:00}
                break 
                ;;
            *) echo "❌ Selection invalide." ;;
        esac
    done
    echo ""

    # 🔌 2. DÉTECTION DU PORT SÉRIE
    echo "🔍 Detection des ecrans Matrix Orbital..."
    while true; do
        SERIAL_DEVICES=(/dev/serial/by-id/*)

        if [ ! -e "${SERIAL_DEVICES[0]}" ]; then
            echo "⚠️ Aucun peripherique serie trouve dans /dev/serial/by-id/."
            PS3="👉 Que voulez-vous faire ? "
            REPLY=""
            select OPT in "Relancer la detection" "Utiliser le port precedent / valeur par defaut"; do
                case $REPLY in
                    1) echo "🔄 Re-detection..."; break ;;
                    2) SELECTED_PORT=${EXISTING_PORT:-"/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0"}; break 2 ;;
                    *) echo "❌ Selection invalide." ;;
                esac
            done
        else
            echo "Peripheriques trouves :"
            PS3="👉 Selectionnez le numero correspondant a votre ecran : "
            REPLY=""
            
            select DEVICE in "${SERIAL_DEVICES[@]}" "Conserver la valeur precedente ($EXISTING_PORT)"; do
                if [ "$DEVICE" == "Conserver la valeur precedente ($EXISTING_PORT)" ]; then
                    SELECTED_PORT=${EXISTING_PORT:-"/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0"}
                    break 2
                elif [ -n "$DEVICE" ]; then
                    SELECTED_PORT="$DEVICE"
                    break 2
                else
                    echo "❌ Selection invalide."
                fi
            done
        fi
    done
    echo ""

    # 🌐 3. CONFIGURATION CLUSTER
    echo "🖥️ Monitoring Cluster Proxmox..."
    PS3="👉 Activer le suivi des noeuds du cluster ? "
    REPLY=""
    select CLUSTER_CHOICE in "Oui" "Non"; do
        case $REPLY in
            1) 
                SELECTED_CLUSTER="True"
                echo "✅ Suivi Cluster active."
                echo ""
                read -p "📝 Adresse IP pour PVE-02 [${EXISTING_IP_02:-192.168.1.51}]: " INPUT_IP_02
                INPUT_IP_02=${INPUT_IP_02:-${EXISTING_IP_02:-192.168.1.51}}
                read -p "📝 Nom d'affichage PVE-02 [${EXISTING_NAME_02:-PVE-02}]: " INPUT_NAME_02
                INPUT_NAME_02=${INPUT_NAME_02:-${EXISTING_NAME_02:-PVE-02}}
                
                echo ""
                read -p "📝 Adresse IP pour PVE-03 [${EXISTING_IP_03:-192.168.1.52}]: " INPUT_IP_03
                INPUT_IP_03=${INPUT_IP_03:-${EXISTING_IP_03:-192.168.1.52}}
                read -p "📝 Nom d'affichage PVE-03 [${EXISTING_NAME_03:-PVE-03}]: " INPUT_NAME_03
                INPUT_NAME_03=${INPUT_NAME_03:-${EXISTING_NAME_03:-PVE-03}}
                
                echo ""
                read -p "📝 Duree de retention de l'historique des alertes en jours [${EXISTING_RETENTION:-30}]: " INPUT_RETENTION
                SELECTED_RETENTION=${INPUT_RETENTION:-${EXISTING_RETENTION:-30}}
                break 
                ;;
            2) 
                SELECTED_CLUSTER="False"
                echo "✅ Suivi Cluster desactive."
                break 
                ;;
            *) echo "❌ Selection invalide." ;;
        esac
    done
    echo ""
fi

# ⚙️ INJECTION DANS LE FICHIER PYTHON
echo "⚙️ Application des reglages dans $SCRIPT_NAME..."

sed -i "s|^LANGUAGE\s*=.*|LANGUAGE = \"$SELECTED_LANG\"|" "$SCRIPT_NAME"
sed -i "s|^TEMPERATURE_UNIT\s*=.*|TEMPERATURE_UNIT = \"$SELECTED_TEMP\"|" "$SCRIPT_NAME"
sed -i "s|^DATE_FORMAT\s*=.*|DATE_FORMAT = \"$SELECTED_DATE\"|" "$SCRIPT_NAME"
sed -i "s|^DEFAULT_BRIGHTNESS\s*=.*|DEFAULT_BRIGHTNESS     = $SELECTED_BRIGHTNESS|" "$SCRIPT_NAME"
sed -i "s|^CLOCK_BRIGHTNESS\s*=.*|CLOCK_BRIGHTNESS       = $SELECTED_CLOCK_BRIGHTNESS|" "$SCRIPT_NAME"

sed -i "s|^SCHEDULE_MODE\s*=.*|SCHEDULE_MODE          = \"$SELECTED_SCHEDULE_MODE\"|" "$SCRIPT_NAME"
if [ "$SELECTED_SCHEDULE_MODE" == "FIXED" ]; then
    sed -i "s|^NIGHT_BRIGHTNESS\s*=.*|NIGHT_BRIGHTNESS       = ${SELECTED_NIGHT_BRIGHT:-40}|" "$SCRIPT_NAME"
    sed -i "s|^FIXED_NIGHT_START\s*=.*|FIXED_NIGHT_START      = \"$SELECTED_FIXED_START\"|" "$SCRIPT_NAME"
    sed -i "s|^FIXED_NIGHT_END\s*=.*|FIXED_NIGHT_END        = \"$SELECTED_FIXED_END\"|" "$SCRIPT_NAME"
elif [ "$SELECTED_SCHEDULE_MODE" == "SEASONAL" ]; then
    sed -i "s|^NIGHT_BRIGHTNESS\s*=.*|NIGHT_BRIGHTNESS       = ${SELECTED_NIGHT_BRIGHT:-40}|" "$SCRIPT_NAME"
    sed -i "s|^SUMMER_NIGHT_START\s*=.*|SUMMER_NIGHT_START     = \"$SELECTED_SUMMER_START\"|" "$SCRIPT_NAME"
    sed -i "s|^SUMMER_NIGHT_END\s*=.*|SUMMER_NIGHT_END       = \"$SELECTED_SUMMER_END\"|" "$SCRIPT_NAME"
    sed -i "s|^WINTER_NIGHT_START\s*=.*|WINTER_NIGHT_START     = \"$SELECTED_WINTER_START\"|" "$SCRIPT_NAME"
    sed -i "s|^WINTER_NIGHT_END\s*=.*|WINTER_NIGHT_END       = \"$SELECTED_WINTER_END\"|" "$SCRIPT_NAME"
fi

sed -i "s|^SERIAL_PORT\s*=.*|SERIAL_PORT       = '$SELECTED_PORT'|" "$SCRIPT_NAME"
sed -i "s|^ENABLE_CLUSTER_MENU\s*=.*|ENABLE_CLUSTER_MENU = $SELECTED_CLUSTER|" "$SCRIPT_NAME"

if [ "$SELECTED_CLUSTER" == "True" ]; then
    sed -i "s|^IP_PVE_02\s*=.*|IP_PVE_02   = \"$INPUT_IP_02\"|" "$SCRIPT_NAME"
    sed -i "s|^NAME_PVE_02\s*=.*|NAME_PVE_02 = \"$INPUT_NAME_02\"|" "$SCRIPT_NAME"
    sed -i "s|^IP_PVE_03\s*=.*|IP_PVE_03   = \"$INPUT_IP_03\"|" "$SCRIPT_NAME"
    sed -i "s|^NAME_PVE_03\s*=.*|NAME_PVE_03 = \"$INPUT_NAME_03\"|" "$SCRIPT_NAME"
    sed -i "s|^ALERT_RETENTION_DAYS\s*=.*|ALERT_RETENTION_DAYS   = ${SELECTED_RETENTION:-30}|" "$SCRIPT_NAME"
fi

echo "✅ Configuration enregistree avec succes !"
echo "===================================================="
echo ""

echo "⚙️ Verification et redemarrage du service systemd..."
cat <<EOF > /etc/systemd/system/proxmox-lcd.service
[Unit]
Description=Matrix Orbital Display Script for Proxmox
After=pve-cluster.service network.target

[Service]
Type=simple
User=root
WorkingDirectory=$INSTALL_DIR
ExecStart=/usr/bin/python3 $INSTALL_DIR/$SCRIPT_NAME
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable proxmox-lcd.service
systemctl restart proxmox-lcd.service

echo ""
echo "✅ Installation / mise a jour terminee !"
systemctl status proxmox-lcd.service
