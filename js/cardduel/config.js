// After deployment, put the HTTPS Workers URL here. No keys or secrets belong here.
const CARD_DUEL_PRODUCTION_SERVER = "https://minigame-card-duel.minigame-card-duel-server.workers.dev";
// Local pages use the local server, so development never touches production rooms.
window.CARD_DUEL_SERVER = ['localhost', '127.0.0.1', '::1'].includes(location.hostname)
    ? `${location.protocol}//${location.hostname}:8787`
    : CARD_DUEL_PRODUCTION_SERVER;
