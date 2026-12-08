// Reef Chess engine: the rules of chess, move notation, game results and a computer player.
// One file, shared by Undertow's Reef Chess app (QML imports it as an ECMAScript module) and
// the browser version (loaded as <script type="module">). No dependencies.
//
// Squares are numbered 0..63 in FEN order: 0 = a8, 7 = h8, 56 = a1, 63 = h1.
// Pieces are FEN letters: "PNBRQK" white, "pnbrqk" black, "" empty.

export const START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
const FILES = "abcdefgh";

export function sqName(s) { return FILES[s & 7] + (8 - (s >> 3)); }
export function sqIndex(n) { return (8 - parseInt(n[1], 10)) * 8 + FILES.indexOf(n[0]); }
export function colorOf(p) { return p ? (p < "a" ? "w" : "b") : ""; }
function other(c) { return c === "w" ? "b" : "w"; }
function at(f, r) { return f >= 0 && f < 8 && r >= 0 && r < 8 ? r * 8 + f : -1; }

// ---------- positions ----------
export function fromFEN(fen) {
  const parts = String(fen).trim().split(/\s+/);
  const b = [];
  for (const ch of parts[0]) {
    if (ch === "/") continue;
    if (ch >= "1" && ch <= "8") { for (let i = 0; i < +ch; i++) b.push(""); }
    else if ("pnbrqkPNBRQK".indexOf(ch) >= 0) b.push(ch);
    else throw new Error("Bad FEN piece: " + ch);
  }
  if (b.length !== 64) throw new Error("Bad FEN: needs 64 squares");
  const castle = parts[2] && parts[2] !== "-" ? parts[2] : "";
  return { b: b, turn: parts[1] === "b" ? "b" : "w", castle: castle,
           ep: parts[3] && parts[3] !== "-" ? sqIndex(parts[3]) : -1,
           half: parseInt(parts[4] || "0", 10) || 0, full: parseInt(parts[5] || "1", 10) || 1 };
}
export function toFEN(s) {
  let out = "";
  for (let r = 0; r < 8; r++) {
    let empty = 0;
    for (let f = 0; f < 8; f++) {
      const p = s.b[r * 8 + f];
      if (!p) { empty++; continue; }
      if (empty) { out += empty; empty = 0; }
      out += p;
    }
    if (empty) out += empty;
    if (r < 7) out += "/";
  }
  return out + " " + s.turn + " " + (s.castle || "-") + " " + (s.ep >= 0 ? sqName(s.ep) : "-") + " " + s.half + " " + s.full;
}
// what makes two positions "the same" for the threefold-repetition rule
export function positionKey(s) { return toFEN(s).split(" ").slice(0, 4).join(" "); }

// ---------- attacks ----------
const KNIGHT = [[1, 2], [2, 1], [2, -1], [1, -2], [-1, -2], [-2, -1], [-2, 1], [-1, 2]];
const KING = [[1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1], [0, -1], [1, -1]];
const DIAG = [[1, 1], [1, -1], [-1, 1], [-1, -1]];
const ORTH = [[1, 0], [-1, 0], [0, 1], [0, -1]];

// is square sq attacked by colour `by`?
export function attacked(s, sq, by) {
  const b = s.b, f = sq & 7, r = sq >> 3, w = by === "w";
  // pawns: a white pawn attacks upward (towards rank 8 = smaller r)
  const pr = w ? r + 1 : r - 1, pawn = w ? "P" : "p";
  for (const df of [-1, 1]) { const t = at(f + df, pr); if (t >= 0 && b[t] === pawn) return true; }
  const knight = w ? "N" : "n", king = w ? "K" : "k";
  for (const d of KNIGHT) { const t = at(f + d[0], r + d[1]); if (t >= 0 && b[t] === knight) return true; }
  for (const d of KING) { const t = at(f + d[0], r + d[1]); if (t >= 0 && b[t] === king) return true; }
  const bishop = w ? "B" : "b", rook = w ? "R" : "r", queen = w ? "Q" : "q";
  for (const d of DIAG) {
    for (let k = 1; ; k++) {
      const t = at(f + d[0] * k, r + d[1] * k); if (t < 0) break;
      const p = b[t]; if (!p) continue;
      if (p === bishop || p === queen) return true;
      break;
    }
  }
  for (const d of ORTH) {
    for (let k = 1; ; k++) {
      const t = at(f + d[0] * k, r + d[1] * k); if (t < 0) break;
      const p = b[t]; if (!p) continue;
      if (p === rook || p === queen) return true;
      break;
    }
  }
  return false;
}
export function kingSquare(s, color) { return s.b.indexOf(color === "w" ? "K" : "k"); }
export function inCheck(s, color) {
  const k = kingSquare(s, color || s.turn);
  return k >= 0 && attacked(s, k, other(color || s.turn));
}

