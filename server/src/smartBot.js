/**
 * Visible Smart Auction Bot (Free / Practice Rooms Only)
 *
 * Logs in via mobile number + PIN using environment variables (NO hardcoded credentials!),
 * strictly verifies that:
 *   1. The account's role is 'BOT' (so it is always visibly badged with [BOT] / BOT).
 *   2. The target room is a Free Practice room (isFreeRoom === true, entryFee === 0).
 *
 * Usage:
 *   BOT_SERVER_URL=http://127.0.0.1:20100 \
 *   BOT_MOBILE=<10-digit-bot-mobile> \
 *   BOT_PIN=<4-6-digit-pin> \
 *   BOT_ROOM=<ROOM_CODE> \
 *   BOT_TEAM=<optional preferred team code, e.g. CSK> \
 *   node src/smartBot.js
 */

const { io } = require('socket.io-client');

const SERVER_URL = String(process.env.BOT_SERVER_URL || 'http://127.0.0.1:20100').replace(/\/+$/, '');
const BOT_MOBILE = String(process.env.BOT_MOBILE || '').trim();
const BOT_PIN = String(process.env.BOT_PIN || '').trim();
const BOT_ROOM = String(process.env.BOT_ROOM || '').trim().toUpperCase();
const BOT_TEAM = String(process.env.BOT_TEAM || '').trim().toUpperCase();

if (!BOT_MOBILE || !BOT_PIN || !BOT_ROOM) {
  console.error('Usage: BOT_MOBILE=<mobile> BOT_PIN=<pin> BOT_ROOM=<CODE> [BOT_TEAM=CSK] [BOT_SERVER_URL=http://127.0.0.1:20100] node src/smartBot.js');
  process.exit(1);
}

function hasTrait(players, keyword) {
  const k = keyword.toLowerCase();
  return players.some(
    (p) => Array.isArray(p.traits) && p.traits.some((tr) => String(tr).toLowerCase().includes(k))
  );
}

function computePlayerStatScore(p) {
  const baseRating = Number(p.rating) || 75;
  const s = p.stats;
  if (!s || typeof s !== 'object') return baseRating;
  const m = Math.max(1, Number(s.m) || 15);
  const expBonus = Math.min(5, m / 35);
  let raw = baseRating;
  if (p.role === 'BOWL') {
    const wpm = (Number(s.w) || 0) / m;
    const econ = Number(s.econ) || 8.5;
    raw = 58 + Math.min(20, wpm * 12.5) + Math.min(18, Math.max(0, (10.2 - econ) * 5.6)) + expBonus;
  } else if (p.role === 'AR') {
    const rpm = (Number(s.r) || 0) / m;
    const wpm = (Number(s.w) || 0) / m;
    const sr = Number(s.sr) || 135;
    raw = 58 + Math.min(15, rpm * 0.55) + Math.min(15, wpm * 13.0) + Math.min(8, Math.max(0, (sr - 115) * 0.18)) + expBonus;
  } else {
    const rpm = (Number(s.r) || 0) / m;
    const sr = Number(s.sr) || 130;
    raw = 56 + Math.min(20, rpm * 0.58) + Math.min(20, Math.max(0, (sr - 110) * 0.34)) + expBonus;
  }
  const clamped = Math.max(55, Math.min(99, raw));
  return clamped * 0.4 + baseRating * 0.6;
}

