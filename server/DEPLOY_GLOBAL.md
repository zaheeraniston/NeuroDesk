# NeuroDesk Global Anywhere Connectivity Guide

To connect two phones from **different Wi-Fi networks, 4G/5G Mobile Data, or anywhere in the world**, the Signaling & Relay server (`server/index.js`) needs a public `wss://` (or `ws://`) address instead of a local `192.168.x.x` LAN IP.

## Option 1: Instant Free Tunnel (For Testing from PC in 10 Seconds)
1. Start the local server:
   ```powershell
   cd "c:\Users\RAJA\Desktop\Neuro Desk\server"
   npm start
   ```
2. Expose port `8765` publicly using Cloudflare Quick Tunnel (no account needed):
   ```powershell
   npx cloudflared tunnel --url http://localhost:8765
   ```
3. It prints a public URL like `https://random-words.trycloudflare.com`.
4. Replace `https://` with `wss://` (e.g. `wss://random-words.trycloudflare.com`) and paste it in **NeuroDesk → Settings → WebSocket Endpoint** (or share your QR Code — NeuroDesk QR codes automatically embed your active Relay URL!).

## Option 2: Permanent Free Cloud Deployment (Render / Railway / Fly.io)
1. Push the `server/` folder to GitHub.
2. Create a new Web Service on Render (using `render.yaml`) or Railway/Fly.io (using `Dockerfile`).
3. You get a permanent `wss://neurodesk-relay.onrender.com` URL that works 24/7 across any Wi-Fi or mobile carrier.
