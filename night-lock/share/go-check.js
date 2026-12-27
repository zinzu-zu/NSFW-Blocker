// Night Lock: reads what online-go.com says about a player and their games.
// On the Mac it runs as JavaScript for Automation, which comes with macOS:
//   osascript -l JavaScript go-check.js user FILE NAME
//       FILE is the answer to /api/v1/players?username=NAME. Prints "id<TAB>name".
//   osascript -l JavaScript go-check.js win FILE PLAYER_ID SINCE RANK SIZE
//       FILE is the answer to /api/v1/players/ID/games/. Looks for a game that
//       started at or after SINCE (seconds), against a bot of at least RANK, on a
//       board of at least SIZE, that the player won. Prints one of:
//         win<TAB>bot, rank and board   no<TAB>why the latest finished game doesn't count
//         none                          no finished game yet
// The tests run the same file with node. The answers come from the internet, so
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

function run(argv) {
  if (argv[0] === "user") return findUser(argv[1], argv[2]);
  if (argv[0] === "win") return findWin(argv[1], Number(argv[2]), Number(argv[3]), Number(argv[4]), Number(argv[5]));
  throw new Error("usage: go-check.js user|win ...");
}

if (typeof process !== "undefined" && typeof require !== "undefined" && require.main === module) {
  try { console.log(run(process.argv.slice(2))); } catch (e) { console.error(e.message); process.exit(1); }
}