// ---------- moves ----------
// a move: {from, to, p: piece moved, cap: piece captured ("" if none), promo: piece promoted to ("" if none),
//          flag: "" | "double" | "ep" | "K" (castle king side) | "Q" (castle queen side)}
function pseudoMoves(s, capturesOnly) {
  const b = s.b, me = s.turn, out = [];
  const add = (from, to, flag) => {
    const p = b[from], cap = flag === "ep" ? (me === "w" ? "p" : "P") : b[to];
    if ((p === "P" && to < 8) || (p === "p" && to >= 56)) {
      for (const q of me === "w" ? "QRBN" : "qrbn") out.push({ from: from, to: to, p: p, cap: cap, promo: q, flag: "" });
    } else out.push({ from: from, to: to, p: p, cap: cap, promo: "", flag: flag || "" });
  };
  for (let sq = 0; sq < 64; sq++) {
    const p = b[sq];
    if (!p || colorOf(p) !== me) continue;
    const f = sq & 7, r = sq >> 3, t = p.toUpperCase();
    if (t === "P") {
      const dir = me === "w" ? -1 : 1, start = me === "w" ? 6 : 1;
      const one = at(f, r + dir);
      if (one >= 0 && !b[one] && (!capturesOnly || one < 8 || one >= 56)) {
        add(sq, one);
        const two = at(f, r + 2 * dir);
        if (!capturesOnly && r === start && !b[two]) add(sq, two, "double");
      }
      for (const df of [-1, 1]) {
        const c = at(f + df, r + dir);
        if (c < 0) continue;
        if (b[c] && colorOf(b[c]) !== me) add(sq, c);
        else if (c === s.ep) add(sq, c, "ep");
      }
    } else if (t === "N" || t === "K") {
      for (const d of t === "N" ? KNIGHT : KING) {
        const to = at(f + d[0], r + d[1]);
        if (to < 0) continue;
        if (!b[to] ? !capturesOnly : colorOf(b[to]) !== me) add(sq, to);
      }
      if (t === "K" && !capturesOnly) {
        const enemy = other(me);
        if (me === "w" && sq === 60) {
          if (s.castle.indexOf("K") >= 0 && b[63] === "R" && !b[61] && !b[62] &&
              !attacked(s, 60, enemy) && !attacked(s, 61, enemy) && !attacked(s, 62, enemy)) add(60, 62, "K");
          if (s.castle.indexOf("Q") >= 0 && b[56] === "R" && !b[59] && !b[58] && !b[57] &&
              !attacked(s, 60, enemy) && !attacked(s, 59, enemy) && !attacked(s, 58, enemy)) add(60, 58, "Q");
        } else if (me === "b" && sq === 4) {
          if (s.castle.indexOf("k") >= 0 && b[7] === "r" && !b[5] && !b[6] &&
              !attacked(s, 4, enemy) && !attacked(s, 5, enemy) && !attacked(s, 6, enemy)) add(4, 6, "K");
          if (s.castle.indexOf("q") >= 0 && b[0] === "r" && !b[3] && !b[2] && !b[1] &&
              !attacked(s, 4, enemy) && !attacked(s, 3, enemy) && !attacked(s, 2, enemy)) add(4, 2, "Q");
        }
      }
    } else {
      const dirs = t === "B" ? DIAG : t === "R" ? ORTH : DIAG.concat(ORTH);
      for (const d of dirs) {
        for (let k = 1; ; k++) {
          const to = at(f + d[0] * k, r + d[1] * k);
          if (to < 0) break;
          if (!b[to]) { if (!capturesOnly) add(sq, to); continue; }
          if (colorOf(b[to]) !== me) add(sq, to);
          break;
        }
      }
    }
  }
  return out;
}

export function makeMove(s, m) {
  const b = s.b.slice();
  b[m.to] = m.promo || m.p;
  b[m.from] = "";
  if (m.flag === "ep") b[(m.from >> 3) * 8 + (m.to & 7)] = "";
  if (m.flag === "K") { b[m.to - 1] = b[m.to + 1]; b[m.to + 1] = ""; }
  if (m.flag === "Q") { b[m.to + 1] = b[m.to - 2]; b[m.to - 2] = ""; }
  let c = s.castle;
  if (m.p === "K") c = c.replace("K", "").replace("Q", "");
  if (m.p === "k") c = c.replace("k", "").replace("q", "");
  for (const sq of [m.from, m.to]) {
    if (sq === 63) c = c.replace("K", "");
    if (sq === 56) c = c.replace("Q", "");
    if (sq === 7) c = c.replace("k", "");
    if (sq === 0) c = c.replace("q", "");
  }
  return { b: b, turn: other(s.turn), castle: c,
           ep: m.flag === "double" ? (m.from + m.to) >> 1 : -1,
           half: m.p === "P" || m.p === "p" || m.cap ? 0 : s.half + 1,
           full: s.turn === "b" ? s.full + 1 : s.full };
}

