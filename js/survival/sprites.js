// 절차적으로 그리는 캐릭터·적 스프라이트. 오프스크린 캔버스에 캐시한다.
const cache = new Map();

function shade(hex, amt) {
    const n = parseInt(hex.slice(1), 16);
    let r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255;
    r = Math.max(0, Math.min(255, r + amt));
    g = Math.max(0, Math.min(255, g + amt));
    b = Math.max(0, Math.min(255, b + amt));
    return `rgb(${r},${g},${b})`;
}

function eyes(c, x, y, gap, size, color = '#fff', pupil = '#1a1020') {
    for (const s of [-1, 1]) {
        c.fillStyle = color;
        c.beginPath(); c.arc(x + s * gap, y, size, 0, Math.PI * 2); c.fill();
        c.fillStyle = pupil;
        c.beginPath(); c.arc(x + s * gap + size * 0.2, y + size * 0.15, size * 0.55, 0, Math.PI * 2); c.fill();
    }
}

function glowEyes(c, x, y, gap, size, color) {
    c.save();
    c.shadowColor = color; c.shadowBlur = size * 3;
    c.fillStyle = color;
    for (const s of [-1, 1]) { c.beginPath(); c.arc(x + s * gap, y, size, 0, Math.PI * 2); c.fill(); }
    c.restore();
}

