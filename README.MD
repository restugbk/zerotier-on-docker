<h1 align="center">🛰️ ZeroTier on Docker</h1>

<p align="center">
  <b>Auto installer &amp; manager ZeroTier controller + panel web ZTNet di Docker.</b><br>
  Multi-distro, menu interaktif bikin jaringan ZeroTier self-hosted lengkap dengan panel manajemen.
</p>

<p align="center">
  <img alt="bash" src="https://img.shields.io/badge/shell-bash-121011?logo=gnu-bash&logoColor=white">
  <img alt="platform" src="https://img.shields.io/badge/platform-Linux-informational?logo=linux&logoColor=white">
  <img alt="distro" src="https://img.shields.io/badge/distro-multi-success">
  <img alt="powered by" src="https://img.shields.io/badge/POWERED%20BY-RESTUGBK-ff2d95">
</p>

---

## ✨ Fitur

- **Menu interaktif** — tinggal ketik nomor, gak perlu hapalin perintah.
- **Multi-distro** — Debian/Ubuntu, RHEL/CentOS/Rocky/Alma, Fedora, openSUSE, Arch, Alpine.
- **Auto-install Docker + Compose plugin** kalau belum ada (fallback `get.docker.com`).
- **Generate `docker-compose.yml` + langsung jalanin** stack-nya otomatis.
- **NEXTAUTH_SECRET acak** otomatis (bukan nilai hardcoded).
- **Manajemen stack** — status, start/stop/restart, logs per service, info akses, uninstall.
- Tanpa `lolcat` / `dos2unix` — output warna native.

## 🧱 Yang dipasang

| Service | Image | Fungsi |
|---|---|---|
| `ztnet` | `sinamics/ztnet:latest` | Panel web (port **3000**) |
| `zerotier` | `zyclonite/zerotier:1.14.0` | ZeroTier controller (UDP **9993**) |
| `postgres` | `postgres:15.2-alpine` | Database |

## 🐧 Distro yang didukung

Debian/Ubuntu (`apt`), RHEL/CentOS/Rocky/Alma (`dnf`/`yum`), Fedora, openSUSE (`zypper`), Arch (`pacman`), Alpine (`apk`). Distro lain → fallback `get.docker.com`.

## 🚀 Cara pakai

**One-liner (curl):**
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/restugbk/zerotier-on-docker/main/zerotier.sh)
```

**One-liner (wget):**
```bash
bash <(wget -qO- https://raw.githubusercontent.com/restugbk/zerotier-on-docker/main/zerotier.sh)
```

**Manual:**
```bash
git clone https://github.com/restugbk/zerotier-on-docker
cd zerotier-on-docker
chmod +x zerotier.sh
sudo bash zerotier.sh
```

Pilih menu **[1]** → masukin domain/IP (default IP VPS kedetek otomatis) → stack langsung jalan.
Buka panel di **`http://DOMAIN:3000`**, akun pertama yang daftar = admin.

## 📋 Menu

```
── SETUP ──              ── MANAGE ──
[1] Install              [3] Status container
[2] Uninstall            [4] Start   [5] Stop   [6] Restart
                         [7] Lihat logs
── LAIN ──               [8] Info akses (URL panel)
[9] Cek dependensi       [0] Keluar
```

## 📝 Catatan

- Script harus dijalankan sebagai **root / sudo**.
- Butuh modul kernel **`tun`** (`/dev/net/tun`) aktif di host buat ZeroTier. Di sebagian VPS (OpenVZ/LXC) ini gak tersedia.
- Stack disimpan di `/opt/zerotier/docker-compose.yml` manajemen (start/stop/logs) baca dari situ.
- Port yang dibuka: **3000/tcp** (panel) & **9993/udp** (ZeroTier). Pastiin firewall VPS mengizinkan.
- Uninstall nanya dulu sebelum hapus data (volume postgres & identity ZeroTier).

---

<p align="center">
  <sub>Powered by <a href="https://ztnet.network/">ZTNet</a> · Made with ☕ by <a href="https://github.com/restugbk">RESTUGBK</a></sub>
</p>