export function legalMoves(s) {
  const me = s.turn;
  return pseudoMoves(s, false).filter(m => !inCheck(makeMove(s, m), me));
}
export function uci(m) { return sqName(m.from) + sqName(m.to) + (m.promo ? m.promo.toLowerCase() : ""); }
export function findMove(s, text) {
  const t = String(text).trim().toLowerCase();
  const moves = legalMoves(s);
  for (const m of moves) if (uci(m) === t) return m;
  return null;
}

// Standard Algebraic Notation (Nf3, exd5, O-O, e8=Q+, Qxf7#)
export function san(s, m) {
  let out;
  if (m.flag === "K") out = "O-O";
  else if (m.flag === "Q") out = "O-O-O";
  else {
    const t = m.p.toUpperCase();
    const capture = m.cap ? "x" : "";
    if (t === "P") {
      out = (capture ? FILES[m.from & 7] + "x" : "") + sqName(m.to) + (m.promo ? "=" + m.promo.toUpperCase() : "");
    } else {
      const rivals = legalMoves(s).filter(o => o.p === m.p && o.to === m.to && o.from !== m.from);
      let dis = "";
      if (rivals.length) {
        const sameFile = rivals.some(o => (o.from & 7) === (m.from & 7));
        const sameRank = rivals.some(o => (o.from >> 3) === (m.from >> 3));
        if (!sameFile) dis = FILES[m.from & 7];
        else if (!sameRank) dis = String(8 - (m.from >> 3));
        else dis = sqName(m.from);
      }
      out = t + dis + capture + sqName(m.to);
    }
  }
  const after = makeMove(s, m);
  if (inCheck(after, after.turn)) out += legalMoves(after).length ? "+" : "#";
  return out;
}

// ---------- results ----------
function insufficient(s) {
  const rest = [];
  for (let sq = 0; sq < 64; sq++) {
    const p = s.b[sq];
    if (p && p !== "K" && p !== "k") rest.push({ p: p.toUpperCase(), sq: sq });
  }
  if (!rest.length) return true;
  if (rest.length === 1 && (rest[0].p === "N" || rest[0].p === "B")) return true;
  // only bishops, all on the same colour of square
  if (rest.every(x => x.p === "B")) {
    const shade = x => ((x.sq & 7) + (x.sq >> 3)) & 1;
    return rest.every(x => shade(x) === shade(rest[0]));
  }
  return false;
}
// keys: positionKey of every position so far (including this one), for repetition
// returns {over, result: "1-0" | "0-1" | "1/2-1/2" | "", reason}
export function gameStatus(s, keys) {
  const moves = legalMoves(s);
  if (!moves.length) {
    if (inCheck(s, s.turn)) return { over: true, result: s.turn === "w" ? "0-1" : "1-0", reason: "checkmate" };
    return { over: true, result: "1/2-1/2", reason: "stalemate" };
  }
  if (insufficient(s)) return { over: true, result: "1/2-1/2", reason: "insufficient" };
  if (s.half >= 100) return { over: true, result: "1/2-1/2", reason: "fifty" };
  if (keys) {
    const k = positionKey(s);
    let n = 0;
    for (const x of keys) if (x === k) n++;
    if (n >= 3) return { over: true, result: "1/2-1/2", reason: "repetition" };
  }
  return { over: false, result: "", reason: inCheck(s, s.turn) ? "check" : "" };
}

