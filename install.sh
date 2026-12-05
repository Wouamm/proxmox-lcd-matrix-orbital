#!/bin/bash

# 🛠️ CONFIGURATION
GITHUB_USER="Wouamm"
REPO_NAME="proxmox-lcd-matrix-orbital"
BRANCH="main"

SCRIPT_NAME="proxmox-lcd-matrix-orbital.py"
INSTALL_DIR="/root/scripts"
URL_RAW="https://raw.githubusercontent.com/$GITHUB_USER/$REPO_NAME/$BRANCH"
PYTHON_SCRIPT="$INSTALL_DIR/$SCRIPT_NAME"
SERVICE_NAME="proxmox-lcd.service"
SERVICE_FILE="/etc/systemd/system/$SERVICE_NAME"
HISTORY_FILE="$INSTALL_DIR/cluster_alerts_history.json"
BRIGHTNESS_FILE="$INSTALL_DIR/brightness_state.json"

# ==============================================================================
# 🌐 0. WIZARD LANGUAGE SELECTION & MAIN CANCEL OPTION
# ==============================================================================
echo "===================================================="
echo "🌐 WIZARD LANGUAGE / LANGUE DE L'ASSISTANT"
echo "===================================================="
PS3="👉 Select wizard language / Choisissez la langue de l'assistant : "
REPLY=""
select WIZ_CHOICE in "English (EN)" "Français (FR)" "Annuler / Cancel"; do
    case $REPLY in
        1) WIZ_LANG="EN"; break ;;
        2) WIZ_LANG="FR"; break ;;
        3) 
            echo "❌ Operations annulées / Operation cancelled."
            exit 0
            ;;
        *) echo "Invalid selection / Choix invalide." ;;
    esac
done
echo ""

# Helper functions for bilingual wizard output
msg_dir() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "📂 Verification du dossier d'installation..."
    else echo "📂 Checking installation directory..."
    fi
}

msg_apt() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "🚀 Installation des pre-requis systeme et des modules Python (APT)..."
    else echo "🚀 Installing system prerequisites and Python modules (APT)..."
    fi
}

msg_dl() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "📥 Telechargement de la derniere version de $SCRIPT_NAME..."
    else echo "📥 Downloading latest version of $SCRIPT_NAME..."
    fi
}

msg_dl_err() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "❌ Erreur : Echec du telechargement depuis GitHub. Verifiez l'URL ou le depot."
    else echo "❌ Error: Failed to download from GitHub. Please check URL or repository."
    fi
}

msg_prev_found() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "🔍 Ancienne installation detectee dans $PYTHON_SCRIPT !"
    else echo "🔍 Previous installation detected in $PYTHON_SCRIPT !"
    fi
}

msg_prev_summary() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "📋 CONFIGURATION ACTUELLE DETECTEE :"
    else echo "📋 CURRENT DETECTED CONFIGURATION :"
    fi
}

msg_uninstall_confirm() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "⚠️ Voulez-vous conserver votre configuration et/ou vos fichiers de donnees (alertes, luminosite) avant de desinstaller ?"
    else echo "⚠️ Do you want to keep your configuration and/or data files (alerts, brightness) before uninstalling?"
    fi
}

msg_uninstalling() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "🗑️ Desinstallation en cours..."
    else echo "🗑️ Uninstalling..."
    fi
}

msg_uninstalled_done() {
    if [ "$WIZ_LANG" == "FR" ]; then echo "✅ Desinstallation terminee."
    else echo "✅ Uninstallation complete."
    fi
}