function scoreSquad(players, rules, mode, purseLeft) {
  const minReq = Number(rules?.minSquad) || (mode === 'SPRINT_5' ? 5 : mode === 'CLASSIC_11' ? 11 : 15);
  const totalPurse = Number(rules?.purse) || 12000;
  const count = players.length;
  if (count === 0) return { overall: 0, statsScore: 0, balance: 0, valueScore: 0, chemistry: 0 };

  const bat = players.filter((p) => p.role === 'BAT').length;
  const bowl = players.filter((p) => p.role === 'BOWL').length;
  const ar = players.filter((p) => p.role === 'AR').length;
  const wk = players.filter((p) => p.role === 'WK').length;
  const overseas = players.filter((p) => p.overseas).length;
  const indianCount = count - overseas;

  const topCap = mode === 'SPRINT_5' ? 5 : 11;
  const statEntries = players.map((p) => ({ p, score: computePlayerStatScore(p) }));
  const topSlice = [...statEntries].sort((a, b) => b.score - a.score).slice(0, topCap);
  const statsScore = topSlice.reduce((s, x) => s + x.score, 0) / Math.max(1, topSlice.length);

  let balance = 0;
  if (wk >= 1) balance += 20;
  balance += bat >= (mode === 'SPRINT_5' ? 1 : 3) ? 22 : bat * 6;
  balance += bowl >= (mode === 'SPRINT_5' ? 1 : 3) ? 22 : bowl * 6;
  balance += ar >= (mode === 'SPRINT_5' ? 1 : 2) ? 16 : ar * 7;
  if (hasTrait(players, 'death')) balance += 5;
  if (hasTrait(players, 'powerplay bowler') || hasTrait(players, 'swing')) balance += 5;
  if (hasTrait(players, 'spin')) balance += 5;
  if (hasTrait(players, 'finish') || hasTrait(players, 'power hitter')) balance += 5;
  balance = Math.min(100, balance);

  const fairPerSlot = totalPurse / Math.max(1, minReq);
  const totalVal = statEntries.reduce((sum, { p, score }) => {
    const expected = Math.max(50, fairPerSlot * (score / 82));
    const paid = Math.max(1, Number(p.soldPrice) || Number(p.basePrice) || 50);
    const ratio = paid / expected;
    const v = ratio <= 1 ? Math.min(100, 88 + (1 - ratio) * 12) : Math.max(45, 88 - (ratio - 1) * 34);
    return sum + v;
  }, 0);
  const valueScore = Math.round(totalVal / count);

  let chemistry = 0;
  if (hasTrait(players, 'captain')) chemistry += 30;
  if (hasTrait(players, 'opener') || hasTrait(players, 'anchor')) chemistry += 25;
  if (indianCount >= 4 || indianCount / count >= 0.5) chemistry += 25;
  chemistry += count >= minReq ? 20 : Math.round((count / Math.max(1, minReq)) * 20);
  chemistry = Math.min(100, chemistry);

  const overall = Math.min(
    99,
    Math.round(statsScore * 0.4 + balance * 0.35 + valueScore * 0.15 + chemistry * 0.1)
  );
  return { overall, statsScore, balance, valueScore, chemistry, purseLeft };
}

function getMinReserve(rules, squadCountAfter) {
  const minReq = Number(rules?.minSquad) || 15;
  const remainingMin = Math.max(0, minReq - squadCountAfter);
  const minBase = rules?.currencyMode === 'LAKHS' ? 50 : Math.max(10, Number(rules?.customIncrement) || 50);
  return remainingMin * minBase;
}

function canLegallyBid(room, team, bidAmount) {
  const player = room.currentPlayer;
  if (!player || room.status !== 'LIVE') return false;
  if (room.currentHighestTeamId === team.id) return false;
  const players = Array.isArray(team.players) ? team.players : [];
  if (players.length >= room.rules.maxSquad) return false;
  if (player.overseas) {
    const osCount = players.filter((p) => p.overseas).length;
    if (osCount >= room.rules.maxOverseas) return false;
  }
  if (bidAmount > team.purse) return false;
  const reserve = getMinReserve(room.rules, players.length + 1);
  if (team.purse - bidAmount < reserve) return false;
  return true;
}

