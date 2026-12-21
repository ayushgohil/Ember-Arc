const { spawn, execFileSync } = require('node:child_process');
const fs = require('node:fs');
const readline = require('node:readline');
fs.mkdirSync('gallery', { recursive: true });
const child = spawn('flutter', ['drive', '--driver=integration_test/driver.dart',
  '--target=integration_test/gallery.dart', '-d', 'emulator-5554'], { stdio: ['ignore','pipe','inherit'] });
const captured = new Set();
readline.createInterface({input:child.stdout}).on('line', line => {
  console.log(line);
  const match = line.match(/SCREEN_READY_([a-z]+)/);
  if (!match || captured.has(match[1])) return;
  const focus = () => execFileSync("adb", ["shell","dumpsys","window","windows"],{encoding:"utf8",maxBuffer:6000000}).split("\n").find(line=>line.includes("mCurrentFocus=")) || "";
  let active = focus();
  console.log(active);
  if (/Application Not Responding|Application Error|ANR/i.test(active)) {
    execFileSync("adb", ["shell","input","tap","285","1195"]);
    execFileSync("sleep",["0.6"]);
    active = focus();
    console.log(active);
  }
  if (active && !active.includes("com.nextlyr.ember")) throw Error("Unexpected focused window");
  const file = execFileSync('adb', ['-s','emulator-5554','exec-out','screencap','-p'], {maxBuffer: 16000000});
  if (file.readUInt32BE(0)!==0x89504e47) throw Error('No PNG');
  fs.writeFileSync('gallery/'+match[1]+'.png',file);
  captured.add(match[1]);
  console.log('Saved '+match[1]+' '+file.length);
});
child.on('close', code => { process.exitCode = code || (captured.size >= 9 ? 0 : 1); });
