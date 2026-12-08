// Reef Chess: the computer thinks here, on a background thread (QML WorkerScript),
// so the board never freezes while it decides.
import { bestMove, analysePosition } from "./chess.mjs";

WorkerScript.onMessage = function (msg) {
    if (msg.eval) {
        const a = analysePosition(msg.fen, msg.keys || []);
        WorkerScript.sendMessage({ id: msg.id, gen: msg.gen, eval: true, score: a.score, best: a.move });
        return;
    }
    const r = bestMove(msg.fen, msg.level, msg.keys || []);
    WorkerScript.sendMessage({ id: msg.id, move: r.move, score: r.score, depth: r.depth, hint: !!msg.hint });
};