const DRAW = {
    bat(c, r, col, f) {
        const wing = f ? 0.2 : -0.35;
        c.fillStyle = shade(col, -30);
        for (const s of [-1, 1]) {
            c.beginPath();
            c.moveTo(s * r * 0.3, 0);
            c.quadraticCurveTo(s * r * 1.3, -r * (0.9 + wing), s * r * 1.6, r * (0.1 + wing));
            c.quadraticCurveTo(s * r * 1.1, r * 0.1, s * r * 0.9, r * 0.45);
            c.quadraticCurveTo(s * r * 0.6, r * 0.2, s * r * 0.3, r * 0.4);
            c.fill();
        }
        c.fillStyle = col;
        c.beginPath(); c.ellipse(0, 0, r * 0.6, r * 0.65, 0, 0, Math.PI * 2); c.fill();
        c.beginPath(); c.moveTo(-r * 0.45, -r * 0.4); c.lineTo(-r * 0.3, -r * 0.95); c.lineTo(-r * 0.1, -r * 0.5); c.fill();
        c.beginPath(); c.moveTo(r * 0.45, -r * 0.4); c.lineTo(r * 0.3, -r * 0.95); c.lineTo(r * 0.1, -r * 0.5); c.fill();
        glowEyes(c, 0, -r * 0.1, r * 0.22, r * 0.12, '#ff5a5a');
    },
    slime(c, r, col, f) {
        const sq = f ? 0.08 : -0.04;
        const g = c.createRadialGradient(-r * 0.3, -r * 0.4, r * 0.1, 0, 0, r * 1.1);
        g.addColorStop(0, shade(col, 70)); g.addColorStop(1, shade(col, -30));
        c.fillStyle = g;
        c.beginPath();
        c.moveTo(-r * (1 + sq), r * 0.7);
        c.quadraticCurveTo(-r * (1.1 + sq), -r * (0.9 - sq), 0, -r * (0.95 - sq));
        c.quadraticCurveTo(r * (1.1 + sq), -r * (0.9 - sq), r * (1 + sq), r * 0.7);
        c.closePath(); c.fill();
        c.fillStyle = 'rgba(255,255,255,0.5)';
        c.beginPath(); c.ellipse(-r * 0.4, -r * 0.45, r * 0.18, r * 0.1, -0.6, 0, Math.PI * 2); c.fill();
        eyes(c, 0, -r * 0.05, r * 0.3, r * 0.17);
        c.strokeStyle = '#1a1020'; c.lineWidth = Math.max(1, r * 0.08);
        c.beginPath(); c.arc(0, r * 0.2, r * 0.15, 0.2, Math.PI - 0.2); c.stroke();
    },
    rat(c, r, col, f) {
        c.strokeStyle = shade(col, -40); c.lineWidth = r * 0.12;
        c.beginPath(); c.moveTo(-r * 0.7, r * 0.2); c.quadraticCurveTo(-r * 1.4, f ? -r * 0.3 : r * 0.6, -r * 1.5, 0); c.stroke();
        c.fillStyle = col;
        c.beginPath(); c.ellipse(0, r * 0.1, r * 0.85, r * 0.6, 0, 0, Math.PI * 2); c.fill();
        c.beginPath(); c.ellipse(r * 0.65, -r * 0.05, r * 0.45, r * 0.38, 0.3, 0, Math.PI * 2); c.fill();
        c.fillStyle = shade(col, 40);
        c.beginPath(); c.arc(r * 0.45, -r * 0.45, r * 0.22, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#ff8fa0';
        c.beginPath(); c.arc(r * 1.05, 0, r * 0.1, 0, Math.PI * 2); c.fill();
        glowEyes(c, r * 0.75, -r * 0.15, 0, r * 0.09, '#ffe66b');
        c.globalAlpha = 0.35; c.fillStyle = '#d8e6ff';
        c.beginPath(); c.ellipse(-r * 0.2, r * 0.6, r * 0.8, r * 0.18, 0, 0, Math.PI * 2); c.fill();
        c.globalAlpha = 1;
    },
    scarecrow(c, r, col, f) {
        c.strokeStyle = '#6b4a2b'; c.lineWidth = r * 0.16;
        c.beginPath(); c.moveTo(0, -r * 0.2); c.lineTo(0, r * 1.0); c.stroke();
        c.beginPath(); c.moveTo(-r * 1.0, -r * 0.05 + (f ? 2 : 0)); c.lineTo(r * 1.0, -r * 0.05 - (f ? 2 : 0)); c.stroke();
        c.fillStyle = '#6a3d6e';
        c.beginPath(); c.moveTo(-r * 0.6, -r * 0.2); c.lineTo(r * 0.6, -r * 0.2); c.lineTo(r * 0.45, r * 0.6); c.lineTo(-r * 0.45, r * 0.6); c.closePath(); c.fill();
        c.fillStyle = col;
        c.beginPath(); c.arc(0, -r * 0.55, r * 0.42, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#4a3020';
        c.beginPath(); c.moveTo(-r * 0.7, -r * 0.75); c.lineTo(r * 0.7, -r * 0.75); c.lineTo(r * 0.2, -r * 1.3); c.lineTo(-r * 0.25, -r * 1.25); c.closePath(); c.fill();
        glowEyes(c, 0, -r * 0.58, r * 0.16, r * 0.08, '#ffb020');
        c.strokeStyle = '#2a1a10'; c.lineWidth = r * 0.06;
        c.beginPath(); c.moveTo(-r * 0.2, -r * 0.35); for (let i = 0; i <= 4; i++) c.lineTo(-r * 0.2 + i * r * 0.1, -r * 0.35 + (i % 2 ? 3 : 0)); c.stroke();
    },
    vine(c, r, col, f) {
        c.strokeStyle = shade(col, -30); c.lineWidth = r * 0.22; c.lineCap = 'round';
        for (let i = 0; i < 5; i++) {
            const a = -Math.PI / 2 + (i - 2) * 0.55;
            c.beginPath(); c.moveTo(0, 0);
            c.quadraticCurveTo(Math.cos(a + (f ? 0.4 : -0.4)) * r * 0.9, Math.sin(a) * r * 0.9, Math.cos(a) * r * 1.3, Math.sin(a) * r * 1.2);
            c.stroke();
        }
        c.fillStyle = col;
        c.beginPath(); c.ellipse(0, r * 0.25, r * 0.85, r * 0.7, 0, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#e05a7a';
        c.beginPath(); c.arc(r * 0.4, -r * 0.1, r * 0.2, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#1a1020';
        c.beginPath(); c.ellipse(0, r * 0.45, r * 0.4, r * 0.18, 0, 0, Math.PI); c.fill();
        glowEyes(c, 0, r * 0.1, r * 0.25, r * 0.1, '#d6ff6b');
    },
    wolf(c, r, col, f) {
        const leg = f ? 3 : -3;
        c.fillStyle = shade(col, -40);
        c.fillRect(-r * 0.6 + leg, r * 0.3, r * 0.2, r * 0.6); c.fillRect(r * 0.4 - leg, r * 0.3, r * 0.2, r * 0.6);
        c.fillStyle = col;
        c.beginPath(); c.ellipse(-r * 0.1, r * 0.1, r * 0.95, r * 0.5, 0, 0, Math.PI * 2); c.fill();
        c.beginPath(); c.moveTo(-r * 0.9, 0); c.lineTo(-r * 1.6, -r * 0.5); c.lineTo(-r * 1.1, r * 0.2); c.fill();
        c.beginPath(); c.ellipse(r * 0.75, -r * 0.25, r * 0.45, r * 0.38, 0, 0, Math.PI * 2); c.fill();
        c.beginPath(); c.moveTo(r * 0.95, -r * 0.2); c.lineTo(r * 1.5, -r * 0.05); c.lineTo(r * 0.95, r * 0.1); c.fill();
        c.beginPath(); c.moveTo(r * 0.5, -r * 0.5); c.lineTo(r * 0.55, -r * 1.0); c.lineTo(r * 0.8, -r * 0.6); c.fill();
        glowEyes(c, r * 0.9, -r * 0.35, 0, r * 0.09, '#ff3b3b');
    },
    skeleton(c, r, col, f) {
        c.strokeStyle = col; c.lineWidth = r * 0.14; c.lineCap = 'round';
        c.beginPath(); c.moveTo(0, -r * 0.2); c.lineTo(0, r * 0.5); c.stroke();
        for (let i = 0; i < 3; i++) { c.beginPath(); c.moveTo(-r * 0.35, -r * 0.05 + i * r * 0.17); c.lineTo(r * 0.35, -r * 0.05 + i * r * 0.17); c.stroke(); }
        c.beginPath(); c.moveTo(0, r * 0.5); c.lineTo(-r * 0.3 - (f ? 2 : 0), r * 1.0); c.moveTo(0, r * 0.5); c.lineTo(r * 0.3 + (f ? 2 : 0), r * 1.0); c.stroke();
        c.strokeStyle = '#8a5a2a'; c.lineWidth = r * 0.1;
        c.beginPath(); c.arc(r * 0.6, 0, r * 0.6, -1.2, 1.2); c.stroke();
        c.fillStyle = col;
        c.beginPath(); c.arc(0, -r * 0.6, r * 0.42, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#1a1020';
        c.beginPath(); c.arc(-r * 0.15, -r * 0.62, r * 0.11, 0, Math.PI * 2); c.arc(r * 0.15, -r * 0.62, r * 0.11, 0, Math.PI * 2); c.fill();
    },
    ghost(c, r, col, f) {
        const g = c.createLinearGradient(0, -r, 0, r);
        g.addColorStop(0, col); g.addColorStop(1, 'rgba(200,228,255,0.15)');
        c.fillStyle = g;
        c.beginPath();
        c.arc(0, -r * 0.2, r * 0.8, Math.PI, 0);
        const w = f ? 1 : -1;
        c.lineTo(r * 0.8, r * 0.8);
        for (let i = 0; i < 4; i++) c.quadraticCurveTo(r * (0.6 - i * 0.4), r * (0.8 + 0.3 * w * (i % 2 ? 1 : -1)), r * (0.4 - i * 0.4), r * 0.8);
        c.closePath(); c.fill();
        c.fillStyle = '#1a2040';
        c.beginPath(); c.ellipse(-r * 0.28, -r * 0.25, r * 0.13, r * 0.2, 0, 0, Math.PI * 2); c.ellipse(r * 0.28, -r * 0.25, r * 0.13, r * 0.2, 0, 0, Math.PI * 2); c.fill();
        c.beginPath(); c.ellipse(0, r * 0.15, r * 0.12, r * 0.16, 0, 0, Math.PI * 2); c.fill();
    },
    zombie(c, r, col, f) {
        c.fillStyle = '#4a3f5a';
        c.fillRect(-r * 0.5, r * 0.4, r * 0.35, r * 0.55 + (f ? 2 : 0)); c.fillRect(r * 0.15, r * 0.4, r * 0.35, r * 0.55 - (f ? 2 : 0));
        c.fillStyle = '#6a5a4a';
        c.fillRect(-r * 0.6, -r * 0.3, r * 1.2, r * 0.8);
        c.fillStyle = col;
        c.fillRect(r * 0.4, -r * 0.2 + (f ? 2 : 0), r * 0.9, r * 0.22);
        c.fillRect(r * 0.4, r * 0.1 - (f ? 2 : 0), r * 0.8, r * 0.22);
        c.beginPath(); c.arc(0, -r * 0.65, r * 0.48, 0, Math.PI * 2); c.fill();
        c.fillStyle = shade(col, -50);
        c.fillRect(-r * 0.3, -r * 1.05, r * 0.25, r * 0.15);
        glowEyes(c, r * 0.05, -r * 0.7, r * 0.18, r * 0.09, '#f0ff6b');
        c.fillStyle = '#2a1a1a'; c.fillRect(-r * 0.15, -r * 0.45, r * 0.35, r * 0.08);
    },
    knight(c, r, col, f) {
        c.fillStyle = '#3a3a48';
        c.fillRect(-r * 0.45, r * 0.4, r * 0.3, r * 0.6 + (f ? 2 : 0)); c.fillRect(r * 0.15, r * 0.4, r * 0.3, r * 0.6 - (f ? 2 : 0));
        c.fillStyle = col;
        c.beginPath(); c.moveTo(-r * 0.65, -r * 0.3); c.lineTo(r * 0.65, -r * 0.3); c.lineTo(r * 0.5, r * 0.5); c.lineTo(-r * 0.5, r * 0.5); c.closePath(); c.fill();
        c.fillStyle = '#7a2a2a';
        c.beginPath(); c.moveTo(-r * 0.9, -r * 0.2); c.lineTo(-r * 0.4, -r * 0.2); c.lineTo(-r * 0.45, r * 0.5); c.lineTo(-r * 0.65, r * 0.65); c.lineTo(-r * 0.85, r * 0.5); c.closePath(); c.fill();
        c.strokeStyle = '#d8d8e8'; c.lineWidth = r * 0.12;
        c.beginPath(); c.moveTo(r * 0.75, r * 0.6); c.lineTo(r * 0.75, -r * 0.9); c.stroke();
        c.fillStyle = shade(col, 20);
        c.beginPath(); c.arc(0, -r * 0.65, r * 0.45, Math.PI, 0); c.lineTo(r * 0.45, -r * 0.35); c.lineTo(-r * 0.45, -r * 0.35); c.closePath(); c.fill();
        c.fillStyle = '#111';
        c.fillRect(-r * 0.32, -r * 0.65, r * 0.64, r * 0.1);
        glowEyes(c, 0, -r * 0.6, r * 0.15, r * 0.06, '#6bd8ff');
        c.fillStyle = '#c03030';
        c.beginPath(); c.moveTo(0, -r * 1.1); c.lineTo(r * 0.12, -r * 1.45 - (f ? 2 : 0)); c.lineTo(-r * 0.2, -r * 1.4); c.fill();
    },
    wisp(c, r, col, f) {
        const g = c.createRadialGradient(0, 0, r * 0.1, 0, 0, r * 1.3);
        g.addColorStop(0, '#ffffff'); g.addColorStop(0.4, col); g.addColorStop(1, 'rgba(159,227,255,0)');
        c.fillStyle = g;
        c.beginPath(); c.arc(0, 0, r * 1.3, 0, Math.PI * 2); c.fill();
        c.fillStyle = shade(col, 40);
        for (let i = 0; i < 6; i++) {
            const a = i / 6 * Math.PI * 2 + (f ? 0.3 : 0);
            c.beginPath(); c.moveTo(Math.cos(a) * r * 0.5, Math.sin(a) * r * 0.5); c.lineTo(Math.cos(a + 0.2) * r * 1.1, Math.sin(a + 0.2) * r * 1.1); c.lineTo(Math.cos(a + 0.4) * r * 0.5, Math.sin(a + 0.4) * r * 0.5); c.fill();
        }
        eyes(c, 0, 0, r * 0.25, r * 0.13, '#fff', '#1a4060');
    },
    yeti(c, r, col, f) {
        c.fillStyle = shade(col, -20);
        c.beginPath(); c.ellipse(-r * 0.85, r * 0.15 + (f ? 3 : 0), r * 0.28, r * 0.55, 0.3, 0, Math.PI * 2); c.ellipse(r * 0.85, r * 0.15 - (f ? 3 : 0), r * 0.28, r * 0.55, -0.3, 0, Math.PI * 2); c.fill();
        c.fillStyle = col;
        c.beginPath(); c.ellipse(0, r * 0.1, r * 0.85, r * 0.95, 0, 0, Math.PI * 2); c.fill();
        for (let i = 0; i < 8; i++) { c.beginPath(); c.arc(Math.cos(i) * r * 0.7, Math.sin(i * 1.7) * r * 0.7, r * 0.2, 0, Math.PI * 2); c.fill(); }
        c.fillStyle = '#7a9ab8';
        c.beginPath(); c.ellipse(0, -r * 0.25, r * 0.45, r * 0.38, 0, 0, Math.PI * 2); c.fill();
        eyes(c, 0, -r * 0.35, r * 0.18, r * 0.09, '#fff', '#102030');
        c.fillStyle = '#fff';
        c.beginPath(); c.moveTo(-r * 0.2, -r * 0.05); c.lineTo(-r * 0.12, r * 0.12); c.lineTo(-r * 0.04, -r * 0.05); c.moveTo(r * 0.04, -r * 0.05); c.lineTo(r * 0.12, r * 0.12); c.lineTo(r * 0.2, -r * 0.05); c.fill();
    },
    shade(c, r, col, f) {
        c.save();
        c.shadowColor = '#9d6bff'; c.shadowBlur = r * 0.8;
        c.fillStyle = col;
        c.beginPath();
        c.moveTo(0, -r * 1.1);
        c.quadraticCurveTo(r * 0.9, -r * 0.6, r * 0.75, r * 0.4);
        for (let i = 0; i < 5; i++) c.lineTo(r * (0.75 - i * 0.375), r * (0.95 + ((i + (f ? 1 : 0)) % 2) * 0.3));
        c.quadraticCurveTo(-r * 0.9, -r * 0.6, 0, -r * 1.1);
        c.fill();
        c.restore();
        glowEyes(c, 0, -r * 0.4, r * 0.25, r * 0.12, '#c99bff');
        c.strokeStyle = '#c99bff'; c.lineWidth = r * 0.06;
        c.beginPath(); c.arc(0, -r * 0.05, r * 0.25, 0.2, Math.PI - 0.2); c.stroke();
    },
    eye(c, r, col, f) {
        c.strokeStyle = shade(col, -20); c.lineWidth = r * 0.12; c.lineCap = 'round';
        for (let i = 0; i < 6; i++) {
            const a = i / 6 * Math.PI * 2 + (f ? 0.2 : 0);
            c.beginPath(); c.moveTo(Math.cos(a) * r * 0.7, Math.sin(a) * r * 0.7);
            c.quadraticCurveTo(Math.cos(a + 0.4) * r * 1.2, Math.sin(a + 0.4) * r * 1.2, Math.cos(a + 0.1) * r * 1.5, Math.sin(a + 0.1) * r * 1.5); c.stroke();
        }
        c.fillStyle = col;
        c.beginPath(); c.arc(0, 0, r * 0.85, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#f4eadf';
        c.beginPath(); c.arc(0, 0, r * 0.6, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#d23a6a';
        c.beginPath(); c.arc(f ? r * 0.08 : -r * 0.08, 0, r * 0.32, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#111';
        c.beginPath(); c.ellipse(f ? r * 0.08 : -r * 0.08, 0, r * 0.08, r * 0.25, 0, 0, Math.PI * 2); c.fill();
    },
    witch(c, r, col, f) {
        c.fillStyle = '#2a1a3a';
        c.beginPath(); c.moveTo(-r * 0.8, r * 0.95); c.lineTo(r * 0.8, r * 0.95); c.lineTo(r * 0.35, -r * 0.2); c.lineTo(-r * 0.35, -r * 0.2); c.closePath(); c.fill();
        c.fillStyle = col;
        c.beginPath(); c.moveTo(-r * 0.7, r * 0.9); c.lineTo(r * 0.7, r * 0.9); c.lineTo(r * 0.3, -r * 0.1); c.lineTo(-r * 0.3, -r * 0.1); c.closePath(); c.fill();
        c.fillStyle = '#b9e0a0';
        c.beginPath(); c.arc(0, -r * 0.35, r * 0.32, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#2a1a3a';
        c.beginPath(); c.ellipse(0, -r * 0.55, r * 0.75, r * 0.14, 0, 0, Math.PI * 2); c.fill();
        c.beginPath(); c.moveTo(-r * 0.4, -r * 0.55); c.lineTo(r * 0.4, -r * 0.55); c.lineTo(r * 0.3 + (f ? 3 : 0), -r * 1.5); c.closePath(); c.fill();
        glowEyes(c, 0, -r * 0.35, r * 0.12, r * 0.07, '#ff6bd8');
        c.strokeStyle = '#8a5a2a'; c.lineWidth = r * 0.08;
        c.beginPath(); c.moveTo(r * 0.7, r * 0.9); c.lineTo(r * 0.9, -r * 0.8); c.stroke();
        c.fillStyle = '#e06bff'; c.shadowColor = '#e06bff'; c.shadowBlur = 10;
        c.beginPath(); c.arc(r * 0.9, -r * 0.85, r * 0.15, 0, Math.PI * 2); c.fill();
        c.shadowBlur = 0;
    },
    lich(c, r, col, f) {
        c.fillStyle = '#1e2a30';
        c.beginPath(); c.moveTo(-r * 0.85, r * 1.0); c.lineTo(r * 0.85, r * 1.0); c.lineTo(r * 0.45, -r * 0.3); c.lineTo(-r * 0.45, -r * 0.3); c.closePath(); c.fill();
        c.fillStyle = '#e8e2cf';
        c.beginPath(); c.arc(0, -r * 0.45, r * 0.38, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#d4af37';
        c.beginPath(); c.moveTo(-r * 0.4, -r * 0.7); for (let i = 0; i < 5; i++) { c.lineTo(-r * 0.4 + i * r * 0.2, -r * (1.05 + (i % 2) * 0.2 - (f && i % 2 ? 0.05 : 0))); c.lineTo(-r * 0.3 + i * r * 0.2, -r * 0.75); } c.lineTo(r * 0.4, -r * 0.7); c.fill();
        glowEyes(c, 0, -r * 0.47, r * 0.14, r * 0.09, col);
        c.strokeStyle = '#5a4a3a'; c.lineWidth = r * 0.08;
        c.beginPath(); c.moveTo(-r * 0.9, r * 0.9); c.lineTo(-r * 0.9, -r * 0.9); c.stroke();
        c.fillStyle = col; c.shadowColor = col; c.shadowBlur = 14;
        c.beginPath(); c.arc(-r * 0.9, -r * 1.0, r * 0.18 + (f ? 1 : 0), 0, Math.PI * 2); c.fill();
        c.shadowBlur = 0;
    },
    dragon(c, r, col, f) {
        const wing = f ? -0.25 : 0.1;
        c.fillStyle = shade(col, -40);
        for (const s of [-1, 1]) {
            c.beginPath(); c.moveTo(s * r * 0.3, -r * 0.2);
            c.lineTo(s * r * 1.5, -r * (0.9 + wing)); c.lineTo(s * r * 1.3, r * (0.2 + wing)); c.lineTo(s * r * 0.9, r * 0.05); c.lineTo(s * r * 0.6, r * 0.35);
            c.closePath(); c.fill();
        }
        c.fillStyle = col;
        c.beginPath(); c.ellipse(0, r * 0.2, r * 0.55, r * 0.75, 0, 0, Math.PI * 2); c.fill();
        c.beginPath(); c.moveTo(0, r * 0.8); c.quadraticCurveTo(r * 0.6, r * 1.3, r * 0.2, r * 1.5); c.lineTo(0, r * 0.95); c.fill();
        c.beginPath(); c.ellipse(0, -r * 0.6, r * 0.38, r * 0.42, 0, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#ffffff';
        c.beginPath(); c.moveTo(-r * 0.25, -r * 0.9); c.lineTo(-r * 0.45, -r * 1.35); c.lineTo(-r * 0.1, -r * 0.95); c.moveTo(r * 0.25, -r * 0.9); c.lineTo(r * 0.45, -r * 1.35); c.lineTo(r * 0.1, -r * 0.95); c.fill();
        c.fillStyle = shade(col, 50);
        c.beginPath(); c.ellipse(0, r * 0.3, r * 0.3, r * 0.5, 0, 0, Math.PI * 2); c.fill();
        glowEyes(c, 0, -r * 0.62, r * 0.17, r * 0.08, '#e6faff');
    },
    foglord(c, r, col, f) {
        const g = c.createRadialGradient(0, 0, r * 0.2, 0, 0, r * 1.4);
        g.addColorStop(0, '#5a3f8a'); g.addColorStop(0.6, col); g.addColorStop(1, 'rgba(42,29,68,0)');
        c.fillStyle = g;
        c.beginPath(); c.arc(0, 0, r * 1.4, 0, Math.PI * 2); c.fill();
        c.fillStyle = '#0f0a18';
        c.beginPath(); c.moveTo(0, -r * 1.0);
        c.quadraticCurveTo(r * 0.9, -r * 0.4, r * 0.8, r * 0.9);
        c.lineTo(-r * 0.8, r * 0.9);
        c.quadraticCurveTo(-r * 0.9, -r * 0.4, 0, -r * 1.0); c.fill();
        c.fillStyle = '#c9a0ff';
        for (let i = 0; i < 5; i++) {
            const a = -Math.PI / 2 + (i - 2) * 0.35;
            c.beginPath(); c.moveTo(Math.cos(a) * r * 0.55, -r * 0.55 + Math.sin(a) * r * 0.2);
            c.lineTo(Math.cos(a) * r * 0.75, -r * 0.95 - (i === 2 ? r * 0.25 : 0) - (f ? 2 : 0)); c.lineTo(Math.cos(a) * r * 0.45, -r * 0.6); c.fill();
        }
        glowEyes(c, 0, -r * 0.3, r * 0.25, r * 0.12, '#ff4d8d');
        glowEyes(c, 0, r * 0.05, 0, r * 0.08, '#ff4d8d');
    }
};

// 플레이어 캐릭터 (등불을 든 꼬마 영웅)
export function drawHero(c, ch, size, frame, facing, moving) {
    const r = size;
    const bob = moving ? Math.sin(frame) * r * 0.08 : 0;
    const step = moving ? Math.sin(frame) * r * 0.18 : 0;
    c.save();
    if (facing < 0) c.scale(-1, 1);
    // 그림자
    c.fillStyle = 'rgba(0,0,0,0.3)';
    c.beginPath(); c.ellipse(0, r * 1.05, r * 0.75, r * 0.22, 0, 0, Math.PI * 2); c.fill();
    // 다리
    c.fillStyle = '#2a2230';
    c.fillRect(-r * 0.35 + step, r * 0.45, r * 0.25, r * 0.55);
    c.fillRect(r * 0.1 - step, r * 0.45, r * 0.25, r * 0.55);
    // 망토
    c.fillStyle = shade(ch.cloth, -40);
    c.beginPath(); c.moveTo(-r * 0.55, -r * 0.1 + bob); c.lineTo(-r * 0.85 - (moving ? r * 0.2 : 0), r * 0.75); c.lineTo(r * 0.2, r * 0.7); c.closePath(); c.fill();
    // 몸
    c.fillStyle = ch.cloth;
    c.beginPath(); c.roundRect(-r * 0.5, -r * 0.15 + bob, r * 1.0, r * 0.75, r * 0.2); c.fill();
    c.fillStyle = '#d9b26a';
    c.fillRect(-r * 0.5, r * 0.3 + bob, r * 1.0, r * 0.1);
    // 머리
    c.fillStyle = '#ffd9b8';
    c.beginPath(); c.arc(0, -r * 0.55 + bob, r * 0.55, 0, Math.PI * 2); c.fill();
    c.fillStyle = ch.hair;
    c.beginPath(); c.arc(0, -r * 0.68 + bob, r * 0.58, Math.PI * 1.05, Math.PI * 1.95); c.fill();
    c.beginPath(); c.moveTo(-r * 0.55, -r * 0.7 + bob); c.lineTo(-r * 0.62, -r * 0.2 + bob); c.lineTo(-r * 0.35, -r * 0.55 + bob); c.fill();
    // 눈
    c.fillStyle = '#1a1020';
    c.beginPath(); c.ellipse(r * 0.12, -r * 0.5 + bob, r * 0.07, r * 0.11, 0, 0, Math.PI * 2); c.ellipse(r * 0.38, -r * 0.5 + bob, r * 0.07, r * 0.11, 0, 0, Math.PI * 2); c.fill();
    c.fillStyle = 'rgba(255,120,120,0.5)';
    c.beginPath(); c.arc(r * 0.45, -r * 0.32 + bob, r * 0.08, 0, Math.PI * 2); c.fill();
    // 등불
    const lx = r * 0.75, ly = r * 0.15 + bob - step * 0.3;
    c.strokeStyle = '#3a2a1a'; c.lineWidth = r * 0.07;
    c.beginPath(); c.moveTo(r * 0.4, r * 0.05 + bob); c.lineTo(lx, ly - r * 0.3); c.stroke();
    const glow = c.createRadialGradient(lx, ly, 0, lx, ly, r * 0.9);
    glow.addColorStop(0, 'rgba(255,220,120,0.55)'); glow.addColorStop(1, 'rgba(255,180,60,0)');
    c.fillStyle = glow;
    c.beginPath(); c.arc(lx, ly, r * 0.9, 0, Math.PI * 2); c.fill();
    c.fillStyle = '#5a4020';
    c.fillRect(lx - r * 0.2, ly - r * 0.3, r * 0.4, r * 0.08);
    c.fillRect(lx - r * 0.2, ly + r * 0.18, r * 0.4, r * 0.08);
    c.fillStyle = ch.color;
    c.beginPath(); c.roundRect(lx - r * 0.16, ly - r * 0.22, r * 0.32, r * 0.4, r * 0.08); c.fill();
    c.fillStyle = '#fff6d0';
    c.beginPath(); c.ellipse(lx, ly, r * 0.07, r * 0.12, 0, 0, Math.PI * 2); c.fill();
    c.restore();
}

export function sprite(name, color, r, frame, flash) {
    const rr = Math.max(4, Math.round(r));
    const key = `${name}|${color}|${rr}|${frame}|${flash ? 1 : 0}`;
    let cv = cache.get(key);
    if (cv) return cv;
    const size = Math.ceil(rr * 4);
    cv = document.createElement('canvas');
    cv.width = cv.height = size;
    const c = cv.getContext('2d');
    c.translate(size / 2, size / 2);
    (DRAW[name] || DRAW.slime)(c, rr, color, frame);
    if (flash) {
        c.setTransform(1, 0, 0, 1, 0, 0);
        c.globalCompositeOperation = 'source-atop';
        c.fillStyle = 'rgba(255,255,255,0.85)';
        c.fillRect(0, 0, size, size);
    }
    if (cache.size > 900) cache.clear();
    cache.set(key, cv);
    return cv;
}

export function portrait(c, who, x, y, s) {
    // 대화창 초상화: 화자별 간단한 얼굴
    const map = {
        리아: { skin: '#ffd9b8', hair: '#7a3b1d', cloth: '#3d6fb6' },
        바론: { skin: '#e8c39e', hair: '#8a8a8a', cloth: '#8b2e2e', beard: true },
        미르: { skin: '#f0c9a0', hair: '#2f4f2f', cloth: '#5b7f3a' },
        세라: { skin: '#ffe4cc', hair: '#e8d9a0', cloth: '#f4f4f4' },
        녹스: { skin: '#d8c8e8', hair: '#1c1030', cloth: '#2b1f45' },
        촌장: { skin: '#e0b896', hair: '#e8e8e8', cloth: '#6b4a2b', beard: true },
        모르가: { skin: '#b9e0a0', hair: '#2a1a3a', cloth: '#7b3fa0', hat: true },
        엘드란: { skin: '#e8e2cf', hair: '#d4af37', cloth: '#1e2a30', skull: true },
        노크투르: { skin: '#2a1d44', hair: '#0f0a18', cloth: '#0f0a18', dark: true }
    };
    const m = map[who];
    c.save();
    c.translate(x, y);
    c.fillStyle = '#20182c';
    c.beginPath(); c.arc(0, 0, s, 0, Math.PI * 2); c.fill();
    c.clip();
    if (!m) {
        // 해설: 등불 문양
        const g = c.createRadialGradient(0, 0, 0, 0, 0, s);
        g.addColorStop(0, '#ffe7a0'); g.addColorStop(1, '#5a3a10');
        c.fillStyle = g; c.fillRect(-s, -s, s * 2, s * 2);
        c.fillStyle = '#2a1a0a';
        c.fillRect(-s * 0.25, -s * 0.5, s * 0.5, s * 0.08); c.fillRect(-s * 0.25, s * 0.35, s * 0.5, s * 0.08);
        c.fillStyle = '#fff6d0'; c.beginPath(); c.ellipse(0, 0, s * 0.15, s * 0.28, 0, 0, Math.PI * 2); c.fill();
        c.restore();
        return;
    }
    c.fillStyle = m.cloth;
    c.beginPath(); c.ellipse(0, s * 1.0, s * 0.85, s * 0.6, 0, 0, Math.PI * 2); c.fill();
    c.fillStyle = m.skin;
    c.beginPath(); c.arc(0, -s * 0.05, s * 0.5, 0, Math.PI * 2); c.fill();
    c.fillStyle = m.hair;
    c.beginPath(); c.arc(0, -s * 0.2, s * 0.55, Math.PI * 1.05, Math.PI * 1.95); c.fill();
    if (m.hat) { c.beginPath(); c.moveTo(-s * 0.7, -s * 0.4); c.lineTo(s * 0.7, -s * 0.4); c.lineTo(s * 0.2, -s * 1.2); c.closePath(); c.fill(); }
    if (m.beard) { c.fillStyle = m.hair; c.beginPath(); c.ellipse(0, s * 0.3, s * 0.38, s * 0.28, 0, 0, Math.PI); c.fill(); }
    const eyeColor = m.dark ? '#ff4d8d' : m.skull ? '#7fe0c0' : '#1a1020';
    c.fillStyle = eyeColor;
    if (m.dark || m.skull) { c.shadowColor = eyeColor; c.shadowBlur = 8; }
    c.beginPath(); c.ellipse(-s * 0.18, -s * 0.05, s * 0.07, s * 0.1, 0, 0, Math.PI * 2); c.ellipse(s * 0.18, -s * 0.05, s * 0.07, s * 0.1, 0, 0, Math.PI * 2); c.fill();
    c.restore();
}
