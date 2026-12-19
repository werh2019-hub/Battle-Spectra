const fs = require("node:fs");
const path = require("node:path");
const dir = process.argv[2] || path.join(__dirname, "reports");
const names = ["Люди", "Орки", "Нежить", "Эльфы"];
const avg = a => a.length ? a.reduce((x,y)=>x+y,0)/a.length : 0;
const fmt = n => n.toFixed(1);
function analyze(rows) {
  const matchGroups = new Map();
  for (const r of rows) {
    if (!matchGroups.has(r.match)) matchGroups.set(r.match, []);
    matchGroups.get(r.match).push(r);
  }
  const last = [...matchGroups.values()].map(g=>g[g.length-1]);
  const pve = names.map((name,i)=>{
    const g=rows.filter(r=>r.mode==="pve"&&r.faction===i);
    const finals=last.filter(r=>r.mode==="pve"&&r.faction===i);
    const wave10=g.filter(r=>r.wave===10&&r.round<=10&&r.status==="win").length;
    return {faction:name, matches:finals.length, rounds:g.length, wins:g.filter(r=>r.status==="win").length, finalWins:finals.filter(r=>r.round===11&&r.status==="win").length, timeout:g.filter(r=>r.status==="timeout").length, dragonWins:wave10, avgWave:avg(finals.map(r=>r.wave)), avgGold:avg([...matchGroups.values()].filter(r=>r[0].mode==="pve"&&r[0].faction===i).map(g=>g.reduce((n,r)=>n+r.kill_gold,0))), avgSeconds:avg(g.map(r=>r.seconds))};
  });
  const matrix=names.map((_,i)=>names.map((_,j)=>{
    const g=rows.filter(r=>r.mode==="duel"&&r.faction===i&&r.opponent===j);
    return {win:g.filter(r=>r.status==="win").length, loss:g.filter(r=>r.status==="loss").length, draw:g.filter(r=>r.status==="draw").length, timeout:g.filter(r=>r.status==="timeout").length,n:g.length};
  }));
  const pvp=names.map((name,i)=>{
    const g=rows.filter(r=>r.mode==="duel"&&r.faction===i&&r.opponent!==i);
    const other=rows.filter(r=>r.mode==="duel"&&r.opponent===i&&r.faction!==i);
    const finals=last.filter(r=>r.mode==="duel"&&r.round===11&&((r.faction===i&&r.opponent!==i)||(r.opponent===i&&r.faction!==i)));
    const wins=g.filter(r=>r.status==="win").length+other.filter(r=>r.status==="loss").length;
    return {faction:name, rounds:g.length+other.length, wins, pct:100*wins/Math.max(1,g.length+other.length), finalWins:finals.filter(r=>r.faction===i?r.status==="win":r.status==="loss").length, finalCount:finals.length};
  });
  return {matches:matchGroups.size, rounds:rows.length,timeouts:rows.filter(r=>r.status==="timeout").length,pve,pvp,matrix};
}
const csvEscape = x => '"'+String(typeof x==="object"?JSON.stringify(x):x).replaceAll('"','""')+'"';
for(const file of ["baseline","updated"]){
  const filename=path.join(dir,file+".json");
  if(!fs.existsSync(filename))continue;
  const rows=JSON.parse(fs.readFileSync(filename,"utf8"));
  const keys=Object.keys(rows[0]);
  fs.writeFileSync(path.join(dir,file+".csv"),"\uFEFF"+keys.join(";")+"\n"+rows.map(r=>keys.map(k=>csvEscape(r[k])).join(";")).join("\n"));
  const report=analyze(rows);
  fs.writeFileSync(path.join(dir,file+"-summary.json"),JSON.stringify(report,null,2));
  console.log(file,JSON.stringify(report));
}