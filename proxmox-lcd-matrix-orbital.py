import time
import serial
import psutil
import subprocess
import socket
import json
import os
import threading
from datetime import datetime

# ==============================================================================
# ✨ CONFIGURATION SECTION - ADAPT THESE VALUES TO YOUR SETUP
# ==============================================================================

# 🌐 1. LANGUAGE CONFIGURATION ("EN" or "FR")
LANGUAGE = "FR"

# 🌡️ 1b. TEMPERATURE UNIT CONFIGURATION ("C" for Celsius, "F" for Fahrenheit)
TEMPERATURE_UNIT = "C"

# 📅 1c. DATE FORMAT CONFIGURATION
DATE_FORMAT = "%d/%m/%Y"

# 🔌 2. HARDWARE CONFIGURATION (LCD SCREEN)
SERIAL_PORT       = '/dev/serial/by-id/usb-MO_MX2_MX3_MX6_xxxxx-if00-port0'
BAUDRATE          = 19200
TIMEOUT_BACKLIGHT = 40.0  # Time in seconds before switching to the standby clock

# 💡 2b. BRIGHTNESS & SCHEDULE CONFIGURATION
DEFAULT_BRIGHTNESS     = 200    # Active screen brightness (0 to 255)
CLOCK_BRIGHTNESS       = 80     # Daytime standby/clock brightness (0 to 255)
NIGHT_BRIGHTNESS       = 25     # Dimmed standby/clock brightness during night hours (0 to 255)

# 🌙 SCHEDULED DIMMING MODE FOR STANDBY CLOCK:
# "DISABLED" -> Standby clock uses CLOCK_BRIGHTNESS continuously
# "SEASONAL" -> Standby clock dims based on Summer/Winter profiles (Europe DST)
# "FIXED"    -> Standby clock dims based on FIXED_NIGHT_START and FIXED_NIGHT_END
SCHEDULE_MODE          = "DISABLED"

# Fixed schedule hours (Used if SCHEDULE_MODE = "FIXED")
FIXED_NIGHT_START      = "21:00"
FIXED_NIGHT_END        = "07:00"

# Seasonal profiles for Standby Clock (Used if SCHEDULE_MODE = "SEASONAL")
SUMMER_NIGHT_START     = "22:30"
SUMMER_NIGHT_END       = "06:30"

WINTER_NIGHT_START     = "18:30"
WINTER_NIGHT_END       = "07:30"

# 🚫 3. DISK FILTERS (SMART HEALTH)
DISK_IGNORE_PREFIXES = ('zram', 'zd', 'loop', 'dm-')

# 🌐 4. PROXMOX CLUSTER CONFIGURATION & ALERT HISTORY
ENABLE_CLUSTER_MENU    = True  

IP_PVE_02   = "192.168.1.51"      
IP_PVE_03   = "192.168.1.52"      
NAME_PVE_02 = "PVE-02"        
NAME_PVE_03 = "PVE-03"        

ALERT_RETENTION_DAYS   = 30
HISTORY_FILE           = "/root/scripts/cluster_alerts_history.json"
BRIGHTNESS_STATE_FILE  = "/root/scripts/brightness_state.json"

# ==============================================================================
# ⛔ END OF CONFIGURATION - DO NOT MODIFY THE CODE BELOW
# ==============================================================================

KEYS = {b'K': 'UP', b'L': 'DOWN', b'R': 'LEFT', b'F': 'RIGHT', b'J': 'ENTER', b'Q': 'F1', b'P': 'F2'}

CMD_CLEAR = b'\xFE\x58'
CMD_HOME = b'\xFE\x48'
CMD_BACKLIGHT_ON = b'\xFE\x42\x00'

