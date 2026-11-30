"""Monte Carlo boss-fight model (estimates, not the game). Seeded. python sim_boss.py [runs]
Reads probe_base.json (single-target DPS, HP, armour per player, from the repo's own
progression run) and plays the three new bosses act by act. Everything in P / ARCH / LEARN is
an assumption to be replaced by playtest telemetry; boss_knobs.json holds the game knobs."""
import json, math, os, random, statistics as st, sys

HERE = os.path.dirname(os.path.abspath(__file__))
DT = 0.5
BLEED, REVIVE, REVIVE_HP = 20.0, 3.0, 0.3
WAVES = {"foster": 10, "listener": 20, "understudy": 25}

# Skill assumptions: chance per cast per threatened AVERAGE player to be hit: (first time, floor)
P = {"strike": (.35, .10), "halo": (.45, .14), "encore": (.30, .09), "bow": (.38, .11),
     "click": (.45, .16), "bite_dark": (.55, .25), "bolts": (.40, .16), "shell": (.50, .22),
     "late": (.55, .22), "wire": (.55, .20), "dish": (.60, .28), "body": (.30, .10),
     "devour": (.18, .03), "basic": (.16, .085), "hollow": (.40, .16)}
# first/floor multiply the numbers above; up = share of time shooting (PlayerArchetype.uptime);
# adds = share of an add's bite that lands; kill = adds one player can pop a second;
# delay = seconds before someone starts a revive; bait = Click wall-stun skill
ARCH = {"novice": dict(first=1.5, floor=2.0, up=.70, adds=.85, kill=1.4, delay=4.0, bait=.6),
        "average": dict(first=1.0, floor=1.0, up=.85, adds=.50, kill=2.4, delay=2.5, bait=1.0),
        "expert": dict(first=.50, floor=.35, up=.95, adds=.24, kill=3.6, delay=1.5, bait=1.5)}
LEARN = 0.83  # share of the gap to the floor that is left after each further attempt
BOSS = json.load(open(os.path.join(HERE, "boss_knobs.json"))) if os.path.exists(os.path.join(HERE, "boss_knobs.json")) else {}


def hit(key, arch, k):
    a, b = P[key]
    s = ARCH[arch]
    fl = b * s["floor"]
    fr = max(a * s["first"], fl)
    return min(.92, fl + (fr - fl) * LEARN ** (k - 1))


def arch_by_acc(p):
    return {0.4: "novice", 0.6: "average", 0.8: "expert"}[round(p["acc"], 1)]


def players_of(b):
    out = []
    for p in b["per"]:
        dps = (p["gun"] * (1 + b["rate"]) + p["pet"]) * (1 + b["hex"])
        out.append(dict(dps=dps, hp=p["hp"], max=p["hp"], taken=p["taken"], regen=p["regen"], rev=p["revive"],
                        arch=arch_by_acc(p), down=0, out=False, bleed=0., prog=0., sh=0., siphon=p["siphon"],
                        ser=p["ser"], mend=p["mend"], pet=p["pet"] * (1 + b["hex"]), hex=b["hex"], delay=0., reviving=False, guard=False))
    return out


