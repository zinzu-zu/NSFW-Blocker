// Night Lock: reads what online-go.com says about a player and their games, and
// the games Just Go (the Steam game) saves on this Mac.
// On the Mac it runs as JavaScript for Automation, which comes with macOS:
//   osascript -l JavaScript go-check.js user FILE NAME
//       FILE is the answer to /api/v1/players?username=NAME. Prints "id<TAB>name".
//   osascript -l JavaScript go-check.js win FILE PLAYER_ID SINCE RANK SIZE
//       FILE is the answer to /api/v1/players/ID/games/. Looks for a game that
//       started at or after SINCE (seconds), against a bot of at least RANK, on a
//       board of at least SIZE, that the player won. Prints one of:
//         win<TAB>bot, rank and board   no<TAB>why the latest finished game doesn't count
//         none                          no finished game yet
//   osascript -l JavaScript go-check.js justgo-levels FILE...
//       FILEs are Just Go's saved games, oldest first. Prints "your name<TAB>A|B|C",
//       the levels of the computer you've finished a game against, newest first.
//   osascript -l JavaScript go-check.js justgo-win NAME LEVELS SIZE FILE...
//       Looks for a game NAME won against one of LEVELS (A|B|C) on a board of at least SIZE.
//       Prints the same answers as "win".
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

function clean(name) {
  return String(name).replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029|]/g, "").slice(0, 40);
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

// Empty when the game counts as a win, else why it doesn't.
function whyNot(game, me, minRank, minSize) {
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

function findWin(path, me, since, minRank, minSize) {
  var latest = null;
  var games = results(path).filter(function (g) {
    return g && g.ended && seconds(g.started) >= since &&
      (Number(g.black) === me || Number(g.white) === me);
  }).sort(function (a, b) { return seconds(b.ended) - seconds(a.ended); });
  for (var i = 0; i < games.length; i++) {
    var r = whyNot(games[i], me, minRank, minSize);
    if (r.win) return "win\t" + r.win;
    if (!latest) latest = r.why;
  }
  return latest ? "no\t" + latest : "none";
}

// ---- Just Go ----------------------------------------------------------------
var AGAINST_COMPUTER = 0;             // GameMode of a plain game against the computer (2 is the career, 3 a pro's game)
var BLACK_WON = 1, WHITE_WON = 2;     // GameResult

// A saved game is almost JSON: a pass is written as a bare $iref:12.
function savedGame(path) {
  var g = JSON.parse(readText(path).replace(/^\uFEFF/, "").replace(/^(\s*)(\$iref:\d+|-?NaN|-?Infinity)(,?\s*)$/gm, "$1null$3"));
  if (!g || typeof g.BlackName !== "string" || typeof g.WhiteName !== "string") throw new Error("not a saved game: " + path);
  g.black = clean(g.BlackName); g.white = clean(g.WhiteName);
  return g;
}

// One file that can't be read doesn't stop the others; none readable is an error.
function savedGames(paths) {
  var games = [], problem = null;
  paths.forEach(function (p) { try { games.push(savedGame(p)); } catch (e) { problem = e; } });
  if (!games.length) throw problem || new Error("no saved games");
  return games.filter(function (g) { return g.GameMode === AGAINST_COMPUTER; });
}

// The files don't say which side is you: you're the one who is in most games.
function justGoLevels(paths) {
  var games = savedGames(paths).reverse(), count = {}, levels = [];
  games.forEach(function (g) { [g.black, g.white].forEach(function (n) { count["=" + n] = (count["=" + n] || 0) + 1; }); });
  var names = Object.keys(count).sort(function (a, b) { return count[b] - count[a]; });
  if (names.length < 2 || count[names[0]] === count[names[1]]) throw new Error("can't tell which name is yours");
  var me = names[0].slice(1);
  games.forEach(function (g) {
    var other = g.black === me ? g.white : g.white === me ? g.black : "";
    if (other && other !== me && levels.indexOf(other) < 0) levels.push(other);
  });
  return me + "\t" + levels.join("|");
}

// Capitals, spaces and hyphens don't matter: "Semi-Pro" is "semi pro".
function levelKey(name) { return name.toLowerCase().replace(/[ -]/g, ""); }

function justGoWhyNot(g, me, levels, minSize) {
  var iAmBlack = g.black === me, level = iAmBlack ? g.white : g.black;
  if (g.black === g.white || (!iAmBlack && g.white !== me) || levels.map(levelKey).indexOf(levelKey(level)) < 0)
    return { why: "it was " + g.black + " against " + g.white + ", not " + me + " against " + levels[0] + (levels.length > 1 ? " or stronger" : "") };
  if (g.GameResult !== (iAmBlack ? BLACK_WON : WHITE_WON)) return { why: level + " won that one" };
  if (!(g.BoardSize >= minSize))
    return { why: "your win against " + level + " was on a " + clean(g.BoardSize) + "x" + clean(g.BoardSize) + " board, which is too small" };
  if (!g.Handicap || g.Handicap.$rlength !== 0) return { why: "there were handicap stones against " + level };
  return { win: level + " (Just Go, " + g.BoardSize + "x" + g.BoardSize + ")" };
}

function justGoWin(me, levels, minSize, paths) {
  var games = savedGames(paths).reverse(), latest = null;
  for (var i = 0; i < games.length; i++) {
    var r = justGoWhyNot(games[i], me, levels, minSize);
    if (r.win) return "win\t" + r.win;
    if (!latest) latest = r.why;
  }
  return latest ? "no\t" + latest : "none";
}

function run(argv) {
  if (argv[0] === "justgo-levels") return justGoLevels(argv.slice(1));
  if (argv[0] === "justgo-win") return justGoWin(argv[1], argv[2].split("|"), Number(argv[3]), argv.slice(4));
  if (argv[0] === "user") return findUser(argv[1], argv[2]);
  if (argv[0] === "win") return findWin(argv[1], Number(argv[2]), Number(argv[3]), Number(argv[4]), Number(argv[5]));
  throw new Error("usage: go-check.js user|win|justgo-levels|justgo-win ...");
}

if (typeof process !== "undefined" && typeof require !== "undefined" && require.main === module) {
  try { console.log(run(process.argv.slice(2))); } catch (e) { console.error(e.message); process.exit(1); }
}
