// Night Lock: reads what online-go.com says about a player and their games, and
// the games Just Go (the Steam game) saves on this Mac.
// On the Mac it runs as JavaScript for Automation, which comes with macOS:
//   osascript -l JavaScript go-check.js user FILE NAME
//       FILE is the answer to /api/v1/players?username=NAME. Prints "id<TAB>name".
//   osascript -l JavaScript go-check.js win FILE PLAYER_ID SINCE LONGEST RANK SIZE
//       FILE is the answer to /api/v1/players/ID/games/. Looks for the player's last
//       win that ended at or after SINCE (seconds), took at most LONGEST seconds,
//       against a bot of at least RANK, on a board of at least SIZE. Prints one of:
//         win<TAB>when it ended (seconds)<TAB>bot, rank and board
//         no<TAB>why the last finished game doesn't count
//         none      no finished game since then
//   osascript -l JavaScript go-check.js justgo-levels ALL FILE...
//       FILEs are Just Go's saved games, oldest first, and ALL its known levels (A|B|C).
//       Prints "your name<TAB>A|B|C", the levels of the computer you've finished a
//       game against, newest first.
//   osascript -l JavaScript go-check.js justgo-win NAME ALL LEVELS SIZE FILE...
//       Looks for the last game you (NAME) won against one of LEVELS on a board of at
//       least SIZE. Prints the same answers as "win".
// The tests run the same file with node. The answers come from outside, so
// names are cleaned and only ever shown as plain text.
//
// RANK counts up from 0 = 30 kyu, as online-go.com does: 29 = 1 kyu, 30 = 1 dan.

var RANK_SLACK = 1;     // a bot's rank moves a little from day to day
var MIN_KOMI = 5, MAX_KOMI = 8;   // an even game; outside this one side gets a head start

function readText(path) {
  if (typeof ObjC !== "undefined") {
    ObjC.import("Foundation");
    var s = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
    if (s.isNil()) throw new Error("Can't read " + path);
    return s.js;
  }
  return require("fs").readFileSync(path, "utf8");
}

// Also without the <size=9> marks Just Go puts in some names.
function clean(name) {
  return String(name).replace(/<[^<>]*>/g, "").replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029|]/g, "").slice(0, 40);
}

function results(path) {
  var answer = JSON.parse(readText(path));
  if (!answer || !Array.isArray(answer.results)) throw new Error("online-go.com sent an answer without results");
  return answer.results;
}

function isBot(player) {
  return !!player && String(player.ui_class || "").split(" ").indexOf("bot") >= 0;
}

function rankName(r) {
  r = Math.floor(r);
  return r < 30 ? (30 - r) + "k" : (r - 29) + "d";
}

// "2026-12-27T14:42:23.311104Z" -> seconds, 0 when it isn't a time
function seconds(iso) {
  var m = /^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d)(\.\d+)?Z$/.exec(String(iso));
  return m ? Date.UTC(+m[1], m[2] - 1, +m[3], +m[4], +m[5], +m[6]) / 1000 : 0;
}

function findUser(path, name) {
  var hits = results(path).filter(function (p) {
    return p && String(p.username).toLowerCase() === name.toLowerCase();
  });
  if (!hits.length || !(Number(hits[0].id) > 0)) throw new Error("no such player");
  if (isBot(hits[0])) throw new Error("that player is a bot");
  return Number(hits[0].id) + "\t" + clean(hits[0].username);
}

// { win: who you beat } when the game counts, else { why: it doesn't }.
function whyNot(game, me, longest, minRank, minSize) {
  var black = Number(game.black) === me;
  var bot = game.players && game.players[black ? "white" : "black"];
  var before = game.historical_ratings && game.historical_ratings[black ? "white" : "black"];
  var rank = Number((before && before.ranking) || (bot && bot.ranking));
  var name = clean(bot && bot.username), komi = Number(game.komi);
  var outcome = String(game.outcome);
  if (!isBot(bot) || game.rengo) return { why: "your game against " + name + " wasn't against a bot" };
  var won = black ? game.black_lost === false && game.white_lost === true
                  : game.white_lost === false && game.black_lost === true;
  if (!won) return { why: name + " won that one" };
  if (seconds(game.ended) - seconds(game.started) > longest)
    return { why: "your game against " + name + " took more than " + Math.round(longest / 3600) + " hours" };
  if (!/^resignation$/i.test(outcome) && !/\bpoints?\b/i.test(outcome))
    return { why: "your game against " + name + " ended by \"" + clean(outcome) + "\", not by points or resignation" };
  if (!(game.width === game.height && game.width >= minSize))
    return { why: "your win against " + name + " was on a " + clean(game.width) + "x" + clean(game.height) + " board, which is too small" };
  if (!(rank + RANK_SLACK >= minRank))
    return { why: name + " is ranked " + rankName(rank) + ", weaker than you set" };
  if (black && Number(game.handicap) > 0)
    return { why: "you had handicap stones against " + name };
  if (black ? !(komi >= MIN_KOMI) : !(komi <= MAX_KOMI))
    return { why: "the komi gave you a head start against " + name };
  return { win: name + " (" + rankName(rank) + ", " + game.width + "x" + game.height + ")" };
}

// GAMES are [{ ended: seconds, verdict: { win } or { why } }]. The last win counts,
// whatever came after it; without one, say why the last game doesn't.
function lastWin(games) {
  games.sort(function (a, b) { return b.ended - a.ended; });
  var wins = games.filter(function (g) { return g.verdict.win; });
  if (wins.length) return "win\t" + wins[0].ended + "\t" + wins[0].verdict.win;
  return games.length ? "no\t" + games[0].verdict.why : "none";
}

