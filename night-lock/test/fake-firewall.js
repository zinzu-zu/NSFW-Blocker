// The tests' idea of Little Snitch: would it let PROGRAM connect to SITE?
//   node test/fake-firewall.js RULES_FILE PROGRAM SITE      (exits 0 for yes, 1 for no)
// As its manual says: among rules of the same priority the more specific one wins (a
// domain before "any"), and between equals deny wins. Without a rule, it's allowed.
var argv = process.argv.slice(2), best = null;
JSON.parse(require("fs").readFileSync(argv[0], "utf8")).rules.forEach(function (r) {
  if (r.process !== argv[1] || r.priority !== "high") return;
  var site = r["remote-domains"], specific = site !== undefined;
  if (specific && argv[2] !== site && !argv[2].endsWith("." + site)) return;
  if (!best || (specific && !best.specific) || (specific === best.specific && r.action === "deny"))
    best = { specific: specific, action: r.action };
});
process.exit(best && best.action === "deny" ? 1 : 0);
