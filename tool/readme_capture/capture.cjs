const { spawn, execFileSync } = require('node:child_process');
const fs = require('node:fs');
const readline = require('node:readline');
fs.mkdirSync('gallery', { recursive: true });
const child = spawn('flutter', ['drive', '--driver=integration_test/driver.dart',
  '--target=integration_test/gallery.dart', '-d', 'emulator-5554'], { stdio: ['ignore','pipe','inherit'] });
const captured = new Set();
function adb(...args) { return execFileSync('adb', ['-s','emulator-5554',...args], {maxBuffer: 30000000}); }
readline.createInterface({input:child.stdout}).on('line', line => {
  console.log(line);
  const match = line.match(/SCREEN_READY_([a-z]+)/);
  if (!match || captured.has(match[1])) return;
  const name=match[1];
  try {
    const frame=adb('exec-out','run-as','com.nextlyr.ember','cat','cache/'+name+'.png');
    if(frame.readUInt32BE(0)===0x89504e47)fs.writeFileSync('gallery/frame'+name+'.png',frame);
    console.log('Flutter layer '+name+' '+frame.length);
  }catch(e){console.log(e.message)}
  if(name==='today'){
    console.log(adb('shell','dumpsys','window').toString().split('\n').filter(a=>a.includes('mCurrentFocus')||a.includes('Not Responding')));
    const raw=adb('exec-out','screencap');
    if(raw.length>=1080*2400*4 && raw[16+4*(1080*1090+420)]>200) adb('shell','input','tap','301','1235');
    execFileSync('sleep',['1']);
  }
  const file = adb('exec-out','screencap','-p');
  if (file.readUInt32BE(0)!==0x89504e47) throw Error('No PNG');
  fs.writeFileSync('gallery/'+name+'.png',file);
  captured.add(name);
  console.log('Saved '+name+' '+file.length);
});
child.on('close', code => { process.exitCode = code || (captured.size >= 9 ? 0 : 1); });
