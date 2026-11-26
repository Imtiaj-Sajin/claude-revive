// Marks a folder as trusted in ~/.claude.json so Claude Code never shows the
// "Do you trust this folder?" prompt (nobody is at the PC to click it).
//
// Why Node and not PowerShell: ~/.claude.json can hold the same path twice with
// different drive-letter casing ("c:/x" and "C:/x"). Windows PowerShell 5.1's
// ConvertFrom-Json refuses such files. Node's JSON.parse handles them fine.
//
// Claude Code keys trust by the folder path exactly as the OS reports it, and the
// casing differs depending on how the session was started, so we trust BOTH.
const fs = require('fs'), os = require('os'), path = require('path');
const input = process.argv[2];
if (!input) { console.error('usage: node trust.js <folder>'); process.exit(2); }
const want = path.resolve(input).replace(/\\/g, '/');
const file = path.join(os.homedir(), '.claude.json');
const cfg = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : {};
if (fs.existsSync(file)) fs.copyFileSync(file, file + '.bak-revive');   // safety backup
cfg.projects = cfg.projects || {};
const variants = new Set([want, want[0].toLowerCase() + want.slice(1), want[0].toUpperCase() + want.slice(1)]);
for (const v of variants) { cfg.projects[v] = cfg.projects[v] || {}; cfg.projects[v].hasTrustDialogAccepted = true; }
fs.writeFileSync(file + '.tmp', JSON.stringify(cfg, null, 2));
fs.renameSync(file + '.tmp', file);                                       // atomic replace
console.log(want[0].toUpperCase() + want.slice(1).replace(/\//g, '\\'));