function computeSmartMaxBid(room, team) {
  const player = room.currentPlayer;
  if (!player) return 0;

  const rules = room.rules || {};
  const mode = room.mode || 'MEGA';
  const minReq = Number(rules.minSquad) || (mode === 'SPRINT_5' ? 5 : mode === 'CLASSIC_11' ? 11 : 15);
  const maxSquad = Number(rules.maxSquad) || 18;
  const totalPurse = Number(rules.purse) || 12000;
  const minBase = rules.currencyMode === 'LAKHS' ? 50 : Math.max(10, Number(rules.customIncrement) || 50);
  const squad = Array.isArray(team.players) ? team.players : [];

  const slotsNeededForMin = Math.max(0, minReq - squad.length);
  const slotsLeftForMax = Math.max(0, maxSquad - squad.length);
  const remainingPending = Number(room.counts?.upcoming) || 0;
  const fairPerSlot = totalPurse / Math.max(1, minReq);

  const pScore = computePlayerStatScore(player);
  const expectedPrice = Math.max(player.basePrice || minBase, fairPerSlot * (pScore / 82));

  // Hard qualification guard: if running out of lots before meeting minSquad, grab cheap players
  if (slotsNeededForMin > 0 && remainingPending <= slotsNeededForMin * 2.2) {
    if (player.basePrice <= Math.max(minBase * 2, team.purse / Math.max(1, slotsNeededForMin))) {
      return Math.min(team.purse - getMinReserve(rules, squad.length + 1), Math.max(player.basePrice, expectedPrice * 1.05));
    }
  }

  // After meeting minSquad, only chase clear upgrades to Top 11/Top 5 or missing specialists
  const before = scoreSquad(squad, rules, mode, team.purse);
  const simulatedBuy = { ...player, soldPrice: expectedPrice };
  const after = scoreSquad([...squad, simulatedBuy], rules, mode, Math.max(0, team.purse - expectedPrice));
  const deltaBalance = after.balance - before.balance;
  const deltaChemistry = after.chemistry - before.chemistry;
  const deltaStats = after.statsScore - before.statsScore;

  // Protect overseas quota for strong impact or missing specialist
  const osUsed = squad.filter((p) => p.overseas).length;
  const osLeft = Math.max(0, (Number(rules.maxOverseas) || 8) - osUsed);
  if (player.overseas && osLeft <= 2 && pScore < 82 && deltaBalance < 10) {
    return 0;
  }

  // Value multiplier based on genuine marginal gain to our squad evaluation
  let multiplier = 0.96;
  if (deltaStats > 1.2) multiplier += 0.14;
  else if (deltaStats > 0.4) multiplier += 0.07;
  else if (slotsNeededForMin === 0 && deltaBalance <= 0 && deltaChemistry <= 0) {
    // Already qualified and doesn't upgrade Top XI or fill a missing role/trait
    return 0;
  }

  if (deltaBalance >= 15) multiplier += 0.22; // critical missing role (e.g. first WK)
  else if (deltaBalance >= 5) multiplier += 0.10; // missing phase trait (death/spin/finisher/pp)

  if (deltaChemistry >= 20) multiplier += 0.16; // missing captain or opener/anchor
  else if (deltaChemistry >= 10) multiplier += 0.08;

  // Full-random pacing: keep reserve healthy while many slots remain
  const maxSpendThisLot = Math.max(
    player.basePrice || minBase,
    team.purse - getMinReserve(rules, squad.length + 1)
  );
  const budgetCap = expectedPrice * Math.min(1.32, Math.max(0.75, multiplier));

  // If still short of minSquad, don't blow >35% of remaining purse on a single non-elite lot
  const pacingCap = slotsNeededForMin >= 4 && pScore < 88
    ? Math.max(player.basePrice || minBase, (team.purse / Math.max(1, slotsNeededForMin)) * 2.1)
    : maxSpendThisLot;

  // Once minSquad is reached, stay disciplined to protect purseLeft tie-breaker
  if (slotsNeededForMin === 0 && slotsLeftForMax > 0) {
    return Math.min(maxSpendThisLot, expectedPrice * (deltaStats > 1.0 || deltaBalance > 0 ? 1.05 : 0.85));
  }

  return Math.floor(Math.min(maxSpendThisLot, budgetCap, pacingCap));
}

async function loginBot() {
  const res = await fetch(`${SERVER_URL}/api/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ identifier: BOT_MOBILE, pin: BOT_PIN }),
  });
  const data = await res.json();
  if (!res.ok || !data.ok || !data.token || !data.user) {
    throw new Error(data.message || `Login failed (${res.status})`);
  }
  if (data.user.role !== 'BOT') {
    throw new Error(
      `Account role is '${data.user.role}'. For fairness & transparency, an Admin must set this account's role to 'BOT' first.`
    );
  }
  return data;
}

