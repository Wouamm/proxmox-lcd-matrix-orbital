# Proxmox LCD Matrix Orbital Display 🚀

An interactive system monitoring script for **Proxmox VE** designed to output real-time hardware status to a physical **Matrix Orbital MX2 USB** LCD screen. 

This project features a fully automated, bilingual installation wizard (`EN` / `FR`) that configures system dependencies, display language, night schedule dimming profiles, and optional cluster monitoring node environments.

---

## 🕹️ Screen Button Controls

![Button Layout](Images/front_panel.webp)

| Button | Action |
| :--- | :--- |
| **Left / Right** | Next screen / menu item |
| **Up / Down** | Adjust backlight brightness |
| **Enter** | Enter menu / select item |
| **F1** | Return to main menu |
| **F2** | Force standby clock screen |

---

## ✨ Features

* 📊 **Real-time Metrics:** Displays CPU usage, RAM utilization, system temperatures, and storage health (SMART).
* 🌐 **Bilingual Support:** Choice of wizard language (`EN` / `FR`) at startup, and display layout language (`EN` / `FR`).
* 🌙 **Automated Night Dimming:** Time-based standby clock dimming supporting fixed daily hours or automatic European Summer/Winter (`CEST`/`CET`) profiles.
* 📜 **Alert History Tracking:** Tracks and displays node offline/online events for 30 days, accessible directly from the main menu.
* 📺 **LCD-Optimized Text Scrolling:** Smooth scrolling pace adapted to liquid-crystal display response times.
* 🖥️ **Cluster Awareness:** Dedicated status monitoring screens for cluster nodes (e.g., PVE-02, PVE-03).
* 🔌 **Hardware Resilience:** Leverages persistent device paths (`/dev/serial/by-id/*`) to secure a stable serial connection.
* ⚙️ **Systemd Daemon:** Runs natively as a lightweight, background daemon managed by `systemd`.
* 🗑️ **Built-in Uninstaller:** Integrated uninstallation workflow with option to save configuration and alert history backups.

---

## 🗺️ Menu Structure

```text
[Button: Left / Right / Enter] 🔄
MAIN MENU (Hostname / Time / Date)
├── 📶 1. NETWORK (Interface IP / Rx-Tx Flow rate) 
├── ⚙️ 2. CPU (Model / Load % / Temperature)
├── 🧠 3. RAM (Used % / Free MB / Swap %)
├── 🖥️ 4. VM & LXC (Running VMs & LXCs count)
├── 🧮 5. STORAGE (ZFS / Local storage usage %)
├── 🏥 6. SMART HEALTH (SMART status, life wearout & temp for drives)
├── 🖥️ 7. CLUSTER (Optional node status: PVE-02, PVE-03)
└── 📜 8. HISTORY (30-day offline/online alert log)
```

---

## 🚀 Quick Automated Installation & Management

To deploy, reconfigure, or uninstall the script on a Proxmox node, execute the following command in your terminal:

> ⚠️ **Important:** Do NOT pipe directly to bash (`curl | bash`), as the installer requires a TTY terminal allocation to process interactive inputs.

```bash
sudo bash <(curl -sSL https://raw.githubusercontent.com/Wouamm/proxmox-lcd-matrix-orbital/main/install.sh)
```

### 🎯 Interactive Wizard Capabilities:
1. **Wizard Language Choice:** Select **English** or **French** right at startup.
2. **Smart Upgrade & Reconfiguration:** Detects previous installations, displaying saved parameters (brightness, schedules, cluster IPs) and offers:
   * *Keep existing configuration* (updates script code only).
   * *Reconfigure partially / completely*.
   * *Uninstall service & script* (with option to wipe data or save a backup to `/root/proxmox-lcd-backup/`).
3. **Prerequisite & Hardware Detection:** Automates `APT` dependencies installation and `/dev/serial/by-id/` device discovery.
4. **Service Management:** Automatically handles creation, update, and reloading of `/etc/systemd/system/proxmox-lcd.service`.

---

## 🛠️ Manual Adjustments

If you ever need to manually tweak variables (such as cluster target IPs, brightness levels, or disk filters) without running the wizard, edit the script directly:

```bash
sudo nano /root/scripts/proxmox-lcd-matrix-orbital.py
```

Then restart the service to apply changes:
```bash
sudo systemctl restart proxmox-lcd.service
```

---

## 🔍 Project Transparency & Disclaimer

* **AI Collaboration:** This code and its automated installer were built together in tandem with **Gemini AI**.
* **Physical Testing:** Every feature, schedule calculation, and menu interaction has been **tested on physical hardware**.
* **Developer Status:** I am **not a professional developer**. This project was created out of passion for home-lab automation.
* **Compatibility Warning:** Designed specifically for **Matrix Orbital MX2 USB** series displays. Compatibility with other models from Matrix Orbital is not guaranteed.

============================================================================

# Affichage Proxmox LCD Matrix Orbital 🚀

Un script de surveillance système interactif pour **Proxmox VE**, conçu pour envoyer l'état du matériel en temps réel sur un **écran LCD physique Matrix Orbital MX2 USB**.