// ---------- the computer player ----------
const VALUE = { P: 100, N: 320, B: 330, R: 500, Q: 900, K: 0 };
// piece-square bonuses, worked out from simple ideas (centre control, pawn advances,
// rooks on the 7th, a sheltered king that comes out in the endgame), from White's side; r = 0 is rank 8
const PST = {};
(function buildTables() {
  const centre = (f, r) => 3.5 - Math.max(Math.abs(f - 3.5), Math.abs(r - 3.5));   // 0 (edge) .. 3 (centre)
  const tables = { P: [], N: [], B: [], R: [], Q: [], K: [], KE: [] };
  for (let r = 0; r < 8; r++) for (let f = 0; f < 8; f++) {
    const c = centre(f, r), adv = 6 - r;                 // pawn steps from its start (rank 2 = r 6)
    const middleFile = f === 3 || f === 4 ? 1 : f === 2 || f === 5 ? 0.5 : 0;
    tables.P.push(r === 0 || r === 7 ? 0 : adv * 6 + middleFile * adv * 4 + (adv >= 4 ? 15 * (adv - 3) : 0) - (r === 6 && middleFile === 1 ? 10 : 0));
    tables.N.push(c * 12 - 22);
    tables.B.push(c * 6 - 8 + (r === 7 ? -6 : 0));
    tables.R.push((r === 1 ? 18 : 0) + (f === 3 || f === 4 ? 6 : 0) - (f === 0 || f === 7 ? 3 : 0));
    tables.Q.push(c * 3 - 5);
    tables.K.push(r === 7 ? (f === 6 || f === 1 || f === 2 ? 25 : f === 4 || f === 3 ? 0 : 10) : r === 6 ? -10 : -30 - (6 - r) * 4);
    tables.KE.push(c * 10 - 15);
  }
  for (const k in tables) PST[k] = tables[k];
})();
function mirror(sq) { return ((7 - (sq >> 3)) * 8) + (sq & 7); }

// score from the side to move's point of view, in centipawns
export function evaluate(s) {
  let score = 0, material = 0, wb = 0, bb = 0;
  for (let sq = 0; sq < 64; sq++) { const p = s.b[sq]; if (p && p !== "K" && p !== "k" && p !== "P" && p !== "p") material += VALUE[p.toUpperCase()]; }
  const endgame = material <= 2600;
  for (let sq = 0; sq < 64; sq++) {
    const p = s.b[sq];
    if (!p) continue;
    const t = p.toUpperCase(), white = p === t;
    const table = t === "K" && endgame ? PST.KE : PST[t];
    const v = VALUE[t] + table[white ? sq : mirror(sq)];
    score += white ? v : -v;
    if (p === "B") wb++; if (p === "b") bb++;
  }
  if (wb >= 2) score += 30; if (bb >= 2) score -= 30;
  return s.turn === "w" ? score : -score;
}

export const MATE = 100000;
function orderMoves(moves, best) {
  for (const m of moves) {
    m.o = (m.cap ? 10 * VALUE[m.cap.toUpperCase()] - VALUE[m.p.toUpperCase()] / 10 + 1000 : 0) + (m.promo ? 800 : 0);
    if (best && m.from === best.from && m.to === best.to && m.promo === best.promo) m.o = 1e9;
  }
  return moves.sort((a, b) => b.o - a.o);
}

// bestMove(fen, level, history?) -> {move: "e2e4", score, depth}
// level: "easy" | "medium" | "hard"
export function bestMove(fen, level, keys) {
  const s = fromFEN(fen);
  const cfg = level === "hard" ? { depth: 6, ms: 2500, noise: 0 }
            : level === "easy" ? { depth: 1, ms: 400, noise: 90 }
            : level === "eval" ? { depth: 5, ms: 350, noise: 0 }          // quick, exact: for the advantage bar
            : { depth: 3, ms: 900, noise: 12 };
  const seen = new Set(keys || []);
  const t0 = Date.now();
  let nodes = 0, stop = false;

  function quiesce(st, alpha, beta, ply) {
    if ((++nodes & 1023) === 0 && Date.now() - t0 > cfg.ms) stop = true;
    if (stop) return 0;
    const stand = evaluate(st);
    if (stand >= beta) return beta;
    if (stand > alpha) alpha = stand;
    if (ply > 10) return alpha;
    const me = st.turn;
    for (const m of orderMoves(pseudoMoves(st, true))) {
      const next = makeMove(st, m);
      if (inCheck(next, me)) continue;
      const v = -quiesce(next, -beta, -alpha, ply + 1);
      if (stop) return 0;
      if (v >= beta) return beta;
      if (v > alpha) alpha = v;
    }
    return alpha;
  }
  function search(st, depth, alpha, beta, ply) {
    if ((++nodes & 1023) === 0 && Date.now() - t0 > cfg.ms) stop = true;
    if (stop) return 0;
    if (ply > 0 && (st.half >= 100 || seen.has(positionKey(st)))) return 0;    // draw by rule / repetition
    const me = st.turn, checked = inCheck(st, me);
    if (depth <= 0 && !checked) return quiesce(st, alpha, beta, ply);
    let any = false;
    for (const m of orderMoves(pseudoMoves(st, false))) {
      const next = makeMove(st, m);
      if (inCheck(next, me)) continue;
      any = true;
      const v = -search(next, depth - 1, -beta, -alpha, ply + 1);
      if (stop) return 0;
      if (v >= beta) return beta;
      if (v > alpha) alpha = v;
    }
    if (!any) return checked ? -(MATE - ply) : 0;
    return alpha;
  }

  const root = legalMoves(s);
  if (!root.length) return { move: "", score: 0, depth: 0 };
  if (root.length === 1 && level !== "eval") return { move: uci(root[0]), score: 0, depth: 0 };
  let best = root[0], bestScore = -Infinity, done = 0;
  for (let depth = 1; depth <= cfg.depth; depth++) {
    let iterBest = null, iterScore = -Infinity, alpha = -Infinity;
    for (const m of orderMoves(root, best)) {
      const next = makeMove(s, m);
      // with randomness on, every first move needs an exact score (a pruned move's score is only a bound,
      // and a random nudge on a bound could let a bad move pass the real best one)
      let v = -search(next, depth - 1, -Infinity, cfg.noise ? Infinity : -alpha, 1);
      if (stop) break;
      if (cfg.noise) v += (Math.random() * 2 - 1) * cfg.noise;
      if (v > iterScore) { iterScore = v; iterBest = m; }
      if (v > alpha) alpha = v;
    }
    if (stop) { if (!done && iterBest) { best = iterBest; bestScore = iterScore; } break; }   // keep the last finished depth
    best = iterBest; bestScore = iterScore; done = depth;
    if (Math.abs(bestScore) > MATE - 100) break;                      // found a forced mate
  }
  return { move: uci(best), score: Math.round(bestScore), depth: done };
}

