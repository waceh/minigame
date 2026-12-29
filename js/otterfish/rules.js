/* 수달의 달빛 낚시 — 화면과 분리한 규칙. 시간은 step(run, dt, holding)으로만 흐른다. */
(function (root) {
    'use strict';
    const data = typeof module !== 'undefined' ? require('./data.js') : root.OtterData;
    const { FISH, BOSSES, UPGRADES, WEATHERS, RULES } = data;
    const AIM_PERIOD = 1.6, FLY_TIME = 0.55, RESULT_LOCK = 0.55;

    const range = (rng, a, b) => a + (b - a) * rng();
    const count = (run, id) => run.upgrades[id] || 0;
    const maxTension = run => RULES.maxTension + 20 * count(run, 'line');
    const reelSpeed = run => 18 * (1 + 0.18 * count(run, 'reel'));
    const biteWindow = run => Math.max(0.42, 0.8 - 0.035 * (run.night - 1)) + 0.12 * count(run, 'float');
    const baitMax = run => RULES.baitPerNight + count(run, 'bait');
    const weatherOf = run => WEATHERS.find(w => w.id === run.weather) || WEATHERS[0];
    const perfectWindow = run => RULES.perfectWindow + 0.07 * count(run, 'paw');
    const strength = (run, fish) => fish.str * (1 + 0.04 * Math.min(10, run.night - 1)) * weatherOf(run).str;
    const fishValue = (run, fish) => Math.round(fish.value * (1 + 0.12 * (run.night - 1)) * (1 + 0.15 * count(run, 'hook')) * weatherOf(run).value);
    // 완벽 챔질과 연속 성공 보너스
    const bonusRate = run => (run.perfect ? RULES.perfectBonus : 0) + RULES.streakBonus * Math.min(RULES.streakMax, run.streak);
    const weightOf = (run, f, z) => f.weights[z] * (f.gift || f.value >= 44 ? 1 + 0.5 * count(run, 'charm') : 1);
    const isBossNight = night => night % RULES.bossEvery === 0;
    const bossFor = night => BOSSES[(night / RULES.bossEvery - 1) % BOSSES.length];
    const zoneOf = power => power < 0.4 ? 0 : power < 0.75 ? 1 : 2;

    function createRun(rng) {
        const run = { rng: rng || Math.random, night: 1, score: 0, upgrades: {}, catches: {}, events: [], streak: 0 };
        startNight(run);
        return run;
    }
    function startNight(run) {
        run.coins = 0;
        run.quota = RULES.quota(run.night);
        run.bait = baitMax(run);
        run.bossDone = false;
        run.weather = run.night === 1 ? 'clear' : WEATHERS[Math.floor(run.rng() * WEATHERS.length)].id;
        toAim(run);
    }
    function toAim(run) {
        run.state = 'aim';
        run.t = 0;
        run.power = 0;
        run.fish = null;
        run.result = null;
        run.perfect = false;
    }
    function pickFish(run, power) {
        if (isBossNight(run.night) && !run.bossDone && power >= RULES.bossPower) return bossFor(run.night);
        const z = zoneOf(power);
        let r = run.rng() * FISH.reduce((s, f) => s + weightOf(run, f, z), 0);
        for (const f of FISH) {
            r -= weightOf(run, f, z);
            if (r < 0) return f;
        }
        return FISH[0];
    }
    function cast(run) {
        run.bait--;
        run.castPower = run.power;
        run.fish = pickFish(run, run.power);
        if (run.fish.boss) run.bossDone = true;
        run.state = 'flying';
        run.t = 0;
        run.events.push('cast');
    }
    function startWait(run) {
        run.state = 'wait';
        run.t = 0;
        run.nibbles = Math.floor(run.rng() * 3);
        run.nextAt = range(run.rng, 1.3, 2.8) * weatherOf(run).wait;
        run.arriveAt = run.nextAt; // 물고기 그림자가 바늘에 닿는 때
        run.nibbleAge = 9;
    }
    function startReel(run) {
        run.state = 'reel';
        run.t = 0;
        run.startDist = 35 + 55 * run.castPower + (run.fish.boss ? 15 : 0);
        run.dist = run.startDist;
        run.tension = 30;
        run.slack = 0;
        run.surge = false;
        run.warn = false;
        run.phase = range(run.rng, 1.0, 1.8) * (weatherOf(run).calm || 1);
        if (run.perfect) {
            run.tension = 15;
            run.dist *= 0.85;
            run.events.push('perfect');
        }
        run.events.push('hook');
    }
    function finish(run, ok, reason) {
        let value = 0, bonus = 0;
        if (ok) {
            const base = fishValue(run, run.fish);
            bonus = Math.round(base * bonusRate(run));
            value = base + bonus;
            run.streak++;
            run.bait += run.fish.gift || 0;
            run.coins += value;
            run.score += value;
            run.catches[run.fish.id] = (run.catches[run.fish.id] || 0) + 1;
        } else run.streak = 0;
        run.result = { ok, reason, value, bonus, perfect: run.perfect, streak: run.streak, fish: run.fish };
        run.state = 'result';
        run.t = 0;
        run.events.push(ok ? 'catch' : reason === 'snap' ? 'snap' : 'miss', ...(ok ? [`got:${run.fish.id}`] : []));
    }
    // 버튼을 누른 순간
    function press(run) {
        if (run.state === 'aim') cast(run);
        else if (run.state === 'wait') finish(run, false, 'early');
        else if (run.state === 'bite') {
            run.perfect = run.t <= perfectWindow(run);
            startReel(run);
        }
        else if (run.state === 'result' && run.t >= RESULT_LOCK) next(run);
    }
    function next(run) {
        if (run.bait > 0) return toAim(run);
        if (run.coins >= run.quota) {
            run.state = 'upgrade';
            const pool = UPGRADES.map(u => u.id);
            run.offer = [];
            while (run.offer.length < 3) run.offer.push(pool.splice(Math.floor(run.rng() * pool.length), 1)[0]);
            run.events.push('clear');
        } else {
            run.state = 'over';
            run.events.push('over');
        }
    }
    function choose(run, id) {
        if (run.state !== 'upgrade' || !run.offer.includes(id)) return false;
        run.upgrades[id] = count(run, id) + 1;
        run.night++;
        startNight(run);
        return true;
    }
    function step(run, dt, holding) {
        run.t += dt;
        if (run.state === 'aim') {
            const p = (run.t % AIM_PERIOD) / AIM_PERIOD * 2;
            run.power = p <= 1 ? p : 2 - p;
        } else if (run.state === 'flying') {
            if (run.t >= FLY_TIME) { run.events.push('splash'); startWait(run); }
        } else if (run.state === 'wait') {
            run.nibbleAge += dt;
            if (run.t >= run.nextAt) {
                if (run.nibbles > 0) {
                    run.nibbles--;
                    run.nibbleAge = 0;
                    run.nextAt = run.t + range(run.rng, 0.7, 1.3);
                    run.events.push('nibble');
                } else {
                    run.state = 'bite';
                    run.t = 0;
                    run.events.push('bite');
                }
            }
        } else if (run.state === 'bite') {
            if (run.t > biteWindow(run)) finish(run, false, 'late');
        } else if (run.state === 'reel') {
            reelStep(run, dt, holding);
        }
    }
    function reelStep(run, dt, holding) {
        const str = strength(run, run.fish);
        run.phase -= dt;
        run.warn = !run.surge && run.phase < 0.4;
        if (run.phase <= 0) {
            run.surge = !run.surge;
            run.phase = run.surge ? range(run.rng, 0.6, 1.3) * (run.fish.surgeTime || 1)
                : range(run.rng, 1.1, 2.2) * (weatherOf(run).calm || 1);
            if (run.surge) run.events.push('surge');
        }
        if (holding) {
            run.tension += (run.surge ? 55 : 22) * str * dt;
            run.dist -= reelSpeed(run) * (run.surge ? 0.3 : 1) * dt;
        } else {
            run.tension -= 70 * dt;
            run.dist += (run.surge ? 7.5 : 2.5) * str * dt;
        }
        run.tension = Math.max(0, run.tension);
        run.slack = run.tension <= 0 ? run.slack + dt : 0;
        if (run.dist <= 0) { run.dist = 0; finish(run, true); }
        else if (run.tension >= maxTension(run)) finish(run, false, 'snap');
        else if (run.slack > 2.5 || run.dist > run.startDist + 40) finish(run, false, 'escape');
    }

    const api = { createRun, step, press, choose, maxTension, reelSpeed, biteWindow, baitMax, fishValue, strength, weatherOf, perfectWindow, bonusRate, isBossNight, bossFor, zoneOf, pickFish, RESULT_LOCK };
    if (typeof module !== 'undefined') module.exports = api;
    else root.OtterRules = api;
})(this);