Ce projet intègre un assistant d'installation automatisé et bilingue (`EN` / `FR`) permettant de configurer les dépendances matérielles, la langue d'affichage, la variation horaire de la veille nocturne et le suivi d'un cluster.

---

## 🕹️ Fonctions des touches

![Button Layout](Images/front_panel.webp)

| Touches | Action |
| :--- | :--- |
| **Gauche / Droite** | Écran suivant / Élément de menu |
| **Haut / Bas** | Réglage de la luminosité |
| **Entrer** | Entrer dans le menu / Valider |
| **F1** | Retour au menu principal |
| **F2** | Forcer l'affichage de l'horloge de veille |

---

## ✨ Fonctionnalités

* 📊 **Métriques en temps réel :** Charge CPU, utilisation RAM, températures système et santé SMART des disques.
* 🌐 **Assistant et Affichage Bilingues :** Choix de la langue de l'assistant (`EN` / `FR`) dès le lancement et de l'écran LCD (`EN` / `FR`).
* 🌙 **Atténuation Nocturne Automatique :** Diminution automatique de la luminosité de l'horloge selon des plages horaires fixes ou automatiques (profils Été/Hiver Europe `CEST`/`CET`).
* 📜 **Historique des Alertes :** Enregistrement et consultation des événements d'interruption/réseau des nœuds sur 30 jours, accessible depuis la racine du menu.
* 📺 **Défilement Lisible sur Cristaux Liquides :** Vitesse de défilement des lignes longues optimisée pour éviter le flou de rémanence du LCD.
* 🖥️ **Surveillance de Cluster :** Suivi de l'état en ligne/hors ligne des nœuds distants (ex: PVE-02, PVE-03).
* 🔌 **Stabilité Matérielle :** Connexion série sécurisée via les liens uniques `/dev/serial/by-id/*`.
* ⚙️ **Intégration Systemd :** Fonctionnement continu en arrière-plan géré par un service `systemd` léger.
* 🗑️ **Désinstalleur Intégré :** Menu de désinstallation propre proposant au choix la suppression complète ou la sauvegarde automatique de la configuration dans `/root/proxmox-lcd-backup/`.

---

## 🗺️ Arborescence des Menus

```text
[Touche : Gauche / Droite / Entrer] 🔄
MENU PRINCIPAL (Nom d'hôte / Heure / Date)
├── 📶 1. RESEAU (Nom d'interface / IP / Débit Rx-Tx) 
├── ⚙️ 2. CPU (Modèle / Charge % / Température)
├── 🧠 3. RAM (Utilisé % / Libre Mo / Swap %)
├── 🖥️ 4. VM & LXC (Nombre de VM et LXC actifs)
├── 🧮 5. VOLUMETRIE (Stockages ZFS / Réseau / Local et usage %)
├── 🏥 6. SANTE SMART (Statut SMART, usure et température des disques)
├── 🖥️ 7. CLUSTER (Statut des nœuds PVE-02, PVE-03)
└── 📜 8. HISTORIQUE (Journal des alertes de réseau/cluster sur 30 jours)
```

---

## 🚀 Installation & Gestion Automatique

Pour installer, reconfigurer ou désinstaller le script sur un nœud Proxmox, lancez cette commande dans votre terminal :

> ⚠️ **Important :** Ne redirigez pas le flux directement vers bash (`curl | bash`), car l'installateur requiert un terminal (TTY) pour capturer vos choix interactifs.

```bash
sudo bash <(curl -sSL https://raw.githubusercontent.com/Wouamm/proxmox-lcd-matrix-orbital/main/install.sh)
```

### 🎯 Fonctionnalités de l'assistant :
1. **Choix de la langue de l'assistant :** Français ou Anglais dès le démarrage.
2. **Détection d'installation existante :** Affiche la configuration enregistrée (niveaux de luminosité, horaires nocturnes, nœuds cluster) et propose :
   * *Conserver la configuration existante* (mise à jour du script uniquement).
   * *Reconfigurer partiellement ou totalement*.
   * *Désinstaller le service et le script* (avec choix de suppression complète ou sauvegarde préalable dans `/root/proxmox-lcd-backup/`).
3. **Prérequis & Détection USB :** Télécharge les paquets `APT` et scanne `/dev/serial/by-id/`.
4. **Gestion du Service :** Crée et active le service `/etc/systemd/system/proxmox-lcd.service`.

---

## 🛠️ Ajustements Manuels

Pour modifier manuellement des paramètres sans repasser par l'assistant :

```bash
sudo nano /root/scripts/proxmox-lcd-matrix-orbital.py
```

Puis redémarrez le service :
```bash
sudo systemctl restart proxmox-lcd.service
```

---

## 🔍 Transparence du projet & Avertissement

* **Collaboration IA :** Ce projet a été développé en collaboration avec l'**IA Gemini**.
* **Tests Physiques :** Toutes les fonctionnalités et interactions ont été **testées sur du matériel réel**.
* **Profil de l'auteur :** Développeur passionné de home-lab (non professionnel).
* **Compatibilité :** Conçu spécifiquement pour la série **Matrix Orbital MX2 USB**. La compatibilité avec d'autres modèles n'est pas garantie.
