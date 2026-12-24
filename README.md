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
Veyra is already configured with its project's public URL and publishable key. You do not need to add GitHub secrets for the initial build. Optional GitHub Actions secrets named `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` can override the defaults. Never use a secret/service-role key in the Flutter client.

Run Actions → Build Veyra → Run workflow.

Realtime must be enabled in the Supabase project. Supabase carries signaling messages only; audio/video flows directly through WebRTC.

## Connectivity
This initial build uses public STUN servers. Some carrier networks and restrictive Wi-Fi require a TURN relay. A production launch should add a private TURN service, authenticated room access, and abuse protection.