function findWin(path, me, since, longest, minRank, minSize) {
  return lastWin(results(path).filter(function (g) {
    return g && seconds(g.ended) >= since && (Number(g.black) === me || Number(g.white) === me);
  }).map(function (g) {
    return { ended: seconds(g.ended), verdict: whyNot(g, me, longest, minRank, minSize) };
  }));
}

// ---- Just Go ----------------------------------------------------------------
var AGAINST_COMPUTER = 0;             // GameMode of a plain game against the computer (2 is the career, 3 a pro's game)
var BLACK_WON = 1, WHITE_WON = 2;     // GameResult

// A saved game is almost JSON: a pass is written as a bare $iref:12.
function savedGame(path) {
  var g = JSON.parse(readText(path).replace(/^\uFEFF/, "").replace(/^(\s*)(\$iref:\d+|-?NaN|-?Infinity)(,?\s*)$/gm, "$1null$3"));
  if (!g || typeof g.BlackName !== "string" || typeof g.WhiteName !== "string") throw new Error("not a saved game: " + path);
  g.black = clean(g.BlackName); g.white = clean(g.WhiteName);
  // Just Go names each file after the second the game ended: match_1798477368.sav
  g.ended = Number((/match_(\d+)\.sav$/.exec(path) || [])[1]);
  return g;
}

// One file that can't be read doesn't stop the others; none readable is an error.
function savedGames(paths) {
  var games = [], problem = null;
  paths.forEach(function (p) { try { games.push(savedGame(p)); } catch (e) { problem = e; } });
  if (!games.length) throw problem || new Error("no saved games");
  return games;
}

// Capitals, spaces and hyphens don't matter: "Semi-Pro" is "semi pro".
function levelKey(name) { return name.toLowerCase().replace(/[ -]/g, ""); }

function isOneOf(name, levels) { return levels.map(levelKey).indexOf(levelKey(name)) >= 0; }

// The files don't say which side is you: you're the name in most games that isn't
// a level. When the names don't tell (all are levels, or none is), you're the one in
// most games.
function justGoLevels(all, paths) {
  var games = savedGames(paths).filter(function (g) { return g.GameMode === AGAINST_COMPUTER; }).reverse();
  var count = {}, levels = [];
  games.forEach(function (g) { [g.black, g.white].forEach(function (n) { count["=" + n] = (count["=" + n] || 0) + 1; }); });
  var names = Object.keys(count).sort(function (a, b) { return count[b] - count[a]; });
  var notLevels = names.filter(function (n) { return !isOneOf(n.slice(1), all); }), me = "";
  if (notLevels.length && notLevels.length < names.length) me = notLevels[0].slice(1);
  else if (names.length > 1 && count[names[0]] > count[names[1]]) me = names[0].slice(1);
  if (!me) throw new Error("can't tell which name is yours");
  games.forEach(function (g) {
    var other = g.black === me ? g.white : g.white === me ? g.black : "";
    if (other && other !== me && levels.indexOf(other) < 0) levels.push(other);
  });
  return me + "\t" + levels.join("|");
}

// Whether you were Black: the computer's side is the one named after a level, so a
// win still counts after you change your name. null when the names don't tell.
function youWereBlack(g, me, all) {
  var blackIsLevel = isOneOf(g.black, all), whiteIsLevel = isOneOf(g.white, all);
  if (blackIsLevel !== whiteIsLevel) return whiteIsLevel;
  if ((g.black === me) !== (g.white === me)) return g.black === me;
  return null;
}

function justGoWhyNot(g, me, all, levels, minSize) {
  if (g.GameMode !== AGAINST_COMPUTER) return { why: g.black + " against " + g.white + " wasn't a plain game against the computer" };
  var iAmBlack = youWereBlack(g, me, all), level = iAmBlack ? g.white : g.black;
  if (iAmBlack === null || !isOneOf(level, levels))
    return { why: "it was " + g.black + " against " + g.white + ", not " + me + " against " + levels[0] + (levels.length > 1 ? " or stronger" : "") };
  if (g.GameResult !== (iAmBlack ? BLACK_WON : WHITE_WON)) return { why: level + " won that one" };
  if (!(g.BoardSize >= minSize))
    return { why: "your win against " + level + " was on a " + clean(g.BoardSize) + "x" + clean(g.BoardSize) + " board, which is too small" };
  if (!g.Handicap || g.Handicap.$rlength !== 0) return { why: "there were handicap stones against " + level };
  return { win: level + " (Just Go, " + g.BoardSize + "x" + g.BoardSize + ")" };
}

function justGoWin(me, all, levels, minSize, paths) {
  return lastWin(savedGames(paths).map(function (g) {
    return { ended: g.ended, verdict: justGoWhyNot(g, me, all, levels, minSize) };
  }));
}

function run(argv) {
  if (argv[0] === "justgo-levels") return justGoLevels(argv[1].split("|"), argv.slice(2));
  if (argv[0] === "justgo-win")
    return justGoWin(argv[1], argv[2].split("|"), argv[3].split("|"), Number(argv[4]), argv.slice(5));
  if (argv[0] === "user") return findUser(argv[1], argv[2]);
  if (argv[0] === "win")
    return findWin(argv[1], Number(argv[2]), Number(argv[3]), Number(argv[4]), Number(argv[5]), Number(argv[6]));
  throw new Error("usage: go-check.js user|win|justgo-levels|justgo-win ...");
}

if (typeof process !== "undefined" && typeof require !== "undefined" && require.main === module) {
  try { console.log(run(process.argv.slice(2))); } catch (e) { console.error(e.message); process.exit(1); }
}