# --- TRANSLATION DICTIONARY ---
TRANSLATIONS = {
    "FR": {
        "calc": "Calcul...",
        "err_api": "Erreur PVE API",
        "err_store": "Erreur API Stockage",
        "disabled": "DESACTIVE",
        "online": "En ligne",
        "offline": "Hors ligne",
        "unknown": "INCONNU",
        "alert": "ALERTE",
        "unknown_cpu": "CPU Inconnu",
        "life": "Vie",
        "main_menu": "MENU PRINCIPAL",
        "menu_net": "1. RESEAU",
        "menu_cpu": "2. CPU",
        "menu_ram": "3. RAM",
        "menu_vm": "4. VM & LXC",
        "menu_store": "5. VOLUMETRIE",
        "menu_smart": "6. SANTE SMART",
        "menu_cluster": "7. CLUSTER",
        "host": "Hote",
        "load": "Chg",
        "used": "Utilisation",
        "free": "Libre",
        "back": "<- RETOUR",
        "cluster_alert_title": "!! ALERTE CLUSTER !!",
        "no_alerts": "Aucune alerte 30j",
        "menu_history": "8. HISTORIQUE"
    },
    "EN": {
        "calc": "Calculating...",
        "err_api": "PVE API Error",
        "err_store": "Storage API Error",
        "disabled": "DISABLED",
        "online": "Online",
        "offline": "Offline",
        "unknown": "UNKNOWN",
        "alert": "ALERT",
        "unknown_cpu": "Unknown CPU",
        "life": "Life",
        "main_menu": "MAIN MENU",
        "menu_net": "1. NETWORK",
        "menu_cpu": "2. CPU",
        "menu_ram": "3. RAM",
        "menu_vm": "4. VM & LXC",
        "menu_store": "5. STORAGE",
        "menu_smart": "6. SMART HEALTH",
        "menu_cluster": "7. CLUSTER",
        "host": "Host",
        "load": "Load",
        "used": "Used",
        "free": "Free",
        "back": "<- BACK",
        "cluster_alert_title": "!! CLUSTER ALERT !!",
        "no_alerts": "No alerts (30d)",
        "menu_history": "8. HISTORY"
    }
}

TXT = TRANSLATIONS.get(LANGUAGE, TRANSLATIONS["EN"])

# --- CACHE & GLOBAL STATE SYSTEM ---
cache = {
    "vms": (TXT["calc"], TXT["calc"]),
    "storage_vols": [],
    "storage_smart": [],  
    "pve02": TXT["calc"],
    "pve03": TXT["calc"],
    "net_interfaces": [],
    "cpu_percent": 0.0
}

previous_cluster_status = {}
alert_history = []
active_offline_nodes = []
alert_dismissed = False
history_lock = threading.Lock()

def load_alert_history():
    global alert_history
    if os.path.exists(HISTORY_FILE):
        try:
            with open(HISTORY_FILE, "r") as f:
                alert_history = json.load(f)
            clean_expired_alerts()
        except Exception:
            alert_history = []

def save_alert_history():
    try:
        os.makedirs(os.path.dirname(HISTORY_FILE), exist_ok=True)
        with open(HISTORY_FILE, "w") as f:
            json.dump(alert_history, f, indent=2)
    except Exception:
        pass

def clean_expired_alerts():
    global alert_history
    now_ts = time.time()
    cutoff = now_ts - (ALERT_RETENTION_DAYS * 86400)
    with history_lock:
        alert_history = [evt for evt in alert_history if evt.get("timestamp", 0) >= cutoff]

def record_cluster_event(node_name, node_ip, status_str):
    clean_expired_alerts()
    now_dt = datetime.now()
    evt = {
        "timestamp": time.time(),
        "date_str": now_dt.strftime("%d/%m %H:%M"),
        "node": node_name,
        "ip": node_ip,
        "status": status_str
    }
    with history_lock:
        alert_history.insert(0, evt)
    save_alert_history()

def is_dst(dt=None):
    if dt is None: dt = datetime.now()
    year = dt.year
    dst_start = datetime(year, 3, 31)
    dst_start = dst_start - datetime.resolution * ((dst_start.weekday() + 1) % 7)
    dst_start = dst_start.replace(hour=2, minute=0, second=0)
    
    dst_end = datetime(year, 10, 31)
    dst_end = dst_end - datetime.resolution * ((dst_end.weekday() + 1) % 7)
    dst_end = dst_end.replace(hour=3, minute=0, second=0)
    return dst_start <= dt < dst_end

