/**
 * Bid Brain — shared valuation logic for every auto-bidder.
 *
 * Extracted from smartBot.js so both the standalone SmartBot script AND the in-room
 * "Winning Bot" (auto-bid) engine use exactly the same maths.
 *
 * Modes:
 *   WIN   → bid the legal maximum (never exceed the minimum-squad reserve)
 *   SMART → bid only when the player is a genuine upgrade, using a disciplined ceiling
 */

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

function getMinBase(rules) {
  return rules?.currencyMode === 'LAKHS' ? 50 : Math.max(10, Number(rules?.customIncrement) || 50);
}

function getMinReserve(rules, squadCountAfter) {
  const minReq = Number(rules?.minSquad) || 15;
  const remainingMin = Math.max(0, minReq - squadCountAfter);
  return remainingMin * getMinBase(rules);
}

function countPending(room) {
  if (Number(room?.counts?.upcoming) > 0) return Number(room.counts.upcoming);
  const players = Array.isArray(room?.players) ? room.players : [];
  return players.filter((p) => p.status === 'PENDING').length;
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

/** SMART: bid only for genuine upgrades, with a disciplined ceiling. */
function computeSmartMaxBid(room, team) {
  const player = room.currentPlayer;
  if (!player) return 0;

  const rules = room.rules || {};
  const mode = room.mode || 'MEGA';
  const minReq = Number(rules.minSquad) || (mode === 'SPRINT_5' ? 5 : mode === 'CLASSIC_11' ? 11 : 15);
  const totalPurse = Number(rules.purse) || 12000;
  const minBase = getMinBase(rules);
  const squad = Array.isArray(team.players) ? team.players : [];

  const slotsNeededForMin = Math.max(0, minReq - squad.length);
  const remainingPending = countPending(room);
  const fairPerSlot = totalPurse / Math.max(1, minReq);

  const pScore = computePlayerStatScore(player);
  const basePrice = player.basePrice || minBase;
  const expectedPrice = Math.max(basePrice, fairPerSlot * (pScore / 82));
  // Hard ceiling: never spend purse that is still needed to fill the remaining minimum squad
  const hardCap = Math.max(basePrice, team.purse - getMinReserve(rules, squad.length + 1));

  // ── PRIORITY 1: QUALIFICATION ─────────────────────────────────────────────
  if (slotsNeededForMin > 0) {
    const runningOut = remainingPending <= slotsNeededForMin * 2.2 || slotsNeededForMin <= 2;
    if (runningOut) {
      return Math.floor(Math.min(hardCap, Math.max(basePrice, expectedPrice * 2.2)));
    }
    const perSlotBudget = team.purse / Math.max(1, slotsNeededForMin);
    const fair = Math.max(basePrice, perSlotBudget * 1.15);
    const premium = pScore >= 86 ? 1.2 : 1.05;
    return Math.floor(Math.min(hardCap, Math.max(basePrice, Math.max(fair, expectedPrice * premium))));
  }

  // ── PRIORITY 2: BUY ONLY GENUINE UPGRADES ─────────────────────────────────
  const before = scoreSquad(squad, rules, mode, team.purse);
  const simulatedBuy = { ...player, soldPrice: expectedPrice };
  const after = scoreSquad([...squad, simulatedBuy], rules, mode, Math.max(0, team.purse - expectedPrice));
  const deltaOverall = after.overall - before.overall;
  const deltaStats = after.statsScore - before.statsScore;
  const deltaBalance = after.balance - before.balance;
  const deltaChemistry = after.chemistry - before.chemistry;

  const osUsed = squad.filter((p) => p.overseas).length;
  const osLeft = Math.max(0, (Number(rules.maxOverseas) || 8) - osUsed);
  if (player.overseas && osLeft === 0) return 0;

  if (deltaOverall <= 0 && deltaStats <= 0.4 && deltaBalance <= 0 && deltaChemistry <= 0) return 0;

  let factor = 0.9;
  if (deltaOverall >= 2 || deltaStats >= 1.6) factor = 1.30;
  else if (deltaOverall >= 1 || deltaStats >= 0.8) factor = 1.15;
  else factor = 1.0;
  if (deltaBalance >= 15) factor += 0.20;
  if (deltaChemistry >= 20) factor += 0.10;

  return Math.floor(Math.min(hardCap, expectedPrice * factor));
}

/** WIN: the absolute amount the team may legally bid for this player. */
function computeWinMaxBid(room, team) {
  const player = room.currentPlayer;
  if (!player) return 0;
  const rules = room.rules || {};
  const squad = Array.isArray(team.players) ? team.players : [];
  const ceiling = team.purse - getMinReserve(rules, squad.length + 1);
  if (ceiling < getMinBase(rules)) return 0;
  return Math.floor(ceiling);
}

/** Share of the pool treated as the "elite tier" that WIN mode actively hunts. */
const ELITE_TIER_FRACTION = 0.2;

function getEliteCutoff(room) {
  const players = Array.isArray(room?.players) ? room.players : [];
  if (players.length === 0) return Infinity;
  const scores = players.map((p) => computePlayerStatScore(p)).sort((a, b) => b - a);
  const idx = Math.max(0, Math.min(scores.length - 1, Math.floor(scores.length * ELITE_TIER_FRACTION)));
  return scores[idx];
}

/** True when this player belongs to the pool's elite tier (best players). */
function isEliteTarget(room, player) {
  if (!player) return false;
  const players = Array.isArray(room?.players) ? room.players : [];
  if (players.length <= 5) return true;
  return computePlayerStatScore(player) >= getEliteCutoff(room);
}

/** Single entry point used by the in-room auto-bid engine. */
function computeMaxBid(room, team, mode) {
  return String(mode).toUpperCase() === 'WIN'
    ? computeWinMaxBid(room, team)
    : computeSmartMaxBid(room, team);
}

module.exports = {
  hasTrait,
  computePlayerStatScore,
  scoreSquad,
  getMinBase,
  getMinReserve,
  canLegallyBid,
  computeSmartMaxBid,
  computeWinMaxBid,
  getEliteCutoff,
  isEliteTarget,
  computeMaxBid,
};