# ==============================================================================
# 🔍 DETECT EXISTING INSTALLATION & RECOVER VALUES (INTERACTIVE LOOP)
# ==============================================================================
PREV_INSTALLED=false
if [ -f "$PYTHON_SCRIPT" ] || [ -f "$SERVICE_FILE" ]; then
    PREV_INSTALLED=true
    msg_prev_found

    EXISTING_LANG=$(grep -E "^LANGUAGE\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "FR")
    EXISTING_TEMP=$(grep -E "^TEMPERATURE_UNIT\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "C")
    EXISTING_DATE=$(grep -E "^DATE_FORMAT\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "%d/%m/%Y")
    EXISTING_DEFAULT_BRIGHT=$(grep -E "^DEFAULT_BRIGHTNESS\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' ' || echo "200")
    EXISTING_CLOCK_BRIGHT=$(grep -E "^CLOCK_BRIGHTNESS\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' ' || echo "80")
    EXISTING_NIGHT_BRIGHT=$(grep -E "^NIGHT_BRIGHTNESS\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' ' || echo "25")
    EXISTING_SCHEDULE_MODE=$(grep -E "^SCHEDULE_MODE\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "DISABLED")

    EXISTING_FIXED_START=$(grep -E "^FIXED_NIGHT_START\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "21:00")
    EXISTING_FIXED_END=$(grep -E "^FIXED_NIGHT_END\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "07:00")
    EXISTING_SUMMER_START=$(grep -E "^SUMMER_NIGHT_START\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "22:30")
    EXISTING_SUMMER_END=$(grep -E "^SUMMER_NIGHT_END\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "06:30")
    EXISTING_WINTER_START=$(grep -E "^WINTER_NIGHT_START\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "18:30")
    EXISTING_WINTER_END=$(grep -E "^WINTER_NIGHT_END\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "07:30")

    EXISTING_PORT=$(grep -E "^SERIAL_PORT\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d " '" || echo "/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0")
    EXISTING_CLUSTER=$(grep -E "^ENABLE_CLUSTER_MENU\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' ' || echo "True")
    EXISTING_IP_02=$(grep -E "^IP_PVE_02\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "192.168.1.51")
    EXISTING_NAME_02=$(grep -E "^NAME_PVE_02\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "PVE-02")
    EXISTING_IP_03=$(grep -E "^IP_PVE_03\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "192.168.1.52")
    EXISTING_NAME_03=$(grep -E "^NAME_PVE_03\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' "' || echo "PVE-03")
    EXISTING_RETENTION=$(grep -E "^ALERT_RETENTION_DAYS\s*=" "$PYTHON_SCRIPT" 2>/dev/null | cut -d'=' -f2 | tr -d ' ' || echo "30")

    while true; do
        echo ""
        msg_prev_summary
        if [ "$WIZ_LANG" == "FR" ]; then
            echo "  - Langue : $EXISTING_LANG"
            echo "  - Unite temp. : °$EXISTING_TEMP"
            echo "  - Port Serie : $EXISTING_PORT"
            echo "  - Luminosite active par defaut : $EXISTING_DEFAULT_BRIGHT / 255"
            echo "  - Luminosite horloge jour par defaut : $EXISTING_CLOCK_BRIGHT / 255"
            echo "  - Mode variation horloge nuit : $EXISTING_SCHEDULE_MODE (Nuit: $EXISTING_NIGHT_BRIGHT/255)"
            if [ "$EXISTING_SCHEDULE_MODE" == "SEASONAL" ]; then
                echo "    * Profil Ete : $EXISTING_SUMMER_START -> $EXISTING_SUMMER_END"
                echo "    * Profil Hiver : $EXISTING_WINTER_START -> $EXISTING_WINTER_END"
            elif [ "$EXISTING_SCHEDULE_MODE" == "FIXED" ]; then
                echo "    * Heures fixes : $EXISTING_FIXED_START -> $EXISTING_FIXED_END"
            fi
            echo "  - Menu Cluster : $EXISTING_CLUSTER"
            if [ "$EXISTING_CLUSTER" == "True" ]; then
                echo "    * Noeud 1 : $EXISTING_NAME_02 ($EXISTING_IP_02)"
                echo "    * Noeud 2 : $EXISTING_NAME_03 ($EXISTING_IP_03)"
                echo "    * Retention des alertes : $EXISTING_RETENTION jours"
            fi
            echo ""
            PS3="👉 Que souhaitez-vous faire ? "
            REPLY=""
            select MODE_CHOICE in "Conserver la configuration existante (Mettre a jour le script uniquement)" "Reconfigurer partiellement / totalement" "Desinstaller le service et le script" "Annuler / Quitter"; do
                case $REPLY in
                    1) ACTION_MODE="KEEP"; break 2 ;;
                    2) ACTION_MODE="RECONFIG"; break 2 ;;
                    3) ACTION_MODE="UNINSTALL"; break ;;
                    4) echo "❌ Operations annulées."; exit 0 ;;
                    *) echo "❌ Choix invalide." ;;
                esac
            done
        else
            echo "  - Language: $EXISTING_LANG"
            echo "  - Temp. unit: °$EXISTING_TEMP"
            echo "  - Serial port: $EXISTING_PORT"
            echo "  - Default active brightness: $EXISTING_DEFAULT_BRIGHT / 255"
            echo "  - Daytime clock brightness: $EXISTING_CLOCK_BRIGHT / 255"
            echo "  - Night clock dimming mode: $EXISTING_SCHEDULE_MODE (Night: $EXISTING_NIGHT_BRIGHT/255)"
            if [ "$EXISTING_SCHEDULE_MODE" == "SEASONAL" ]; then
                echo "    * Summer profile: $EXISTING_SUMMER_START -> $EXISTING_SUMMER_END"
                echo "    * Winter profile: $EXISTING_WINTER_START -> $EXISTING_WINTER_END"
            elif [ "$EXISTING_SCHEDULE_MODE" == "FIXED" ]; then
                echo "    * Fixed hours: $EXISTING_FIXED_START -> $EXISTING_FIXED_END"
            fi
            echo "  - Cluster menu: $EXISTING_CLUSTER"
            if [ "$EXISTING_CLUSTER" == "True" ]; then
                echo "    * Node 1: $EXISTING_NAME_02 ($EXISTING_IP_02)"
                echo "    * Node 2: $EXISTING_NAME_03 ($EXISTING_IP_03)"
                echo "    * Alert history retention: $EXISTING_RETENTION days"
            fi
            echo ""
            PS3="👉 What would you like to do? "
            REPLY=""
            select MODE_CHOICE in "Keep existing configuration (Update script only)" "Reconfigure partially / completely" "Uninstall service and script" "Cancel / Exit"; do
                case $REPLY in
                    1) ACTION_MODE="KEEP"; break 2 ;;
                    2) ACTION_MODE="RECONFIG"; break 2 ;;
                    3) ACTION_MODE="UNINSTALL"; break ;;
                    4) echo "❌ Operations cancelled."; exit 0 ;;
                    *) echo "❌ Invalid selection." ;;
                esac
            done
        fi

        # 🗑️ UNINSTALL SUB-MENU WORKFLOW WITH "BACK" OPTION
        if [ "$ACTION_MODE" == "UNINSTALL" ]; then
            echo ""
            msg_uninstall_confirm
            UNINST_CANCELLED=false
            if [ "$WIZ_LANG" == "FR" ]; then
                PS3="👉 Option de desinstallation : "
                REPLY=""
                select UNINST_OPT in "Desinstaller tout (Supprimer script, service, historique et etat de luminosite)" "Desinstaller le script et le service, MAIS CONSERVER la configuration et l'historique/luminosite" "Retour au menu principal"; do
                    case $REPLY in
                        1) KEEP_DATA=false; break ;;
                        2) KEEP_DATA=true; break ;;
                        3) UNINST_CANCELLED=true; break ;;
                        *) echo "❌ Choix invalide." ;;
                    esac
                done
            else
                PS3="👉 Uninstall option: "
                REPLY=""
                select UNINST_OPT in "Full uninstall (Remove script, service, config, history & brightness state)" "Remove script & service ONLY, KEEP configuration, history & brightness state" "Back to main menu"; do
                    case $REPLY in
                        1) KEEP_DATA=false; break ;;
                        2) KEEP_DATA=true; break ;;
                        3) UNINST_CANCELLED=true; break ;;
                        *) echo "❌ Invalid selection." ;;
                    esac
                done
            fi

            if [ "$UNINST_CANCELLED" == "true" ]; then
                continue # Re-displays the previous main action menu
            fi

            msg_uninstalling
            systemctl stop "$SERVICE_NAME" 2>/dev/null || true
            systemctl disable "$SERVICE_NAME" 2>/dev/null || true
            rm -f "$SERVICE_FILE"
            systemctl daemon-reload

            if [ "$KEEP_DATA" == "false" ]; then
                rm -f "$PYTHON_SCRIPT" "$HISTORY_FILE" "$BRIGHTNESS_FILE"
                if [ "$WIZ_LANG" == "FR" ]; then echo "🗑️ Script, service et fichiers de donnees (historique, luminosite) supprimes."
                else echo "🗑️ Script, service and data files (history, brightness) removed."
                fi
            else
                BACKUP_DIR="/root/proxmox-lcd-backup"
                mkdir -p "$BACKUP_DIR"
                [ -f "$PYTHON_SCRIPT" ] && cp "$PYTHON_SCRIPT" "$BACKUP_DIR/$SCRIPT_NAME.bak"
                [ -f "$HISTORY_FILE" ] && cp "$HISTORY_FILE" "$BACKUP_DIR/cluster_alerts_history.json.bak"
                [ -f "$BRIGHTNESS_FILE" ] && cp "$BRIGHTNESS_FILE" "$BACKUP_DIR/brightness_state.json.bak"
                rm -f "$PYTHON_SCRIPT"
                if [ "$WIZ_LANG" == "FR" ]; then echo "💾 Sauvegarde placee dans $BACKUP_DIR. Service et script principal supprimes."
                else echo "💾 Backup saved to $BACKUP_DIR. Service and main script removed."
                fi
            fi

            msg_uninstalled_done
            exit 0
        fi
    done
else
    ACTION_MODE="RECONFIG"
fi

# ==============================================================================
# 📦 PREREQUISITES & DOWNLOAD
# ==============================================================================
echo ""
msg_dir
mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR" || exit 1

msg_apt
apt update && apt install python3-serial python3-psutil smartmontools lm-sensors curl -y

msg_dl
curl -sSL "$URL_RAW/$SCRIPT_NAME" -o "$SCRIPT_NAME"

if [ ! -f "$SCRIPT_NAME" ] || [ ! -s "$SCRIPT_NAME" ]; then
    msg_dl_err
    exit 1
fi

if [ "$ACTION_MODE" == "KEEP" ]; then
    if [ "$WIZ_LANG" == "FR" ]; then echo "⚙️ Reapplication de votre configuration enregistree dans le nouveau script..."
    else echo "⚙️ Reapplying your saved configuration into the updated script..."
    fi
    SELECTED_LANG=${EXISTING_LANG:-FR}
    SELECTED_TEMP=${EXISTING_TEMP:-C}
    SELECTED_DATE=${EXISTING_DATE:-"%d/%m/%Y"}
    SELECTED_BRIGHTNESS=${EXISTING_DEFAULT_BRIGHT:-200}
    SELECTED_CLOCK_BRIGHTNESS=${EXISTING_CLOCK_BRIGHT:-80}
    SELECTED_SCHEDULE_MODE=${EXISTING_SCHEDULE_MODE:-DISABLED}
    SELECTED_NIGHT_BRIGHT=${EXISTING_NIGHT_BRIGHT:-25}
    SELECTED_FIXED_START=${EXISTING_FIXED_START:-"21:00"}
    SELECTED_FIXED_END=${EXISTING_FIXED_END:-"07:00"}
    SELECTED_SUMMER_START=${EXISTING_SUMMER_START:-"22:30"}
    SELECTED_SUMMER_END=${EXISTING_SUMMER_END:-"06:30"}
    SELECTED_WINTER_START=${EXISTING_WINTER_START:-"18:30"}
    SELECTED_WINTER_END=${EXISTING_WINTER_END:-"07:30"}
    SELECTED_PORT=${EXISTING_PORT:-"/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0"}
    SELECTED_CLUSTER=${EXISTING_CLUSTER:-True}
    INPUT_IP_02=${EXISTING_IP_02:-"192.168.1.51"}
    INPUT_NAME_02=${EXISTING_NAME_02:-"PVE-02"}
    INPUT_IP_03=${EXISTING_IP_03:-"192.168.1.52"}
    INPUT_NAME_03=${EXISTING_NAME_03:-"PVE-03"}
    SELECTED_RETENTION=${EXISTING_RETENTION:-30}
else
    echo "===================================================="
    if [ "$WIZ_LANG" == "FR" ]; then echo "🎯 ASSISTANT DE CONFIGURATION INTERACTIF"
    else echo "🎯 INTERACTIVE CONFIGURATION WIZARD"
    fi
    echo "===================================================="

    # 🌐 1. LANGUE AFFICHEUR
    if [ "$WIZ_LANG" == "FR" ]; then
        echo "🌐 Choix de la langue d'affichage sur l'ecran..."
        PS3="👉 Langue de l'ecran : "
        REPLY=""
        select LANG_CHOICE in "English (EN)" "French (FR)"; do
            case $REPLY in
                1) SELECTED_LANG="EN"; break ;;
                2) SELECTED_LANG="FR"; break ;;
                *) echo "❌ Selection invalide." ;;
            esac
        done
    else
        echo "🌐 Selecting LCD display language..."
        PS3="👉 Display language: "
        REPLY=""
        select LANG_CHOICE in "English (EN)" "French (FR)"; do
            case $REPLY in
                1) SELECTED_LANG="EN"; break ;;
                2) SELECTED_LANG="FR"; break ;;
                *) echo "❌ Invalid selection." ;;
            esac
        done
    fi
    echo ""

    # 🌡️ 1b. UNITE DE TEMPERATURE
    if [ "$WIZ_LANG" == "FR" ]; then
        echo "🌡️ Choix de l'unite de temperature..."
        PS3="👉 Unite : "
        REPLY=""
        select TEMP_CHOICE in "Celsius (°C)" "Fahrenheit (°F)"; do
            case $REPLY in
                1) SELECTED_TEMP="C"; break ;;
                2) SELECTED_TEMP="F"; break ;;
                *) echo "❌ Selection invalide." ;;
            esac
        done
    else
        echo "🌡️ Selecting temperature unit..."
        PS3="👉 Unit: "
        REPLY=""
        select TEMP_CHOICE in "Celsius (°C)" "Fahrenheit (°F)"; do
            case $REPLY in
                1) SELECTED_TEMP="C"; break ;;
                2) SELECTED_TEMP="F"; break ;;
                *) echo "❌ Invalid selection." ;;
            esac
        done
    fi
    echo ""

    # 📅 1c. FORMAT DE DATE
    if [ "$WIZ_LANG" == "FR" ]; then
        echo "📅 Format de date pour l'horloge..."
        PS3="👉 Format : "
        REPLY=""
        select DATE_CHOICE in "Europeen Long (JJ/MM/AAAA)" "Americain Long (MM/JJ/AAAA)"; do
            case $REPLY in
                1) SELECTED_DATE="%d/%m/%Y"; break ;;
                2) SELECTED_DATE="%m/%d/%Y"; break ;;
                *) echo "❌ Selection invalide." ;;
            esac
        done
    else
        echo "📅 Standby clock date format..."
        PS3="👉 Format: "
        REPLY=""
        select DATE_CHOICE in "European Long (DD/MM/YYYY)" "American Long (MM/DD/YYYY)"; do
            case $REPLY in
                1) SELECTED_DATE="%d/%m/%Y"; break ;;
                2) SELECTED_DATE="%m/%d/%Y"; break ;;
                *) echo "❌ Invalid selection." ;;
            esac
        done
    fi
    echo ""

    # 💡 1d. LUMINOSITÉ PAR DÉFAUT
    if [ "$WIZ_LANG" == "FR" ]; then
        echo "💡 Configuration des niveaux de luminosite..."
        read -p "📝 Luminosite active par defaut (0-255) [${EXISTING_DEFAULT_BRIGHT:-200}]: " INPUT_BRIGHTNESS
        SELECTED_BRIGHTNESS=${INPUT_BRIGHTNESS:-${EXISTING_DEFAULT_BRIGHT:-200}}
        read -p "📝 Luminosite horloge jour par defaut (0-255) [${EXISTING_CLOCK_BRIGHT:-80}]: " INPUT_CLOCK_BRIGHTNESS
        SELECTED_CLOCK_BRIGHTNESS=${INPUT_CLOCK_BRIGHTNESS:-${EXISTING_CLOCK_BRIGHT:-80}}
    else
        echo "💡 Brightness levels configuration..."
        read -p "📝 Default active brightness (0-255) [${EXISTING_DEFAULT_BRIGHT:-200}]: " INPUT_BRIGHTNESS
        SELECTED_BRIGHTNESS=${INPUT_BRIGHTNESS:-${EXISTING_DEFAULT_BRIGHT:-200}}
        read -p "📝 Daytime standby clock brightness (0-255) [${EXISTING_CLOCK_BRIGHT:-80}]: " INPUT_CLOCK_BRIGHTNESS
        SELECTED_CLOCK_BRIGHTNESS=${INPUT_CLOCK_BRIGHTNESS:-${EXISTING_CLOCK_BRIGHT:-80}}
    fi
    echo ""

    # 🌙 1e. VARIATION HORAIRE DE L'HORLOGE
    if [ "$WIZ_LANG" == "FR" ]; then
        echo "🌙 Variation horaire de l'horloge de veille..."
        PS3="👉 Mode de diminution horaire nocturne : "
        REPLY=""
        select SCHEDULE_CHOICE in "Desactive (Luminosite veille fixe)" "Automatique Profils Ete / Hiver (CEST/CET Europe)" "Heures fixes quotidien"; do
            case $REPLY in
                1) SELECTED_SCHEDULE_MODE="DISABLED"; break ;;
                2) 
                    SELECTED_SCHEDULE_MODE="SEASONAL"
                    read -p "📝 Luminosite horloge nocturne (0-255) [${EXISTING_NIGHT_BRIGHT:-25}]: " INPUT_NIGHT_BRIGHT
                    SELECTED_NIGHT_BRIGHT=${INPUT_NIGHT_BRIGHT:-${EXISTING_NIGHT_BRIGHT:-25}}
                    read -p "📝 Plage Ete - Debut nuit [${EXISTING_SUMMER_START:-22:30}]: " S_START
                    SELECTED_SUMMER_START=${S_START:-${EXISTING_SUMMER_START:-22:30}}
                    read -p "📝 Plage Ete - Fin nuit [${EXISTING_SUMMER_END:-06:30}]: " S_END
                    SELECTED_SUMMER_END=${S_END:-${EXISTING_SUMMER_END:-06:30}}
                    read -p "📝 Plage Hiver - Debut nuit [${EXISTING_WINTER_START:-18:30}]: " W_START
                    SELECTED_WINTER_START=${W_START:-${EXISTING_WINTER_START:-18:30}}
                    read -p "📝 Plage Hiver - Fin nuit [${EXISTING_WINTER_END:-07:30}]: " W_END
                    SELECTED_WINTER_END=${W_END:-${EXISTING_WINTER_END:-07:30}}
                    break 
                    ;;
                3) 
                    SELECTED_SCHEDULE_MODE="FIXED"
                    read -p "📝 Luminosite horloge nocturne (0-255) [${EXISTING_NIGHT_BRIGHT:-25}]: " INPUT_NIGHT_BRIGHT
                    SELECTED_NIGHT_BRIGHT=${INPUT_NIGHT_BRIGHT:-${EXISTING_NIGHT_BRIGHT:-25}}
                    read -p "📝 Debut nuit quotidien [${EXISTING_FIXED_START:-21:00}]: " F_START
                    SELECTED_FIXED_START=${F_START:-${EXISTING_FIXED_START:-21:00}}
                    read -p "📝 Fin nuit quotidien [${EXISTING_FIXED_END:-07:00}]: " F_END
                    SELECTED_FIXED_END=${F_END:-${EXISTING_FIXED_END:-07:00}}
                    break 
                    ;;
                *) echo "❌ Selection invalide." ;;
            esac
        done
    else
        echo "🌙 Standby clock time-based dimming..."
        PS3="👉 Night dimming mode: "
        REPLY=""
        select SCHEDULE_CHOICE in "Disabled (Fixed clock brightness)" "Automatic Summer / Winter Profiles (Europe)" "Fixed daily schedule"; do
            case $REPLY in
                1) SELECTED_SCHEDULE_MODE="DISABLED"; break ;;
                2) 
                    SELECTED_SCHEDULE_MODE="SEASONAL"
                    read -p "📝 Night clock brightness (0-255) [${EXISTING_NIGHT_BRIGHT:-25}]: " INPUT_NIGHT_BRIGHT
                    SELECTED_NIGHT_BRIGHT=${INPUT_NIGHT_BRIGHT:-${EXISTING_NIGHT_BRIGHT:-25}}
                    read -p "📝 Summer night start [${EXISTING_SUMMER_START:-22:30}]: " S_START
                    SELECTED_SUMMER_START=${S_START:-${EXISTING_SUMMER_START:-22:30}}
                    read -p "📝 Summer morning end [${EXISTING_SUMMER_END:-06:30}]: " S_END
                    SELECTED_SUMMER_END=${S_END:-${EXISTING_SUMMER_END:-06:30}}
                    read -p "📝 Winter night start [${EXISTING_WINTER_START:-18:30}]: " W_START
                    SELECTED_WINTER_START=${W_START:-${EXISTING_WINTER_START:-18:30}}
                    read -p "📝 Winter morning end [${EXISTING_WINTER_END:-07:30}]: " W_END
                    SELECTED_WINTER_END=${W_END:-${EXISTING_WINTER_END:-07:30}}
                    break 
                    ;;
                3) 
                    SELECTED_SCHEDULE_MODE="FIXED"
                    read -p "📝 Night clock brightness (0-255) [${EXISTING_NIGHT_BRIGHT:-25}]: " INPUT_NIGHT_BRIGHT
                    SELECTED_NIGHT_BRIGHT=${INPUT_NIGHT_BRIGHT:-${EXISTING_NIGHT_BRIGHT:-25}}
                    read -p "📝 Daily night start [${EXISTING_FIXED_START:-21:00}]: " F_START
                    SELECTED_FIXED_START=${F_START:-${EXISTING_FIXED_START:-21:00}}
                    read -p "📝 Daily morning end [${EXISTING_FIXED_END:-07:00}]: " F_END
                    SELECTED_FIXED_END=${F_END:-${EXISTING_FIXED_END:-07:00}}
                    break 
                    ;;
                *) echo "❌ Invalid selection." ;;
            esac
        done
    fi
    echo ""

    # 🔌 2. DÉTECTION DU PORT SÉRIE
    if [ "$WIZ_LANG" == "FR" ]; then echo "🔍 Detection des ecrans Matrix Orbital..."
    else echo "🔍 Detecting Matrix Orbital screens..."
    fi
    while true; do
        SERIAL_DEVICES=(/dev/serial/by-id/*)
        if [ ! -e "${SERIAL_DEVICES[0]}" ]; then
            if [ "$WIZ_LANG" == "FR" ]; then
                echo "⚠️ Aucun peripherique serie trouve dans /dev/serial/by-id/."
                PS3="👉 Action : "
                REPLY=""
                select OPT in "Relancer la detection" "Conserver precedent / par defaut"; do
                    case $REPLY in
                        1) break ;;
                        2) SELECTED_PORT=${EXISTING_PORT:-"/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0"}; break 2 ;;
                        *) echo "❌ Selection invalide." ;;
                    esac
                done
            else
                echo "⚠️ No serial devices found in /dev/serial/by-id/."
                PS3="👉 Action: "
                REPLY=""
                select OPT in "Retry detection" "Keep previous / default"; do
                    case $REPLY in
                        1) break ;;
                        2) SELECTED_PORT=${EXISTING_PORT:-"/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0"}; break 2 ;;
                        *) echo "❌ Invalid selection." ;;
                    esac
                done
            fi
        else
            if [ "$WIZ_LANG" == "FR" ]; then
                PS3="👉 Selectionnez votre ecran : "
                REPLY=""
                select DEVICE in "${SERIAL_DEVICES[@]}" "Conserver precedent ($EXISTING_PORT)"; do
                    if [ "$DEVICE" == "Conserver precedent ($EXISTING_PORT)" ]; then
                        SELECTED_PORT=${EXISTING_PORT:-"/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0"}; break 2
                    elif [ -n "$DEVICE" ]; then
                        SELECTED_PORT="$DEVICE"; break 2
                    else echo "❌ Selection invalide."
                    fi
                done
            else
                PS3="👉 Select your display: "
                REPLY=""
                select DEVICE in "${SERIAL_DEVICES[@]}" "Keep previous ($EXISTING_PORT)"; do
                    if [ "$DEVICE" == "Keep previous ($EXISTING_PORT)" ]; then
                        SELECTED_PORT=${EXISTING_PORT:-"/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0"}; break 2
                    elif [ -n "$DEVICE" ]; then
                        SELECTED_PORT="$DEVICE"; break 2
                    else echo "❌ Invalid selection."
                    fi
                done
            fi
        fi
    done
    echo ""

    # 🌐 3. CONFIGURATION CLUSTER
    if [ "$WIZ_LANG" == "FR" ]; then
        echo "🖥️ Monitoring Cluster Proxmox..."
        PS3="👉 Activer le suivi des noeuds du cluster ? "
        REPLY=""
        select CLUSTER_CHOICE in "Oui" "Non"; do
            case $REPLY in
                1) 
                    SELECTED_CLUSTER="True"
                    read -p "📝 IP PVE-02 [${EXISTING_IP_02:-192.168.1.51}]: " INPUT_IP_02
                    INPUT_IP_02=${INPUT_IP_02:-${EXISTING_IP_02:-192.168.1.51}}
                    read -p "📝 Nom PVE-02 [${EXISTING_NAME_02:-PVE-02}]: " INPUT_NAME_02
                    INPUT_NAME_02=${INPUT_NAME_02:-${EXISTING_NAME_02:-PVE-02}}
                    read -p "📝 IP PVE-03 [${EXISTING_IP_03:-192.168.1.52}]: " INPUT_IP_03
                    INPUT_IP_03=${INPUT_IP_03:-${EXISTING_IP_03:-192.168.1.52}}
                    read -p "📝 Nom PVE-03 [${EXISTING_NAME_03:-PVE-03}]: " INPUT_NAME_03
                    INPUT_NAME_03=${INPUT_NAME_03:-${EXISTING_NAME_03:-PVE-03}}
                    read -p "📝 Retention historique alertes (jours) [${EXISTING_RETENTION:-30}]: " INPUT_RETENTION
                    SELECTED_RETENTION=${INPUT_RETENTION:-${EXISTING_RETENTION:-30}}
                    break 
                    ;;
                2) SELECTED_CLUSTER="False"; break ;;
                *) echo "❌ Selection invalide." ;;
            esac
        done
    else
        echo "🖥️ Proxmox Cluster monitoring..."
        PS3="👉 Enable cluster node monitoring? "
        REPLY=""
        select CLUSTER_CHOICE in "Yes" "No"; do
            case $REPLY in
                1) 
                    SELECTED_CLUSTER="True"
                    read -p "📝 PVE-02 IP [${EXISTING_IP_02:-192.168.1.51}]: " INPUT_IP_02
                    INPUT_IP_02=${INPUT_IP_02:-${EXISTING_IP_02:-192.168.1.51}}
                    read -p "📝 PVE-02 name [${EXISTING_NAME_02:-PVE-02}]: " INPUT_NAME_02
                    INPUT_NAME_02=${INPUT_NAME_02:-${EXISTING_NAME_02:-PVE-02}}
                    read -p "📝 PVE-03 IP [${EXISTING_IP_03:-192.168.1.52}]: " INPUT_IP_03
                    INPUT_IP_03=${INPUT_IP_03:-${EXISTING_IP_03:-192.168.1.52}}
                    read -p "📝 PVE-03 name [${EXISTING_NAME_03:-PVE-03}]: " INPUT_NAME_03
                    INPUT_NAME_03=${INPUT_NAME_03:-${EXISTING_NAME_03:-PVE-03}}
                    read -p "📝 Alert history retention (days) [${EXISTING_RETENTION:-30}]: " INPUT_RETENTION
                    SELECTED_RETENTION=${INPUT_RETENTION:-${EXISTING_RETENTION:-30}}
                    break 
                    ;;
                2) SELECTED_CLUSTER="False"; break ;;
                *) echo "❌ Invalid selection." ;;
            esac
        done
    fi
    echo ""
fi

# ==============================================================================
# ⚙️ INJECT CONFIGURATION INTO PYTHON SCRIPT
# ==============================================================================
if [ "$WIZ_LANG" == "FR" ]; then echo "⚙️ Application des reglages dans $SCRIPT_NAME..."
else echo "⚙️ Applying configuration settings to $SCRIPT_NAME..."
fi

sed -i "s|^LANGUAGE\s*=.*|LANGUAGE = \"$SELECTED_LANG\"|" "$SCRIPT_NAME"
sed -i "s|^TEMPERATURE_UNIT\s*=.*|TEMPERATURE_UNIT = \"$SELECTED_TEMP\"|" "$SCRIPT_NAME"
sed -i "s|^DATE_FORMAT\s*=.*|DATE_FORMAT = \"$SELECTED_DATE\"|" "$SCRIPT_NAME"
sed -i "s|^DEFAULT_BRIGHTNESS\s*=.*|DEFAULT_BRIGHTNESS     = $SELECTED_BRIGHTNESS|" "$SCRIPT_NAME"
sed -i "s|^CLOCK_BRIGHTNESS\s*=.*|CLOCK_BRIGHTNESS       = $SELECTED_CLOCK_BRIGHTNESS|" "$SCRIPT_NAME"
sed -i "s|^SCHEDULE_MODE\s*=.*|SCHEDULE_MODE          = \"$SELECTED_SCHEDULE_MODE\"|" "$SCRIPT_NAME"
sed -i "s|^NIGHT_BRIGHTNESS\s*=.*|NIGHT_BRIGHTNESS       = ${SELECTED_NIGHT_BRIGHT:-25}|" "$SCRIPT_NAME"

if [ "$SELECTED_SCHEDULE_MODE" == "FIXED" ]; then
    sed -i "s|^FIXED_NIGHT_START\s*=.*|FIXED_NIGHT_START      = \"$SELECTED_FIXED_START\"|" "$SCRIPT_NAME"
    sed -i "s|^FIXED_NIGHT_END\s*=.*|FIXED_NIGHT_END        = \"$SELECTED_FIXED_END\"|" "$SCRIPT_NAME"
elif [ "$SELECTED_SCHEDULE_MODE" == "SEASONAL" ]; then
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

# ==============================================================================
# ⚙️ SYSTEMD SERVICE SETUP
# ==============================================================================
cat <<EOF > "$SERVICE_FILE"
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
systemctl enable "$SERVICE_NAME"
systemctl restart "$SERVICE_NAME"

echo ""
if [ "$WIZ_LANG" == "FR" ]; then echo "✅ Installation / mise a jour terminee !"
else echo "✅ Installation / update complete!"
fi
systemctl status "$SERVICE_NAME"