def is_night_time():
    if SCHEDULE_MODE == "DISABLED": return False
    now_dt = datetime.now()
    now_str = now_dt.strftime("%H:%M")
    
    if SCHEDULE_MODE == "FIXED":
        start_str, end_str = FIXED_NIGHT_START, FIXED_NIGHT_END
    elif SCHEDULE_MODE == "SEASONAL":
        if is_dst(now_dt):
            start_str, end_str = SUMMER_NIGHT_START, SUMMER_NIGHT_END
        else:
            start_str, end_str = WINTER_NIGHT_START, WINTER_NIGHT_END
    else: return False

    if start_str <= end_str: return start_str <= now_str < end_str
    else: return now_str >= start_str or now_str < end_str

def load_brightness_state():
    defaults = {
        "active": int(DEFAULT_BRIGHTNESS),
        "clock_day": int(CLOCK_BRIGHTNESS),
        "clock_night": int(NIGHT_BRIGHTNESS),
    }
    if not os.path.exists(BRIGHTNESS_STATE_FILE):
        return defaults
    try:
        with open(BRIGHTNESS_STATE_FILE, "r") as f:
            data = json.load(f)
        if not isinstance(data, dict):
            return defaults
        active_val = int(data.get("active", defaults["active"]))
        day_val = int(data.get("clock_day", defaults["clock_day"]))
        night_val = int(data.get("clock_night", defaults["clock_night"]))
        return {
            "active": max(10, min(255, active_val)),
            "clock_day": max(1, min(255, day_val)),
            "clock_night": max(1, min(255, night_val)),
        }
    except Exception:
        return defaults

def save_brightness_state(active_val, day_val, night_val):
    try:
        parent = os.path.dirname(BRIGHTNESS_STATE_FILE)
        if parent:
            os.makedirs(parent, exist_ok=True)
        payload = {
            "active": int(max(10, min(255, active_val))),
            "clock_day": int(max(1, min(255, day_val))),
            "clock_night": int(max(1, min(255, night_val))),
        }
        tmp_path = f"{BRIGHTNESS_STATE_FILE}.tmp"
        with open(tmp_path, "w") as f:
            json.dump(payload, f, indent=2)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_path, BRIGHTNESS_STATE_FILE)
    except Exception:
        pass

def get_target_clock_brightness():
    return NIGHT_BRIGHTNESS if is_night_time() else CLOCK_BRIGHTNESS

def c_to_f(celsius_val):
    try: return int((float(celsius_val) * 9/5) + 32)
    except: return celsius_val

def format_temp(celsius_numeric_val):
    return f"{c_to_f(celsius_numeric_val)} F" if TEMPERATURE_UNIT == "F" else f"{int(celsius_numeric_val)} C"