class Fight:
    def __init__(s, boss, team, k, rng, knobs=None, dps_mul=1., hit_mul=1., floor_on=True, skip=(), tempest=0., tough=1., noise=True):
        kn = knobs or BOSS
        s.B, s.G, s.boss = kn[boss], kn["global"], boss
        s.pl = [dict(p) for p in team]
        s.n, s.k, s.r = len(team), k, rng
        if noise:  # this team, this evening: form varies run to run
            hit_mul *= math.exp(rng.gauss(0, .32))
            dps_mul *= math.exp(rng.gauss(0, .18))
        dps_mul /= tough
        s.revives = 0
        s.raw = {}
        s.dm, s.hm, s.floor_on, s.skip, s.tmp = dps_mul, hit_mul, floor_on, skip, tempest
        s.total = s.B["hp2"] * s.G["hp_scale"][boss][s.n - 1]
        s.t = s.vuln = s.dish = s.shield = 0.
        s.dishkind = 0
        s.addhp, s.adds_killed = s.B["add_hp"], 0.
        s.downs = s.devoured = s.interrupts = s.pulls = 0
        s.share, s.cause, s.uses, s.actt = {}, {}, {}, []
        s.hex = team[0]["hex"]
        s.petshare = sum(p["pet"] for p in team) / max(1., sum(p["dps"] for p in team))
        s.mercy, s.lost, s.act = True, False, 0.
        s.team_ser = any(p["ser"] for p in s.pl)
        s.adds = s.B["opening_adds"] * s.G["add_scale"][s.n - 1]
        s.late_mul = s.G["crowd_dmg"][s.n - 1]
        s.cap = min(32, 8 + 3 * s.n)

    def alive(s):
        return [p for p in s.pl if not p["down"] and not p["out"]]

    def dmg(s, p, base, pct, cause):
        if p["down"] or p["out"] or s.lost:
            return
        d = base * p["taken"]
        if s.floor_on:  # the floor: a share of max health that only half the armour reduces
            d = max(d, pct * p["max"] * math.sqrt(p["taken"]))
        d *= s.late_mul
        s.raw[cause] = s.raw.get(cause, 0.) + d / p["taken"]
        a = min(d, p["sh"])
        p["sh"] -= a
        p["hp"] -= d - a
        if p["hp"] <= 0:
            s.kill(p, cause)

    def kill(s, p, cause):
        if s.team_ser and not p["guard"]:
            p["guard"] = True
            p["hp"], p["sh"] = .4 * p["max"], .75 * p["max"]
            return
        p["down"], p["hp"], p["prog"] = 1, 0, 0.
        p["times"] = p.get("times", 0) + 1
        p["bleed"] = max(8., BLEED - s.G["bleed_fatigue"] * (p["times"] - 1)) - (5 if cause == "pull" else 0)
        p["delay"] = s.r.expovariate(1 / ARCH[p["arch"]]["delay"]) + (1.5 if cause == "pull" else 0)
        s.downs += 1
        s.cause[cause] = s.cause.get(cause, 0) + 1
        if not s.alive():
            s.lost = True

    def ph(s, key, p):
        return min(.95, hit(key, p["arch"], s.k) * s.hm * (2.0 if p["reviving"] else 1.))

    def tick(s, up, taken=1., to_shield=False, basic=True, immune=False):
        s.t += DT
        s.vuln = max(0., s.vuln - DT)
        s.dish = max(0., s.dish - DT)
        team = s.alive()
        free = list(team)
        for p in s.pl:
            p["reviving"] = False
        for d in s.pl:
            if not d["down"] or d["out"]:
                continue
            d["delay"] -= DT
            if d["delay"] <= 0 and free:
                h = free.pop()
                h["reviving"] = True
                d["prog"] += DT * h["rev"]
                if d["prog"] >= REVIVE + s.G["revive_fatigue"] * max(0, s.revives - s.G["free_revives"]):
                    s.revives += 1
                    d["down"], d["hp"] = 0, s.B.get("revive_hp", REVIVE_HP) * d["max"]
            else:
                d["bleed"] -= DT
                if d["bleed"] <= 0:
                    d["down"], d["out"] = 0, True
        kills = 0.
        for p in team:
            if not p["reviving"]:
                kills += min(ARCH[p["arch"]]["kill"], p["dps"] * .6 / s.addhp) * DT * .6
        killed = min(s.adds, kills)
        s.adds -= killed
        s.adds_killed += killed
        load = 0. if kills <= 0 else killed / kills * .6
        tot = 0.
        ve = 2.0 / (1 + s.hex) if s.vuln > 0 else 1.
        ve = min(ve, 1.5)
        for p in team:
            u = ARCH[p["arch"]]["up"] * up * (0. if p["reviving"] else 1.)
            out = p["dps"] * s.dm * u * DT * (1 - load) * s.r.uniform(.85, 1.15)
            tot += out
            if p["siphon"]:
                p["sh"] = min(.75 * p["max"], p["sh"] + out * p["siphon"])
            p["hp"] = min(p["max"], p["hp"] + (p["regen"] + p["mend"] * .7 * p["max"] / 8.) * DT)
        if to_shield:
            s.shield -= tot * (1 - .5 * s.petshare)
        elif not immune:
            tot += s.tmp * s.total * DT
            s.act -= tot * taken * ve * (.7 if s.dish > 0 and s.dishkind == 1 else 1.)
        if s.t > 480:
            s.act -= .01 * s.total * DT
        rate = s.adds * s.B["add_dps"]
        if team and rate > 0:
            for p in team:
                s.dmg(p, rate * s.G["add_bite"][s.n - 1] * ARCH[p["arch"]]["adds"] / len(team) * DT * s.hm, 0, "adds")
        team = s.alive()
        if basic and team and not s.lost:
            b, p = s.B["basic"], s.r.choice(team)
            if s.r.random() < s.ph("basic", p) * DT / b["every"] * (1.3 if s.dish > 0 else 1.) * s.G["basic_rate"][s.n - 1]:
                s.dmg(p, b["dmg"], b["pct"], "basic")

    def run(s, name, secs, up, **kw):
        for _ in range(max(1, int(round(secs / DT)))):
            if s.lost:
                return
            s.tick(up, **kw)
            s.share[name] = s.share.get(name, 0) + DT

    def each(s, key, dmg, pct, cause, who=None, mul=1.):
        for p in list(s.alive() if who is None else who):
            if not (p["down"] or p["out"] or s.lost) and s.r.random() < s.ph(key, p) * mul:
                s.dmg(p, dmg, pct, cause)

    def spawn(s, c):
        s.adds = min(s.adds + c, max(s.adds, s.cap + 4))

    def stun(s, secs, method):
        u = s.uses.get("v_" + method, 0)
        s.uses["v_" + method] = u + 1
        v = secs * (1., .6, .4)[min(u, 2)]
        s.vuln = max(s.vuln, v)
        return v

    def pick(s, c=1):
        a = s.alive()
        return s.r.sample(a, min(c, len(a)))

    def do(s, a):
        if a in s.skip:
            s.run("gap", 1., 1.)
            return
        getattr(s, "a_" + a.split("@")[0])(a)
        s.uses[a] = s.uses.get(a, 0) + 1

    def a_strike(s, a, key="strike", warn=2.0):
        D = s.B["dmg"]
        s.run(a, warn, .45, basic=False)
        s.each(key, D["strike"], D["pct"], a)
        if s.n >= 4 and not s.lost:  # follow-up strike on the biggest knot of players
            s.run(a, 1.6, .6, basic=False)
            s.each("strike", D["strike"] * .8, D["pct"] * .8, a, who=s.pick(s.n // 2))
        s.run(a, 1.0, .85, basic=False)

    def a_halo(s, a):
        s.a_strike(a, "halo", 2.2)

    def a_bow(s, a):
        s.a_strike(a, "bow", 2.4)

    def a_encore(s, a):
        D = s.B["dmg"]
        s.run(a, 4.0, .6, basic=False)
        for _ in range(4):
            s.run(a, 1.6, .5, basic=False)
            s.each("encore", D["strike"], D["pct"], a)
        s.run(a, 1.5, .8, basic=False)

    def a_pull(s, a):
        m = float(a.split("@")[1])
        s.pulls += 1
        s.run("pull", 2.0, .5, basic=False)
        thr = s.B["interrupt"] * s.G["hp_scale"][s.boss][s.n - 1]
        mf = {.85: .6, 1.: 1., 1.2: 1.35}[m]
        doom = {}
        for p in s.alive():
            if s.r.random() < s.ph("devour", p) * mf * (1.25 if s.adds > 6 else 1.):
                doom[id(p)] = s.r.uniform(1.8, 4.)
        dealt, cut = 0., False
        commit = .38 + (.22 if s.k > 1 else 0) + (.1 if s.k > 3 else 0)
        for i in range(8):
            if s.lost:
                return
            was = s.act
            s.tick(commit, basic=False)
            s.share["pull"] = s.share.get("pull", 0) + DT
            dealt += max(0., was - s.act)
            for p in s.alive():
                if doom.get(id(p), 99) <= (i + 1) * DT:
                    del doom[id(p)]
                    if s.n == 1 and s.mercy and s.boss == "listener":
                        s.mercy = False
                        p["hp"] = min(p["hp"], .2 * p["max"])
                        continue
                    s.devoured += 1
                    s.kill(p, "pull")
                    if s.boss == "listener":
                        doom = {}
            if dealt >= thr:
                s.interrupts += 1
                cut = True
                break
        if s.lost:
            return
        if cut:
            s.vuln = max(s.vuln, 3.)
        else:
            s.stun(3., "pull")
        s.run("pull", 3., .9, basic=False)

    def a_click(s, a):
        D = s.B["dmg"]
        s.run(a, 2., .9, taken=.75, basic=False)
        for _ in range(2 if s.n == 1 else 3):
            if s.lost:
                return
            s.run(a, 1.2, .75, taken=.75, basic=False)
            who = s.pick()
            if s.lost or not who:
                return
            s.each("click", D["click"], D["pct"] * .9, a, who=who + [p for p in s.pick(max(0, s.n // 3)) if p is not who[0]])
            if s.lost:
                return
            bait = min(.85, (.28 + .4 * (1 - LEARN ** (s.k - 1))) * ARCH[who[0]["arch"]]["bait"])
            if s.r.random() < bait:
                s.run(a, s.stun(4.5 if s.n == 1 else 3.5, "click"), 1., basic=False)
            else:
                s.run(a, 2.0, .8, basic=False)

    def a_shield(s, a):
        again = s.uses.get("shield_n", 0)
        s.uses["shield_n"] = again + 1
        s.shield = s.B["shield"] * s.G["hp_scale"][s.boss][s.n - 1] * (s.B.get("shield2", 1.) if again else 1.)
        el = every = 0.
        calls = math.ceil(1.5 + 1.25 * s.n)
        hollow = s.B.get("hollow", False)
        s.run("shield", 1.0, 0., immune=True, basic=False)
        while s.shield > 0 and not s.lost:
            if every <= 0:
                s.adds = max(s.adds, min(s.cap, s.adds + calls))
                every = 2.5 if s.n > 1 else 2.5
            every -= DT * (1. if s.n == 1 else min(1.8, 1 + .2 * int(el / 8)))
            el += DT
            eff = .80 * (.80 if s.B.get("rotating") else 1.) * (.85 if hollow else 1.) * (2. if el > 40 else 1.)
            s.tick(eff, to_shield=True, basic=False)
            s.share["shield"] = s.share.get("shield", 0) + DT
            if hollow and s.alive() and el % 4 < DT:
                s.each("hollow", 35, .14, "hollow", who=s.pick(), mul=.6)
            if el >= 60:
                break
        s.adds *= .5
        s.uses["shield_secs"] = s.uses.get("shield_secs", 0) + el
        s.vuln = max(s.vuln, 4.)
        s.run("shield", 4., 1., basic=False)

    def a_hold(s, a):
        D = s.B["dmg"]
        s.run(a, 1., .7, basic=False)
        s.run(a, 3., .7, taken=1.4, basic=False)
        s.run(a, .6, .5, basic=False)
        for p in s.alive():
            nb = 15 * (.9 if s.k == 1 else .65) * (.6 if s.n == 1 else 1.)
            h = sum(s.r.random() < s.ph("bolts", p) for _ in range(int(nb / 3)))
            if h:
                s.dmg(p, h * D["bolt"], h * D["pct"] * .25, a)
        s.run(a, 1.2, .6, basic=False)

    def a_blackout(s, a):
        D = s.B["dmg"]
        s.run(a, 1.5, .5, basic=False)
        for _ in range(3 if s.n == 1 else 4):
            s.run(a, 3., .55, taken=1.1, basic=False)
            if s.n >= 4:
                s.spawn(1.5)
            s.each("bite_dark", D["bite"], D["pct"] * .7, a, who=s.pick())

    def a_shell(s, a):
        s.spawn(3 if s.n == 1 else 8 if s.n < 6 else 12)
        s.run(a, 7.8, 0., immune=True, basic=False)
        if s.lost:
            return
        wrong = st.mean(s.ph("shell", p) for p in s.alive())
        if s.r.random() > wrong:
            s.run(a, s.stun(4., "shell"), 1., basic=False)
        else:
            s.spawn(6)
            s.run(a, 1., .5, basic=False)
            s.each("strike", 35, .24, a)
            s.run(a, 1., .6, basic=False)

    def a_supper(s, a):
        s.spawn(2)
        s.run(a, 2., .6, basic=False)
        s.run(a, 6., .6, taken=.6, basic=False)
        if s.lost:
            return
        if s.r.random() > st.mean(s.ph("dish", p) for p in s.alive()):
            if s.r.random() < .4:
                s.run(a, s.stun(3., "supper"), 1., basic=False)
        else:
            s.dish, s.dishkind = 20., s.r.choice([0, 1])

    def a_heart(s, a):
        D = s.B["dmg"]
        s.run(a, 2.5, 0., immune=True, basic=False)
        up = (.42, .54, .62)[min(2, s.k - 1)]
        while s.act > 0 and not s.lost:
            for _ in range(3):
                if s.act <= 0 or s.lost:
                    break
                s.run(a, 4.5, up, taken=1.25, basic=False)
                s.each("body", D["strike"] * .7, D["pct"] * .7, a)
            if s.act <= 0 or s.lost:
                break
            s.spawn(4)
            s.run("heart rest", 8., .8)

    def a_late(s, a):
        s.run(a, 2.5, .8, basic=False)
        for _ in range(3):
            s.run(a, 4., .7)
            s.each("late", 35, s.B["dmg"]["pct"] * .6, a, mul=1. if s.n <= 4 else .8)

    def a_wire(s, a):
        s.run(a, 1.2, .7)
        for _ in range(3):
            s.run(a, 4., .68)
            s.adds = max(0., s.adds - 4)
            if s.n > 1:
                s.each("wire", 22, s.B["dmg"]["pct"] * .35, a)

    def play(s):
        B = s.B
        for i, act in enumerate(B["acts"]):
            s.act, t0, bag, last = s.total * act["share"], s.t, [], None
            s.pending = list(act.get("open", []))
            while (s.act > 0 or s.t - t0 < 6. or (s.pending and B.get("must_open", True))) and not s.lost:
                over = s.t - B["target"] * 1.5
                gap = act["gap"] + (.5 if s.n == 1 else 0)
                if over > 0:
                    gap *= max(.6, 1 - .1 * int(over / 20))
                if s.pending:
                    a = s.pending.pop(0)
                else:
                    s.run("gap", gap, 1.)
                    if s.lost or (s.act <= 0 and s.t - t0 >= 6):
                        break
                    if not bag:
                        bag = list(act["bag"])
                        s.r.shuffle(bag)
                        if len(bag) > 1 and bag[0] == last:
                            bag.append(bag.pop(0))
                    a = bag.pop(0)
                last = a
                s.do(a)
                if s.t > 900:
                    s.lost = True
            s.actt.append(s.t - t0)
            if s.lost:
                return False
            if i + 1 < len(B["acts"]):
                s.spawn(act.get("adds", 0) * s.G["add_scale"][s.n - 1])
                s.run("gate", 2.5, .3, immune=True, basic=False)
        return not s.lost


_cache = {}


def teams_for(boss, name, n, path):
    key = os.path.join(HERE, path)
    if key not in _cache:
        _cache[key] = json.load(open(key))
    rows = []
    for t in _cache[key]["teams"]:
        if t["id"] == name and t["n"] == n:
            b = t["rows"][WAVES[boss] - 1]["boss"]
            mods = [r["mods"] for r in _cache[key]["waves"]["%d_%d" % (t["seed"], n)] if r["w"] == WAVES[boss]][0]
            # boss modifier policy: Tough x1.15 HP, Armored x0.85 taken, Frenzied x1.15 taken
            b["tough"] = (1.15 if "Tough" in mods else 1.) / (.85 if "Armored" in mods else 1.) / (1.15 if "Frenzied" in mods else 1.)
            rows.append(b)
    return rows


def batch(boss, name, n, k, runs=300, path="probe_nododge.json", seed=1, **kw):
    raw = teams_for(boss, name, n, path)
    teams = [players_of(b) for b in raw]
    rng = random.Random(seed * 1000003 + WAVES[boss] * 1009 + n * 31 + k)
    w = ints = pulls = 0
    L, LW, D, DV, ak, acts, ss = [], [], [], [], [], [], []
    share, cause, rawd = {}, {}, {}
    for r in range(runs):
        j = r % len(teams)
        f = Fight(boss, teams[j], k, rng, tempest=raw[j]["tempest"], tough=raw[j]["tough"], **kw)
        ok = f.play()
        w += ok
        L.append(f.t)
        D.append(f.downs)
        DV.append(f.devoured)
        ak.append(f.adds_killed)
        for a, b in f.raw.items():
            rawd[a] = rawd.get(a, 0.) + b
        if ok:
            LW.append(f.t)
            acts.append(f.actt)
        if f.uses.get("shield_n"):
            ss.append(f.uses.get("shield_secs", 0) / f.uses["shield_n"])
        ints += f.interrupts
        pulls += f.pulls
        for a, b in f.share.items():
            share[a] = share.get(a, 0) + b
        for a, b in f.cause.items():
            cause[a] = cause.get(a, 0) + b
    tot, tc = sum(share.values()), sum(cause.values()) or 1
    secs = sum(L)
    return dict(raw={a: round(b / secs, 2) for a, b in rawd.items()}, win=w / runs, len=st.mean(LW) if LW else None, len_all=st.mean(L), downs=st.mean(D), dev=st.mean(DV),
                interrupt=ints / max(1, pulls), adds=st.mean(ak), shield=st.mean(ss) if ss else 0,
                share={a: round(b / tot, 3) for a, b in sorted(share.items(), key=lambda x: -x[1])},
                cause={a: round(b / tc, 3) for a, b in sorted(cause.items(), key=lambda x: -x[1])},
                acts=[round(st.mean(a[i] for a in acts), 1) for i in range(len(acts[0]))] if acts else [])


def main(R):
    for boss in ("foster", "listener", "understudy"):
        print("==", boss)
        for name in ("novice", "average", "expert", "mixed"):
            row = []
            for n in (1, 2, 3, 4, 6, 8):
                if name == "mixed" and n == 6:
                    continue
                a, b = batch(boss, name, n, 1, R), batch(boss, name, n, 5, R)
                row.append("%d: %d>%d%% %s/%ss dn %.1f>%.1f" % (n, round(a["win"] * 100), round(b["win"] * 100), a["len"] and round(a["len"]), b["len"] and round(b["len"]), a["downs"], b["downs"]))
            print(name.ljust(8), " | ".join(row))
        for k in (1, 5):
            a = batch(boss, "average", 2, k, R * 2)
            print("  duo k%d share" % k, a["share"], "cause", a["cause"], "int %.2f dev %.2f shield %.1fs acts %s" % (a["interrupt"], a["dev"], a["shield"], a["acts"]))


if __name__ == "__main__":
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 200)
