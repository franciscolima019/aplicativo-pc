#!/bin/bash
set -e

mkdir -p .github/workflows src

cat << 'EOF' > package.json
{
  "name": "global-tv-windows",
  "version": "1.0.0",
  "description": "Global TV - Player IPTV/OTT Desktop para Windows",
  "main": "src/main.js",
  "scripts": {
    "start": "electron .",
    "dist:win": "electron-builder --win nsis --x64"
  },
  "build": {
    "appId": "com.globaltv.player",
    "productName": "Global TV",
    "win": {
      "target": [
        {
          "target": "nsis",
          "arch": ["x64"]
        }
      ],
      "artifactName": "GlobalTV-Setup-${version}.exe"
    },
    "nsis": {
      "oneClick": false,
      "allowToChangeInstallationDirectory": true,
      "createDesktopShortcut": true,
      "createStartMenuShortcut": true,
      "shortcutName": "Global TV"
    }
  },
  "devDependencies": {
    "electron": "^33.2.0",
    "electron-builder": "^25.1.8"
  }
}
EOF

cat << 'EOF' > src/main.js
const { app, BrowserWindow, session } = require('electron');
const path = require('path');

function createWindow() {
  const win = new BrowserWindow({
    width: 1280,
    height: 760,
    minWidth: 960,
    minHeight: 600,
    title: 'Global TV',
    backgroundColor: '#2d060a',
    autoHideMenuBar: true,
    webPreferences: {
      nodeIntegration: false,
      contextIsolation: true,
      webSecurity: false
    }
  });

  session.defaultSession.webRequest.onBeforeSendHeaders((details, callback) => {
    details.requestHeaders['User-Agent'] = 'GlobalTV-Windows/1.0 (ExoPlayer/VLC Compatible)';
    callback({ requestHeaders: details.requestHeaders });
  });

  win.loadFile(path.join(__dirname, 'index.html'));
  win.setMenuBarVisibility(false);
}

