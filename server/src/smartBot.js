/**
 * Smart Auction Bot — plays exactly like a normal player account.
 *
 * Logs in via mobile number + PIN using environment variables (NO hardcoded credentials!)
 * and joins the room whose code is given in BOT_ROOM. It can join free AND paid rooms,
 * bids for its own claimed team, and is eligible for the winner ranking like anyone else.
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
const bidBrain = require('./bidBrain');
const { canLegallyBid, computeSmartMaxBid } = bidBrain;

const SERVER_URL = String(process.env.BOT_SERVER_URL || 'http://127.0.0.1:20100').replace(/\/+$/, '');
const BOT_MOBILE = String(process.env.BOT_MOBILE || '').trim();
const BOT_PIN = String(process.env.BOT_PIN || '').trim();
const BOT_ROOM = String(process.env.BOT_ROOM || '').trim().toUpperCase();
const BOT_TEAM = String(process.env.BOT_TEAM || '').trim().toUpperCase();

if (!BOT_MOBILE || !BOT_PIN || !BOT_ROOM) {
  console.error('Usage: BOT_MOBILE=<mobile> BOT_PIN=<pin> BOT_ROOM=<CODE> [BOT_TEAM=CSK] [BOT_SERVER_URL=http://127.0.0.1:20100] node src/smartBot.js');
  process.exit(1);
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
  if (!data.user.role) {
    throw new Error(`Login response has no role for account "${BOT_MOBILE}".`);
  }
  return data;
}

async function main() {
  console.log(`[SmartBot] Logging into ${SERVER_URL}...`);
  const { token, user } = await loginBot();
  console.log(`[SmartBot] Authenticated as "${user.name}" (${user.id})`);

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
      socket.emit('room:bid', { code: room.code, teamId: team.id, bidderName: user.name }, (ack) => {
        if (ack && ack.ok) {
          console.log(`[SmartBot] Bid ${nextBid} on ${room.currentPlayer.name} (${room.currentPlayer.role}) [cap=${maxBid}]`);
        } else if (ack?.reason) {
          console.log(`[SmartBot] Bid skipped: ${ack.reason}`);
        }
      });
    }, delayMs);
  }

  let joinTimer = null;

  function clearJoinTimer() {
    if (joinTimer) {
      clearTimeout(joinTimer);
      joinTimer = null;
    }
  }

  function scheduleJoinRetry(reason) {
    if (joinTimer) return;
    console.log(`[SmartBot] ${reason} Retrying room ${BOT_ROOM} in 5s...`);
    joinTimer = setTimeout(() => {
      joinTimer = null;
      tryJoin();
    }, 5000);
  }

  function tryJoin() {
    socket.emit('room:join', { code: BOT_ROOM, name: user.name, clientId: user.id, token }, (res) => {
      if (!res || !res.ok) {
        scheduleJoinRetry(`Could not join ${BOT_ROOM} (${res?.message || 'unknown error'}).`);
        return;
      }
      const room = res.room;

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
        scheduleJoinRetry('No open team available in the room yet.');
        return;
      }

      socket.emit('room:claim_team', { code: BOT_ROOM, teamId: pick.id, ownerName: user.name, clientId: user.id }, (cRes) => {
        if (!cRes || !cRes.ok) {
          scheduleJoinRetry(`Could not claim ${pick.code} (${cRes?.message || 'unknown error'}).`);
          return;
        }
        myTeamId = pick.id;
        console.log(`[SmartBot] Claimed ${pick.name} (${pick.code}) in room ${BOT_ROOM}!`);
      });
    });
  }

  socket.on('connect', () => {
    console.log(`[SmartBot] Connected! Joining room ${BOT_ROOM}...`);
    clearJoinTimer();
    tryJoin();
  });

  socket.on('room:update', (room) => {
    if (!room || room.code !== BOT_ROOM) return;
    if (room.status === 'COMPLETED') {
      clearBidTimer();
      clearJoinTimer();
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
    clearJoinTimer();
    console.log(`[SmartBot] Disconnected (${reason})`);
  });
}

main().catch((err) => {
  console.error('[SmartBot] Fatal:', err.message);
  process.exit(1);
});