// How good the position is for White, in centipawns (+100 = White a pawn up; near ±MATE = a forced mate),
// and the best move there (for the coach's "better was …").
export function analysePosition(fen, keys) {
  const s = fromFEN(fen), st = gameStatus(s, keys);
  if (st.over) return { score: st.result === "1-0" ? MATE : st.result === "0-1" ? -MATE : 0, move: "" };
  const r = bestMove(fen, "eval", keys);
  return { score: s.turn === "w" ? r.score : -r.score, move: r.move };
}
export function evaluatePosition(fen, keys) { return analysePosition(fen, keys).score; }

// The coach: how a move went, from the scores (White's view) of the position before it, after it,
// and before the opponent's previous move. Returns "blunder", "mistake", "miss" or "".
// Judged by the change in the mover's chances of winning, so losing a pawn when already far ahead isn't a blunder.
export function judgeMove(before, after, prevBefore, mover) {
  if (before === undefined || after === undefined) return "";
  const sign = mover === "w" ? 1 : -1;
  const mateFor = v => v * sign > MATE - 1000;                       // a forced mate for the mover
  const clamp = v => Math.max(-1500, Math.min(1500, v)) * sign;
  const chance = cp => 1 / (1 + Math.pow(10, -cp / 400));            // expected score, 0..1
  const b = chance(clamp(before)), a = chance(clamp(after));
  const lost = b - a;
  if (mateFor(before) && !mateFor(after) && a < 0.99) return "miss";   // a forced mate was there
  if (prevBefore !== undefined) {
    const p = chance(clamp(prevBefore));
    // the opponent's last move handed you a real chance, and you let it go (without making things worse than before)
    if (b - p >= 0.15 && lost >= 0.08 && a >= p - 0.05) return "miss";
  }
  if (lost >= 0.20) return "blunder";
  if (lost >= 0.10) return "mistake";
  return "";
}
// "+1.3", "−0.4", "M3" (mate in 3), "0.0"
export function scoreText(cp) {
  if (Math.abs(cp) >= MATE) return cp > 0 ? "1-0" : "0-1";            // the game is over
  if (Math.abs(cp) > MATE - 1000) {
    const n = Math.max(1, Math.ceil((MATE - Math.abs(cp)) / 2));
    return (cp > 0 ? "" : "−") + "M" + n;
  }
  const v = (Math.abs(cp) / 100).toFixed(1);
  return v === "0.0" ? "0.0" : (cp > 0 ? "+" : "−") + v;
}
// 0..100: how much of the bar is White's
export function scoreBar(cp) {
  if (Math.abs(cp) > MATE - 1000) return cp > 0 ? 100 : 0;
  return 50 + 50 * (2 / (1 + Math.exp(-cp / 350)) - 1);
}

// ---------- perft (counts move trees; used to test the rules) ----------
export function perft(s, depth) {
  if (depth === 0) return 1;
  let n = 0;
  for (const m of legalMoves(s)) n += depth === 1 ? 1 : perft(makeMove(s, m), depth - 1);
  return n;
}