def get_disks_smart():
    disks_status = []
    try:
        res = subprocess.check_output("lsblk -dno NAME,TYPE", shell=True, text=True)
        for line in res.strip().split('\n'):
            parts = line.split()
            if len(parts) >= 2 and parts[1] in ['disk', 'nvme']:
                disk_name = parts[0]
                if disk_name.startswith(DISK_IGNORE_PREFIXES): continue
                    
                health, wearout, model, serial_num, temp = TXT["unknown"], "N/A", "Unknown", "Unknown", None
                try:
                    info_res = subprocess.run(f"smartctl -i /dev/{disk_name}", shell=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
                    for i_line in info_res.stdout.split('\n'):
                        if "Device Model:" in i_line or "Model Number:" in i_line: model = i_line.split(":", 1)[1].strip()
                        elif "Serial Number:" in i_line: serial_num = i_line.split(":", 1)[1].strip()

                    smart_res = subprocess.run(f"smartctl -H /dev/{disk_name}", shell=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
                    health = "OK" if ("PASSED" in smart_res.stdout or "OK" in smart_res.stdout) else TXT["alert"]
                        
                    details_res = subprocess.run(f"smartctl -A /dev/{disk_name}", shell=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
                    details_out = details_res.stdout
                    
                    if "nvme" in parts[1]:
                        for d_line in details_out.split('\n'):
                            if "Percentage Used:" in d_line:
                                pct = ''.join(filter(str.isdigit, d_line))
                                if pct: wearout = f"{100 - int(pct)}%"
                            elif "Temperature:" in d_line:
                                t_parts = d_line.split()
                                if len(t_parts) >= 2: temp = format_temp(t_parts[1])
                    else:
                        for d_line in details_out.split('\n'):
                            if "Wearout_Indicator" in d_line or "Wear_Leveling_Count" in d_line:
                                cols = d_line.split()
                                if len(cols) >= 4: wearout = f"{cols[3]}%"
                            elif "Temperature" in d_line or "Airflow_Temperature" in d_line:
                                cols = d_line.split()
                                if len(cols) >= 10 and cols[9].strip().isdigit() and 0 < int(cols[9].strip()) < 100:
                                    temp = format_temp(cols[9].strip())
                except: pass

                if not temp:
                    try:
                        for hwmon in os.listdir("/sys/class/hwmon"):
                            name_path = f"/sys/class/hwmon/{hwmon}/name"
                            if os.path.exists(name_path):
                                with open(name_path, "r") as f: hw_name = f.read().strip()
                                if disk_name in hw_name or (parts[1] == "nvme" and "nvme" in hw_name):
                                    temp_path = f"/sys/class/hwmon/{hwmon}/temp1_input"
                                    if os.path.exists(temp_path):
                                        with open(temp_path, "r") as f:
                                            t_val = int(f.read().strip()) // 1000
                                            if 0 < t_val < 100: temp = format_temp(t_val); break
                    except: pass

                temp_or_type_line = f"Temp: {temp}" if temp else f"Type: {parts[1].upper()}"
                disks_status.append({
                    "name": disk_name,
                    "summary_line": f"{disk_name}: {health} ({TXT['life']}:{wearout})",
                    "model_line": f"P/N: {model}",
                    "serial_line": f"S/N: {serial_num}",
                    "temp_line": temp_or_type_line
                })
    except: pass
    return disks_status

def update_network_stats():
    try:
        net1 = psutil.net_io_counters(pernic=True)
        time.sleep(0.5)
        net2 = psutil.net_io_counters(pernic=True)
        interfaces = psutil.net_if_addrs()
        stats = psutil.net_if_stats()
        updated_list = []

        for iface_name, addresses in interfaces.items():
            if iface_name != 'lo' and iface_name in stats and stats[iface_name].isup:
                ipv4_list = [addr.address for addr in addresses if addr.family == socket.AF_INET]
                if ipv4_list:
                    merged_ips = "+".join(ipv4_list)
                    rx_speed = (net2[iface_name].bytes_recv - net1[iface_name].bytes_recv) / 1024 if iface_name in net1 and iface_name in net2 else 0.0
                    tx_speed = (net2[iface_name].bytes_sent - net1[iface_name].bytes_sent) / 1024 if iface_name in net1 and iface_name in net2 else 0.0
                    updated_list.append({
                        "name": iface_name,
                        "ip_line": f"{iface_name}: {merged_ips}",
                        "speed_line": f"{iface_name}: Rx:{rx_speed:5.1f}K Tx:{tx_speed:5.1f}K"
                    })
        return updated_list
    except Exception: return []

def check_cluster_nodes():
    global active_offline_nodes, alert_dismissed, previous_cluster_status
    if not ENABLE_CLUSTER_MENU: return
    nodes = [(NAME_PVE_02, IP_PVE_02), (NAME_PVE_03, IP_PVE_03)]
    current_offline = []
    
    for name, ip in nodes:
        res = os.system(f"ping -c 1 -W 1 {ip} > /dev/null 2>&1")
        is_online = (res == 0)
        status_label = TXT["online"] if is_online else TXT["offline"]
        
        if name == NAME_PVE_02: cache["pve02"] = status_label
        elif name == NAME_PVE_03: cache["pve03"] = status_label

        prev = previous_cluster_status.get(name, None)
        if prev is not None and prev != is_online:
            record_cluster_event(name, ip, "ONLINE" if is_online else "OFFLINE")

        previous_cluster_status[name] = is_online
        if not is_online: current_offline.append(name)

    if not set(current_offline).issubset(set(active_offline_nodes)):
        alert_dismissed = False

    active_offline_nodes = current_offline

def update_cache_loop():
    global cache
    first_run, cpu_counter = True, 0
    load_alert_history()
    
    while True:
        cache["net_interfaces"] = update_network_stats()
        cpu_counter += 1
        if first_run or cpu_counter >= 8:
            cache["cpu_percent"] = psutil.cpu_percent(interval=None)
            cpu_counter = 0

        if first_run or (int(time.time()) % 300 < 5):
            try:
                res = subprocess.check_output("pvesh get /cluster/resources --output-format json", shell=True, text=True)
                resources = json.loads(res)
                vms = [r for r in resources if r.get('type') == 'qemu']
                lxcs = [r for r in resources if r.get('type') == 'lxc']
                cache["vms"] = (f"VM : {sum(1 for v in vms if v.get('status') == 'running')}/{len(vms)} RUN", 
                                f"LXC: {sum(1 for l in lxcs if l.get('status') == 'running')}/{len(lxcs)} RUN")
            except: cache["vms"] = (TXT["err_api"], "N/A")

            try:
                res = subprocess.check_output("pvesh get /nodes/localhost/storage --output-format json", shell=True, text=True)
                storages = json.loads(res)
                vols = [f"{s.get('storage')}: {(s.get('used', 0) / s.get('total', 1)) * 100:.1f}%" if s.get('active') == 1 else f"{s.get('storage')}: {TXT['disabled']}" for s in storages]
                vols.sort(key=lambda x: x.lower())
                cache["storage_vols"] = vols
            except: cache["storage_vols"] = [TXT["err_store"]]

            cache["storage_smart"] = get_disks_smart()

        check_cluster_nodes()
        if first_run: first_run = False
        time.sleep(0.1)

threading.Thread(target=update_cache_loop, daemon=True).start()

def get_hostname(): return socket.gethostname()
def get_cpu_model():
    try:
        res = subprocess.check_output("lscpu | grep 'Model name'", shell=True, text=True)
        return res.split(":")[1].strip()
    except: return TXT["unknown_cpu"]

def get_cpu_temp():
    try:
        temps = psutil.sensors_temperatures()
        raw_c = None
        if 'coretemp' in temps and temps['coretemp']:
            for entry in temps['coretemp']:
                if 'package' in entry.label.lower(): raw_c = entry.current; break
            if raw_c is None: raw_c = temps['coretemp'][0].current
        if raw_c is None:
            for amd_sensor in ['k10temp', 'zenpower']:
                if amd_sensor in temps and temps[amd_sensor]:
                    for entry in temps[amd_sensor]:
                        if 'tdie' in entry.label.lower() or 'tctl' in entry.label.lower(): raw_c = entry.current; break
                    if raw_c is None: raw_c = temps[amd_sensor][0].current
                    break
        if raw_c is None and temps:
            for sensor_name, entries in temps.items():
                if entries: raw_c = entries[0].current; break
                    
        return format_temp(raw_c) if raw_c is not None else "N/A"
    except: return "N/A"

class MenuManager:
    def __init__(self):
        self.main_index, self.sub_index, self.disk_detail_index = 0, 0, 0
        self.last_item_base, self.scroll_pos, self.scroll_wait = "", 0, 0
        self.main_menus = [TXT["menu_net"], TXT["menu_cpu"], TXT["menu_ram"], TXT["menu_vm"], TXT["menu_store"], TXT["menu_smart"]]
        if ENABLE_CLUSTER_MENU:
            self.main_menus.append(TXT["menu_cluster"])
            self.main_menus.append(TXT["menu_history"])
        self.current_menu = "MAIN"

    def format_header(self, text):
        space = 20 - len(text)
        if space >= 6: return f"<- {text} ->".center(20)
        elif space >= 4: return f"<{text}>".center(20)
        return text.center(20)[:20]

    def reset_to_first_menu(self):
        self.current_menu, self.main_index, self.sub_index, self.disk_detail_index, self.scroll_pos, self.scroll_wait = "MAIN", 0, 0, 0, 0, 0

    def get_display_strings(self):
        if self.current_menu == "MAIN":
            return self.format_header(TXT["main_menu"]), self.main_menus[self.main_index]
        elif self.current_menu == "NETWORK":
            sub_items = []
            for iface in cache["net_interfaces"]:
                sub_items.extend([iface['ip_line'], iface['speed_line']])
            sub_items.append(TXT["back"])
            return self.format_header("RESEAU" if LANGUAGE == "FR" else "NETWORK"), sub_items[self.sub_index]
        elif self.current_menu == "CPU":
            sub_items = [f"CPU: {get_cpu_model()}", f"{TXT['load']}: {cache['cpu_percent']}%", f"Temp: {get_cpu_temp()}", TXT["back"]]
            return self.format_header("CPU"), sub_items[self.sub_index]
        elif self.current_menu == "RAM":
            ram, swap = psutil.virtual_memory(), psutil.swap_memory()
            sub_items = [f"{TXT['used']}: {ram.percent}%", f"{TXT['free']}: {ram.available // (1024**2)} MB", f"Swap: {swap.percent}%", TXT["back"]]
            return self.format_header("RAM"), sub_items[self.sub_index]
        elif self.current_menu == "VM_LXC":
            return self.format_header("VM/LXC"), [cache["vms"][0], cache["vms"][1], TXT["back"]][self.sub_index]
        elif self.current_menu == "STORAGE":
            sub_items = cache["storage_vols"] + [TXT["back"]]
            return self.format_header("VOLUMETRIE" if LANGUAGE == "FR" else "STORAGE"), sub_items[self.sub_index]
        elif self.current_menu == "SMART_HEALTH":
            sub_items = [d["summary_line"] for d in cache["storage_smart"]] + [TXT["back"]]
            return self.format_header("SANTE SMART" if LANGUAGE == "FR" else "SMART HEALTH"), sub_items[self.sub_index]
        elif self.current_menu == "SMART_DISK_DETAIL":
            disk_data = cache["storage_smart"][self.sub_index]
            detail_items = [disk_data["model_line"], disk_data["serial_line"], disk_data["temp_line"], TXT["back"]]
            return self.format_header(disk_data["name"].upper()), detail_items[self.disk_detail_index]
        elif self.current_menu == "CLUSTER" and ENABLE_CLUSTER_MENU:
            sub_items = [f"{NAME_PVE_02}: {cache['pve02']}", f"{NAME_PVE_03}: {cache['pve03']}", TXT["back"]]
            return self.format_header("CLUSTER"), sub_items[self.sub_index]
        elif self.current_menu == "CLUSTER_HISTORY":
            with history_lock: history_list = list(alert_history)
            sub_items = [TXT["no_alerts"], TXT["back"]] if not history_list else [f"{evt['date_str']} {evt['node']}:{evt['status']}" for evt in history_list] + [TXT["back"]]
            return self.format_header("HISTORIQUE 30J"), sub_items[self.sub_index]
        return "Error", ""

    def handle_input(self, action):
        self.scroll_pos, self.scroll_wait = 0, 0
        if self.current_menu == "MAIN":
            if action == 'LEFT': self.main_index = (self.main_index - 1) % len(self.main_menus)
            elif action == 'RIGHT': self.main_index = (self.main_index + 1) % len(self.main_menus)
            elif action == 'ENTER':
                mapping = {0: "NETWORK", 1: "CPU", 2: "RAM", 3: "VM_LXC", 4: "STORAGE", 5: "SMART_HEALTH", 6: "CLUSTER", 7: "CLUSTER_HISTORY"}
                self.current_menu, self.sub_index = mapping[self.main_index], 0
        elif self.current_menu == "SMART_DISK_DETAIL":
            if action == 'LEFT': self.disk_detail_index = (self.disk_detail_index - 1) % 4
            elif action == 'RIGHT': self.disk_detail_index = (self.disk_detail_index + 1) % 4
            elif action == 'ENTER' and self.disk_detail_index == 3:
                self.current_menu, self.disk_detail_index = "SMART_HEALTH", 0
        elif self.current_menu == "CLUSTER_HISTORY":
            with history_lock: history_len = len(alert_history)
            max_items = 2 if history_len == 0 else history_len + 1
            if action == 'LEFT': self.sub_index = (self.sub_index - 1) % max_items
            elif action == 'RIGHT': self.sub_index = (self.sub_index + 1) % max_items
            elif action == 'ENTER' and self.sub_index == (max_items - 1):
                self.current_menu, self.sub_index = "MAIN", 0
        else:
            if self.current_menu == "STORAGE": max_items = 1 + len(cache["storage_vols"])
            elif self.current_menu == "SMART_HEALTH": max_items = 1 + len(cache["storage_smart"])
            elif self.current_menu == "NETWORK": max_items = 1 + (len(cache["net_interfaces"]) * 2)
            elif self.current_menu in ["VM_LXC", "CLUSTER"]: max_items = 3
            else: max_items = 4 
            
            if action == 'LEFT': self.sub_index = (self.sub_index - 1) % max_items
            elif action == 'RIGHT': self.sub_index = (self.sub_index + 1) % max_items
            elif action == 'ENTER':
                if self.sub_index == (max_items - 1): self.current_menu = "MAIN"
                elif self.current_menu == "SMART_HEALTH":
                    self.current_menu, self.disk_detail_index = "SMART_DISK_DETAIL", 0

    def process_scrolling(self, text):
        item_base = text[:10] if len(text) > 10 else text
        if item_base != self.last_item_base:
            self.last_item_base, self.scroll_pos, self.scroll_wait = item_base, 0, 0
            
        if len(text) <= 20: return text.ljust(20)
        # Pause plus longue en debut de texte pour faciliter la lecture sur cristaux liquides
        if self.scroll_wait < 8:
            self.scroll_wait += 1
            return text[:20]
            
        display_text = text[self.scroll_pos:self.scroll_pos+20]
        # Avance d'un caractere toutes les 2 iterations d'affichage (~0.6s par pas)
        if (self.scroll_wait - 8) % 2 == 0:
            self.scroll_pos += 1
        self.scroll_wait += 1
        if self.scroll_pos > len(text) - 15:
            self.scroll_pos, self.scroll_wait = 0, 0
        return display_text.ljust(20)

# --- MAIN LOOP ---
try:
    ser = serial.Serial(SERIAL_PORT, BAUDRATE, timeout=0.05)
    menu = MenuManager()

    saved_bright = load_brightness_state()
    user_brightness = saved_bright["active"]
    clock_day_brightness = saved_bright["clock_day"]
    clock_night_brightness = saved_bright["clock_night"]
    current_applied_brightness = user_brightness

    last_night_state = is_night_time()

    ser.write(CMD_BACKLIGHT_ON)
    ser.write(b'\xFE\x99' + bytes([user_brightness]))
    ser.write(CMD_CLEAR)

    show_clock, last_action_time, last_display_time = False, time.time(), 0

    while True:
        now = time.time()
        night_now = is_night_time()
        schedule_switched = (night_now != last_night_state)
        if schedule_switched:
            last_night_state = night_now

        target_active_bright = user_brightness
        target_clock_bright = clock_night_brightness if night_now else clock_day_brightness

        if not show_clock and last_action_time == 0:
            last_action_time = now

        time_since_input = -1.0 if last_action_time == 0 else (now - last_action_time)
        is_alert_active = bool(active_offline_nodes) and not alert_dismissed

        if ser.in_waiting > 0:
            key = ser.read(1)
            if key in KEYS:
                action = KEYS[key]
                if is_alert_active:
                    alert_dismissed, is_alert_active, last_action_time = True, False, now
                    ser.write(CMD_CLEAR)

                if action == 'F1':
                    ser.reset_input_buffer()
                    last_action_time = time.time()
                    if show_clock:
                        show_clock = False
                        menu.reset_to_first_menu()
                        ser.write(b'\xFE\x99' + bytes([target_active_bright]))
                        current_applied_brightness, last_display_time = target_active_bright, 0
                        ser.write(CMD_CLEAR)

                elif action == 'F2':
                    if not show_clock:
                        show_clock, last_action_time = True, 0
                        ser.write(b'\xFE\x99' + bytes([target_clock_bright]))
                        current_applied_brightness, last_display_time = target_clock_bright, 0
                        ser.write(CMD_CLEAR)

                elif action == 'UP':
                    if show_clock:
                        if night_now:
                            clock_night_brightness = min(255, clock_night_brightness + 5)
                            new_b = clock_night_brightness
                        else:
                            clock_day_brightness = min(255, clock_day_brightness + 5)
                            new_b = clock_day_brightness
                        ser.write(b'\xFE\x99' + bytes([new_b]))
                        current_applied_brightness = new_b
                    else:
                        user_brightness = min(255, user_brightness + 15)
                        ser.write(b'\xFE\x99' + bytes([user_brightness]))
                        current_applied_brightness = user_brightness
                    save_brightness_state(user_brightness, clock_day_brightness, clock_night_brightness)

                elif action == 'DOWN':
                    if show_clock:
                        if night_now:
                            clock_night_brightness = max(1, clock_night_brightness - 5)
                            new_b = clock_night_brightness
                        else:
                            clock_day_brightness = max(1, clock_day_brightness - 5)
                            new_b = clock_day_brightness
                        ser.write(b'\xFE\x99' + bytes([new_b]))
                        current_applied_brightness = new_b
                    else:
                        user_brightness = max(10, user_brightness - 15)
                        ser.write(b'\xFE\x99' + bytes([user_brightness]))
                        current_applied_brightness = user_brightness
                    save_brightness_state(user_brightness, clock_day_brightness, clock_night_brightness)

                elif not show_clock:
                    last_action_time = now
                    menu.handle_input(action)
                    ser.write(CMD_CLEAR)

        if is_alert_active:
            show_clock = False
            if current_applied_brightness != target_active_bright:
                ser.write(b'\xFE\x99' + bytes([target_active_bright]))
                current_applied_brightness = target_active_bright
        else:
            if not show_clock and last_action_time > 0:
                if time_since_input > TIMEOUT_BACKLIGHT:
                    show_clock, last_action_time = True, 0
                    ser.write(b'\xFE\x99' + bytes([target_clock_bright]))
                    current_applied_brightness, last_display_time = target_clock_bright, 0
                    ser.write(CMD_CLEAR)
                elif time_since_input > (TIMEOUT_BACKLIGHT - 10.0):
                    fade_ratio = (time_since_input - (TIMEOUT_BACKLIGHT - 10.0)) / 10.0
                    fade_target = max(target_clock_bright, min(target_active_bright, int(target_active_bright - ((target_active_bright - target_clock_bright) * fade_ratio))))
                    if current_applied_brightness != fade_target:
                        ser.write(b'\xFE\x99' + bytes([fade_target]))
                        current_applied_brightness = fade_target
                else:
                    if current_applied_brightness != target_active_bright:
                        ser.write(b'\xFE\x99' + bytes([target_active_bright]))
                        current_applied_brightness = target_active_bright
            elif show_clock and schedule_switched:
                if current_applied_brightness != target_clock_bright:
                    ser.write(b'\xFE\x99' + bytes([target_clock_bright]))
                    current_applied_brightness = target_clock_bright

        if now - last_display_time >= 0.3:
            if is_alert_active:
                line1_display = TXT["cluster_alert_title"].center(20)[:20]
                line2_display = menu.process_scrolling(", ".join(active_offline_nodes) + " HORS LIGNE")
            elif show_clock:
                dt_now = datetime.now()
                separator = ":" if (dt_now.second % 2 == 0) else " "
                line1_display = get_hostname().center(20)
                line2_display = f"{dt_now.strftime('%H')}{separator}{dt_now.strftime('%M')}  {dt_now.strftime(DATE_FORMAT)}".center(20)
            else:
                line1, line2 = menu.get_display_strings()
                line1_display = line1.ljust(20)[:20]
                line2_display = menu.process_scrolling(line2)

            ser.write(CMD_HOME)
            ser.write(line1_display.encode('ascii', 'ignore'))
            ser.write(line2_display.encode('ascii', 'ignore'))
            last_display_time = now

        time.sleep(0.05)

except KeyboardInterrupt:
    if 'ser' in locals(): ser.close()