async function main() {
  console.log(`[SmartBot] Logging into ${SERVER_URL} as visible BOT...`);
  const { token, user } = await loginBot();
  console.log(`[SmartBot] Authenticated as "${user.name}" [BOT] (${user.id})`);

  const socket = io(SERVER_URL, {
    auth: { token },
    transports: ['websocket', 'polling'],
  });

  let myTeamId = null;
  let bidTimer = null;
  let lastLotKey = null;

  function clearBidTimer() {
    if (bidTimer) {
      clearTimeout(bidTimer);
      bidTimer = null;
    }
  }

  function considerBid(room) {
    clearBidTimer();
    if (!room || room.status !== 'LIVE' || !room.currentPlayer) return;
    if (!room.isFreeRoom && Number(room.entryFee || 0) > 0) {
      console.error('[SmartBot] Refusing to bid in a paid room! Disconnecting.');
      socket.disconnect();
      return;
    }

    const team = (room.teams || []).find((t) => t.ownerClientId === user.id || (myTeamId && t.id === myTeamId));
    if (!team) return;
    myTeamId = team.id;

    const nextBid = Number(room.nextBidAmount) || 0;
    if (!canLegallyBid(room, team, nextBid)) return;

    const maxBid = computeSmartMaxBid(room, team);
    if (nextBid > maxBid) return;

    const lotKey = `${room.currentPlayer.id}:${room.currentBid}:${room.currentHighestTeamId || 'none'}`;
    if (lastLotKey === lotKey) return;
    lastLotKey = lotKey;

    const delayMs = 1200 + Math.floor(Math.random() * 1400);
    bidTimer = setTimeout(() => {
      bidTimer = null;
      socket.emit('room:bid', { code: room.code, teamId: team.id, bidderName: `${user.name} [BOT]` }, (ack) => {
        if (ack && ack.ok) {
          console.log(`[SmartBot] Bid ${nextBid} on ${room.currentPlayer.name} (${room.currentPlayer.role}) [cap=${maxBid}]`);
        } else if (ack?.reason) {
          console.log(`[SmartBot] Bid skipped: ${ack.reason}`);
        }
      });
    }, delayMs);
  }

  socket.on('connect', () => {
    console.log(`[SmartBot] Connected! Joining room ${BOT_ROOM}...`);
    socket.emit('room:join', { code: BOT_ROOM, name: `${user.name} [BOT]`, clientId: user.id, token }, (res) => {
      if (!res || !res.ok) {
        console.error(`[SmartBot] Failed to join ${BOT_ROOM}: ${res?.message || 'unknown error'}`);
        socket.disconnect();
        process.exit(1);
      }
      const room = res.room;
      if (!room.isFreeRoom && Number(room.entryFee || 0) > 0) {
        console.error(`[SmartBot] Room ${BOT_ROOM} has entryFee=${room.entryFee}. BOT only joins FREE practice rooms!`);
        socket.disconnect();
        process.exit(1);
      }

      const already = (room.teams || []).find((t) => t.ownerClientId === user.id);
      if (already) {
        myTeamId = already.id;
        console.log(`[SmartBot] Already owns ${already.code} in ${BOT_ROOM}`);
        considerBid(room);
        return;
      }

      const openTeams = (room.teams || []).filter((t) => !t.ownerClientId);
      const preferred = BOT_TEAM ? openTeams.find((t) => t.code === BOT_TEAM) : null;
      const pick = preferred || openTeams[0];
      if (!pick) {
        console.error('[SmartBot] No open team available in room.');
        socket.disconnect();
        process.exit(1);
      }

      socket.emit('room:claim_team', { code: BOT_ROOM, teamId: pick.id, ownerName: `${user.name} [BOT]`, clientId: user.id }, (cRes) => {
        if (!cRes || !cRes.ok) {
          console.error(`[SmartBot] Could not claim ${pick.code}: ${cRes?.message || 'unknown error'}`);
          socket.disconnect();
          process.exit(1);
        }
        myTeamId = pick.id;
        console.log(`[SmartBot] Claimed ${pick.name} (${pick.code}) visibly as [BOT] in FREE room ${BOT_ROOM}!`);
      });
    });
  });

  socket.on('room:update', (room) => {
    if (!room || room.code !== BOT_ROOM) return;
    if (room.status === 'COMPLETED') {
      clearBidTimer();
      console.log(`[SmartBot] Auction ${BOT_ROOM} COMPLETED!`);
      const myEval = (room.evaluations || []).find((e) => e.teamId === myTeamId);
      if (myEval) {
        console.log(`[SmartBot] Final Rank Score: ${myEval.overallScore} (${myEval.grade}) • Qualified: ${myEval.qualified}`);
      }
      socket.disconnect();
      process.exit(0);
    }
    considerBid(room);
  });

  socket.on('room:error', (err) => {
    console.warn(`[SmartBot] Room error: ${err?.message || JSON.stringify(err)}`);
  });

  socket.on('disconnect', (reason) => {
    clearBidTimer();
    console.log(`[SmartBot] Disconnected (${reason})`);
  });
}

main().catch((err) => {
  console.error('[SmartBot] Fatal:', err.message);
  process.exit(1);
});
