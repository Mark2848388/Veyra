# Veyra

Flutter video calling app using WebRTC media and Supabase Realtime signaling.

## First version
- Create a room with a six-character code and join by code.
- Camera and microphone capture.
- Peer-to-peer audio/video.
- Small mesh group rooms.
- Mute, camera toggle and camera switching.
- Android APK and Web builds with GitHub Actions.

## Configure Supabase
Create a **separate Supabase project for Veyra**. Do not reuse credentials from another app.

In Supabase Project Settings → API, copy the Project URL and the publishable key. Never put the service-role key in the app.

In GitHub → Settings → Secrets and variables → Actions, create:
- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`

Then run Actions → Build Veyra → Run workflow.

Realtime must be enabled in the Supabase project. Supabase carries signaling messages only; audio/video flows directly through WebRTC.

## Connectivity
This initial build uses public STUN servers. Some carrier networks and restrictive Wi-Fi require a TURN relay. A production launch should add a private TURN service, authenticated room access, and abuse protection.
