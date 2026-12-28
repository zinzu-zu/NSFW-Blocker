// Night Lock: adds or removes its own rules in a Little Snitch backup (the JSON
// that `littlesnitch export-model` writes). On the Mac it runs as JavaScript for
// Automation, which comes with macOS:
//   osascript -l JavaScript ls-rules.js add IN OUT PATH...   deny all traffic of these programs
//     with --allow-site SITE PROGRAM before the paths, they (and PROGRAM) may still reach SITE
//   osascript -l JavaScript ls-rules.js remove IN OUT        take Night Lock's rules out again
//   osascript -l JavaScript ls-rules.js count IN             how many Night Lock rules are in IN
//   osascript -l JavaScript ls-rules.js denies IN            how many of those deny something
//   osascript -l JavaScript ls-rules.js whole IN SITE        "yes" when they deny something and
//     let through nothing but SITE (empty: nothing at all), else one of them that's wrong
//   osascript -l JavaScript ls-rules.js describe IN          the backup's shape, for the log
//   test-add, test-remove, test-count, test-whole           the same, for the install test
// The tests run the same file with node. Night Lock's rules are the ones whose
// notes say NOTE; nothing else in the backup is changed.

var NOTE = "Night Lock: no internet at night";
var TEST_NOTE = "Night Lock: install test";

function readText(path) {
  if (typeof ObjC !== "undefined") {
    ObjC.import("Foundation");
    var s = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
    if (s.isNil()) throw new Error("Can't read " + path);
    return s.js;
  }
  return require("fs").readFileSync(path, "utf8");
}

function writeText(path, text) {
  if (typeof ObjC !== "undefined") {
    ObjC.import("Foundation");
    var ok = $(text).writeToFileAtomicallyEncodingError(path, true, $.NSUTF8StringEncoding, null);
    if (!ok) throw new Error("Can't write " + path);
    return;
  }
  require("fs").writeFileSync(path, text);
}

function looksLikeRule(x) {
  return x !== null && typeof x === "object" && ("action" in x || "process" in x);
}

// The list of rules: a top-level "rules" array, or one a level down.
function findRules(model) {
  if (model && Array.isArray(model.rules)) return model.rules;
  for (var k in model) {
    var v = model[k];
    if (v && typeof v === "object" && !Array.isArray(v) && Array.isArray(v.rules)) return v.rules;
  }
  throw new Error("No rules list found in the Little Snitch backup");
}

function isOurs(rule) { return rule && rule.notes === NOTE; }

function withoutOurs(rules) {
  var removed = 0;
  for (var i = rules.length - 1; i >= 0; i--) {
    if (isOurs(rules[i])) { rules.splice(i, 1); removed++; }
  }
  return removed;
}

function allowSite(program, site) {
  return { action: "allow", process: program, "remote-domains": site, direction: "outgoing",
           priority: "high", notes: NOTE };
}

// Little Snitch may write one site as text or as a list of one.
function letsOnly(rule, site) {
  var sites = [].concat(rule["remote-domains"] || []);
  return !("remote" in rule) && sites.length === 1 && sites[0] === site;
}

function whole(rules, site) {
  var allows = rules.filter(function (r) { return r.action !== "deny"; });
  var wrong = allows.filter(function (r) { return !letsOnly(r, site); });
  if (wrong.length) return JSON.stringify(wrong[0]);
  if (allows.length === rules.length) return "nothing is denied";
  return site && !allows.length ? "no way through to " + site : "yes";
}

function run(argv) {
  var cmd = argv[0], model, rules, i;
  // test-add and so on: the same, with the install test's own note,
  // so a test never touches the night rules.
  if (cmd.indexOf("test-") === 0) { cmd = cmd.slice(5); NOTE = TEST_NOTE; }
  if (cmd === "count" || cmd === "denies" || cmd === "describe") {
    model = JSON.parse(readText(argv[1]));
    if (cmd === "describe") {
      var keys = Object.keys(model).join(", ");
      var r = null;
      try { r = findRules(model); } catch (e) { return "top-level keys: " + keys + "; no rules list"; }
      var sample = r.filter(looksLikeRule)[0];
      return "top-level keys: " + keys + "; rules: " + r.length +
        "; rule keys: " + (sample ? Object.keys(sample).join(", ") : "none");
    }
    return String(findRules(model).filter(function (x) {
      return isOurs(x) && (cmd === "count" || x.action === "deny");
    }).length);
  }
  if (cmd === "whole") return whole(findRules(JSON.parse(readText(argv[1]))).filter(isOurs), argv[2] || "");
  if (cmd === "add" || cmd === "remove") {
    model = JSON.parse(readText(argv[1]));
    rules = findRules(model);
    var removed = withoutOurs(rules);
    if (cmd === "remove") {
      writeText(argv[2], JSON.stringify(model, null, 2));
      return String(removed);
    }
    var paths = argv.slice(3), seen = {}, added = 0, site = "";
    if (paths[0] === "--allow-site") {
      site = paths[1];
      rules.push(allowSite(paths[2], site));
      paths = paths.slice(3);
    }
    for (i = 0; i < paths.length; i++) {
      if (!paths[i] || seen[paths[i]]) continue;
      seen[paths[i]] = true;
      rules.push({ action: "deny", process: paths[i], remote: "any", direction: "outgoing",
                   priority: "high", notes: NOTE });
      // Both are high priority; Little Snitch lets the more specific one (a domain) win.
      if (site) rules.push(allowSite(paths[i], site));
      added++;
    }
    writeText(argv[2], JSON.stringify(model, null, 2));
    return String(added);
  }
  throw new Error("usage: ls-rules.js add|remove|count|denies|whole|describe ...");
}

if (typeof process !== "undefined" && typeof require !== "undefined" && require.main === module) {
  try { console.log(run(process.argv.slice(2))); } catch (e) { console.error(e.message); process.exit(1); }
}