app.whenReady().then(() => {
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
EOF

cat << 'EOF' > src/index.html
<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Global TV</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <script src="https://cdn.jsdelivr.net/npm/hls.js@latest"></script>
  <style>
    body { background: radial-gradient(circle at top left, #4a0b12 0%, #2a0509 55%, #160204 100%); color: #fff; overflow: hidden; user-select: none; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; }
    .channel-active { background: linear-gradient(90deg, #c81d25 0%, #9b1118 100%); box-shadow: 0 0 12px rgba(200, 29, 37, 0.55); }
    .tab-active { color: #ff2e38; border-bottom: 3px solid #ff2e38; }
    .scrollbar-thin::-webkit-scrollbar { width: 6px; }
    .scrollbar-thin::-webkit-scrollbar-thumb { background: rgba(255,255,255,0.2); border-radius: 3px; }
  </style>
</head>
<body class="h-screen flex flex-col">
  <header class="h-14 px-5 flex items-center justify-between bg-black/30 border-b border-white/10 shrink-0">
    <div class="flex items-center gap-6">
      <div class="flex items-center gap-2 bg-white/10 px-3 py-1 rounded-full border border-amber-400/40">
        <span class="w-3 h-3 rounded-full bg-red-600 inline-block"></span>
        <span class="font-bold tracking-wide text-lg text-white">Global TV</span>
      </div>
      <nav class="flex items-center gap-5 text-sm font-semibold tracking-wide">
        <button onclick="switchTab('live')" id="tab-live" class="tab-active pb-1">TV</button>
        <button onclick="switchTab('movies')" id="tab-movies" class="text-white/70 hover:text-white pb-1">FILMES</button>
        <button onclick="switchTab('series')" id="tab-series" class="text-white/70 hover:text-white pb-1">SÉRIES</button>
      </nav>
    </div>
    <div class="flex items-center gap-4">
      <input id="searchInput" type="text" placeholder="Buscar..." oninput="renderCurrentTab()" class="bg-black/40 border border-white/20 rounded-full px-3 py-1 text-sm w-44 focus:outline-none focus:border-red-500">
      <button onclick="openLoginModal()" title="Conta / Login Xtream" class="w-8 h-8 rounded-full bg-white/10 hover:bg-red-700 flex items-center justify-center text-sm border border-amber-400/40">👤</button>
      <span id="clock" class="text-sm font-mono text-white/90">--:--</span>
    </div>
  </header>

  <main class="flex-1 flex flex-row flex-nowrap overflow-hidden p-3 gap-3 items-start">
    <aside id="sidebar" class="w-[320px] shrink-0 h-full flex flex-col bg-black/35 rounded-lg border border-white/10 overflow-hidden">
      <div class="px-3 py-2 bg-black/40 border-b border-white/10 text-xs uppercase tracking-wider text-amber-300 font-semibold flex justify-between items-center">
        <span id="sidebarTitle">Lista de Canais</span>
        <span id="itemCount" class="text-white/60">0</span>
      </div>
      <div id="channelList" class="flex-1 overflow-y-auto scrollbar-thin p-1.5 space-y-1"></div>
    </aside>

    <section class="flex-1 flex flex-col justify-start self-start pt-0 min-w-0">
      <div class="w-full aspect-video bg-black rounded-lg overflow-hidden border border-white/15 shadow-2xl relative">
        <video id="videoPlayer" class="w-full h-full object-contain" controls autoplay playsinline></video>
      </div>
      <div class="mt-2 bg-black/45 border border-white/10 rounded-lg px-4 py-2.5 flex items-center justify-between">
        <div class="truncate">
          <h2 id="nowPlayingTitle" class="font-bold text-base truncate">Selecione um canal ou vídeo</h2>
          <p id="nowPlayingSub" class="text-xs text-white/65 truncate">Global TV • Pronto para reproduzir</p>
        </div>
        <button onclick="document.getElementById('videoPlayer').requestFullscreen()" class="shrink-0 bg-red-700 hover:bg-red-600 text-xs font-semibold px-3 py-1.5 rounded">Tela Cheia</button>
      </div>
    </section>
  </main>

  <div id="loginModal" class="hidden fixed inset-0 bg-black/80 flex items-center justify-center z-50">
    <div class="bg-[#24060a] border border-amber-400/40 rounded-xl w-full max-w-md p-6 shadow-2xl">
      <h3 class="text-lg font-bold mb-1">Conectar no Global TV</h3>
      <p class="text-xs text-white/70 mb-4">Seus dados ficam salvos automaticamente no computador.</p>
      <div class="space-y-3">
        <input id="xtreamHost" type="text" placeholder="DNS / URL (ex: http://servidor.com:8080)" class="w-full bg-black/40 border border-white/20 rounded px-3 py-2 text-sm">
        <input id="xtreamUser" type="text" placeholder="Usuário" class="w-full bg-black/40 border border-white/20 rounded px-3 py-2 text-sm">
        <input id="xtreamPass" type="password" placeholder="Senha" class="w-full bg-black/40 border border-white/20 rounded px-3 py-2 text-sm">
      </div>
      <div class="flex items-center justify-between mt-5 gap-2">
        <button onclick="logoutXtream()" class="text-xs text-red-400 hover:underline">Limpar dados</button>
        <div class="flex gap-2">
          <button onclick="closeLoginModal()" class="px-4 py-1.5 text-sm rounded bg-white/10 hover:bg-white/20">Cancelar</button>
          <button onclick="saveAndConnect()" class="px-4 py-1.5 text-sm font-semibold rounded bg-red-600 hover:bg-red-500">Entrar e Salvar</button>
        </div>
      </div>
    </div>
  </div>

  <script>
    let state = { tab: 'live', live: [], movies: [], series: [], creds: null, hls: null };

    function updateClock() {
      const now = new Date();
      document.getElementById('clock').textContent = now.toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' });
    }
    setInterval(updateClock, 1000); updateClock();

    function openLoginModal() {
      if (state.creds) {
        document.getElementById('xtreamHost').value = state.creds.host || '';
        document.getElementById('xtreamUser').value = state.creds.user || '';
        document.getElementById('xtreamPass').value = state.creds.pass || '';
      }
      document.getElementById('loginModal').classList.remove('hidden');
    }
    function closeLoginModal() { document.getElementById('loginModal').classList.add('hidden'); }

    function logoutXtream() {
      localStorage.removeItem('globaltv_creds');
      state.creds = null; state.live = []; state.movies = []; state.series = [];
      closeLoginModal(); renderCurrentTab();
    }

    async function saveAndConnect() {
      const host = document.getElementById('xtreamHost').value.trim().replace(/\/$/, '');
      const user = document.getElementById('xtreamUser').value.trim();
      const pass = document.getElementById('xtreamPass').value.trim();
      if (!host || !user || !pass) return alert('Preencha todos os campos.');
      state.creds = { host, user, pass };
      localStorage.setItem('globaltv_creds', JSON.stringify(state.creds));
      closeLoginModal();
      await loadAllData();
    }

    async function loadAllData() {
      if (!state.creds) return loadDemo();
      const { host, user, pass } = state.creds;
      try {
        const [l, m, s] = await Promise.all([
          fetch(`${host}/player_api.php?username=${encodeURIComponent(user)}&password=${encodeURIComponent(pass)}&action=get_live_streams`).then(r => r.json()),
          fetch(`${host}/player_api.php?username=${encodeURIComponent(user)}&password=${encodeURIComponent(pass)}&action=get_vod_streams`).then(r => r.json()),
          fetch(`${host}/player_api.php?username=${encodeURIComponent(user)}&password=${encodeURIComponent(pass)}&action=get_series`).then(r => r.json())
        ]);
        state.live = Array.isArray(l) ? l : [];
        state.movies = Array.isArray(m) ? m : [];
        state.series = Array.isArray(s) ? s : [];
        renderCurrentTab();
      } catch (e) {
        alert('Não foi possível conectar ao servidor. Verifique DNS, usuário e senha.');
        loadDemo();
      }
    }

    function loadDemo() {
      state.live = [
        { num: 49, name: 'GLOBO SP UHD+', stream_id: 'demo1', demoUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' },
        { num: 50, name: 'SporTV 4K', stream_id: 'demo2', demoUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' },
        { num: 51, name: 'Record HD+', stream_id: 'demo3', demoUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' }
      ];
      state.movies = [{ num: 1, name: 'Filme Demo MP4', container_extension: 'mp4', demoUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4' }];
      state.series = [];
      renderCurrentTab();
    }

    function switchTab(tab) {
      state.tab = tab;
      ['live', 'movies', 'series'].forEach(t => {
        document.getElementById('tab-' + t).className = t === tab ? 'tab-active pb-1' : 'text-white/70 hover:text-white pb-1';
      });
      document.getElementById('sidebarTitle').textContent = tab === 'live' ? 'Lista de Canais' : tab === 'movies' ? 'Filmes' : 'Séries';
      renderCurrentTab();
    }

    function renderCurrentTab() {
      const q = document.getElementById('searchInput').value.toLowerCase();
      const list = (state[state.tab] || []).filter(item => (item.name || '').toLowerCase().includes(q));
      document.getElementById('itemCount').textContent = list.length;
      const box = document.getElementById('channelList');
      box.innerHTML = '';
      list.slice(0, 300).forEach((item, idx) => {
        const btn = document.createElement('button');
        btn.className = 'w-full text-left px-3 py-2 rounded text-sm hover:bg-white/10 transition flex items-center gap-2 truncate';
        btn.innerHTML = `<span class="text-amber-300/90 text-xs w-7 shrink-0">${item.num || idx + 1}</span><span class="truncate">${item.name || 'Sem nome'}</span>`;
        btn.onclick = () => {
          document.querySelectorAll('#channelList button').forEach(b => b.classList.remove('channel-active'));
          btn.classList.add('channel-active');
          playItem(item);
        };
        box.appendChild(btn);
      });
    }

    function playItem(item) {
      const video = document.getElementById('videoPlayer');
      let url = item.demoUrl || '';
      if (!url && state.creds) {
        const { host, user, pass } = state.creds;
        if (state.tab === 'live') url = `${host}/live/${user}/${pass}/${item.stream_id}.m3u8`;
        else if (state.tab === 'movies') url = `${host}/movie/${user}/${pass}/${item.stream_id}.${item.container_extension || 'mp4'}`;
      }
      document.getElementById('nowPlayingTitle').textContent = item.name || 'Reproduzindo';
      document.getElementById('nowPlayingSub').textContent = url || 'Sem URL disponível';
      if (state.hls) { state.hls.destroy(); state.hls = null; }
      if (url.includes('.m3u8') && Hls.isSupported()) {
        state.hls = new Hls();
        state.hls.loadSource(url);
        state.hls.attachMedia(video);
        state.hls.on(Hls.Events.MANIFEST_PARSED, () => video.play().catch(() => {}));
      } else {
        video.src = url;
        video.play().catch(() => {});
      }
    }

    (function init() {
      const saved = localStorage.getItem('globaltv_creds');
      if (saved) {
        try { state.creds = JSON.parse(saved); loadAllData(); return; } catch {}
      }
      loadDemo();
    })();
  </script>
</body>
</html>
EOF

cat << 'EOF' > .github/workflows/build-windows.yml
name: Compilar Global TV Windows (.exe)

on:
  push:
    branches: [ "main", "master" ]
  workflow_dispatch:

jobs:
  build:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 20
      - name: Instalar dependencias
        run: npm install
      - name: Gerar instalador Windows (.exe)
        run: npm run dist:win
      - name: Publicar executavel
        uses: actions/upload-artifact@v4
        with:
          name: GlobalTV-Windows-Setup
          path: dist/*.exe
EOF

git add .
git commit -m "Global TV Windows com build automatico EXE"
git push
echo "✅ TUDO PRONTO! Agora abra a aba Actions no GitHub."
