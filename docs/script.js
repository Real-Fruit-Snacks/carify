(() => {
'use strict';

const $ = selector => document.querySelector(selector);
const root = document.documentElement;
const themeButton = $('#theme');
const reduced = matchMedia('(prefers-reduced-motion: reduce)');

function setTheme(name) {
  root.dataset.theme = name;
  $('[name=color-scheme]').content = name;
  $('[name=theme-color]').content = name === 'light' ? '#F5F7F9' : '#050507';
  themeButton.ariaLabel = themeButton.title = name === 'light' ? 'Use dark theme' : 'Use light theme';
}
themeButton.addEventListener('click', async () => {
  const next = root.dataset.theme === 'dark' ? 'light' : 'dark';
  try {
    localStorage.setItem('rfs-theme', next);
    localStorage.setItem('color-scheme', next);
  } catch {}
  if (reduced.matches || !document.startViewTransition) return setTheme(next);
  const rect = themeButton.getBoundingClientRect();
  const x = rect.left + rect.width / 2, y = rect.top + rect.height / 2;
  const radius = Math.ceil(Math.hypot(Math.max(x, innerWidth-x), Math.max(y, innerHeight-y)));
  const transition = document.startViewTransition(() => setTheme(next));
  try {
    await transition.ready;
    root.animate({clipPath: [0,radius].map(r => `circle(${r}px at ${x}px ${y}px)`)},
      {duration: 440, easing: 'ease-out', pseudoElement: '::view-transition-new(root)'});
  } catch { /* A second click can supersede the transition. */ }
});
window.addEventListener('storage', e => {
  if (['rfs-theme','color-scheme'].includes(e.key) && ['light','dark'].includes(e.newValue)
      && root.dataset.theme !== e.newValue) setTheme(e.newValue);
});


const all = selector => [...document.querySelectorAll(selector)];
function press(group, button) {
  for (const choice of all(group)) choice.setAttribute('aria-pressed', String(choice === button));
}

setTheme(root.dataset.theme);

let messageTimeout;
async function copy(source, label, ending = '') {
  const message = document.createElement('div');
  try {
    await navigator.clipboard.writeText(source.textContent + ending);
    message.textContent = '[ok] ' + label + ' copied.';
    message.className = 'rfs-toast is-ok';
  } catch {
    const selection = window.getSelection();
    selection.selectAllChildren(source);
    message.textContent = '[!] Copy unavailable. Use your browser to copy the selected text.';
    message.className = 'rfs-toast is-warn';
  }
  clearTimeout(messageTimeout);
  $('#rfs-toast').replaceChildren(message);
  messageTimeout = setTimeout(() => message.remove(), 4500);
}

const examples = window.carifyRuns;
const replay = $('#replay');
const summary = $('#summary');
let selected = 0;
let timer;

function description(run) {
  const keep = run.plan.map(line => line.startsWith('[ok]'));
  if (keep[0] && keep[1]) return ['Keep both tracks', 'The video and audio already fit. Carify puts them in an MP4 without re-encoding.'];
  if (keep[0]) return ['Convert audio only', 'The H.264 video stays intact. Carify mixes six audio channels down to two.'];
  if (keep[1]) return ['Resize the video', 'Carify fits the upright picture within 720 pixels of height and keeps the AAC track.'];
  return ['Convert both tracks', 'Carify scales down the picture, converts HEVC to H.264 and mixes the audio down to stereo.'];
}

const dimensions = stream => `${stream.width} × ${stream.height}`;
function showDetails(stream, file, side) {
  const format = stream.video === 'hevc' ? 'HEVC' : 'H.264';
  const audio = stream.audio === 'ac3' ? 'AC-3' : 'AAC';
  $('#video-' + side).textContent = `${format} · ${stream.depth}-bit`;
  $('#size-' + side).textContent = dimensions(stream);
  $('#audio-' + side).textContent = `${audio} · ${stream.channels === 2 ? 'stereo' : '5.1'}`;
  $('#file-' + side).textContent = file;
}
function stop() {
  clearTimeout(timer);
  timer = undefined;
  for (const row of all('[data-step]')) row.classList.remove('active');
  summary.textContent = description(examples[selected])[1];
  replay.querySelector('span').textContent = 'Replay';
  replay.querySelector('use').setAttribute('href','rfs-icons.svg#rfs-i-play');
}
function showSample(button) {
  selected = Number(button.dataset.clip);
  stop();
  const run = examples[selected];
  press('[data-clip]',button);
  $('.clip-art').dataset.active = String(selected);
  $('#pixels').textContent = dimensions(run.after);
  $('#sample-frame').classList.toggle('portrait', run.after.width < run.after.height);
  $('#verdict').textContent = description(run)[0];
  showDetails(run.before,run.name,'from');
  showDetails(run.after,run.output,'to');
}
for (const button of all('[data-clip]')) button.addEventListener('click', () => showSample(button));
showSample($('[data-clip]'));

replay.addEventListener('click', () => {
  if (timer !== undefined) return stop();
  const run = examples[selected];
  const messages = [...run.plan.map(line => line.replace(/^\[\w+\]\s+\w+\s+/,'')),
    'Saved ' + run.output + ' and verified the USB copy in a temporary folder.'];
  let index = 0;
  function step() {
    if (index >= messages.length) return stop();
    for (const row of all('[data-step]')) row.classList.toggle('active',Number(row.dataset.step) === index);
    summary.textContent = `${index+1} of 3 · ${messages[index]}`;
    index++;
    timer = setTimeout(step, 1950);
  }
  replay.querySelector('span').textContent = 'Stop';
  replay.querySelector('use').setAttribute('href','rfs-icons.svg#rfs-i-pause');
  step();
});
function motionPreference() { stop(); replay.hidden = reduced.matches; }
motionPreference();
reduced.addEventListener('change', motionPreference);
document.addEventListener('visibilitychange', () => { if (document.hidden) stop(); });

const file = $('#file'), height = $('#limit'), dry = $('#dry'), usb = $('#usb');
const command = $('#command'), copyButton = $('#copy');
let windows = true;

function token(text,kind) {
  const node = document.createElement('span');
  node.className = 'rfs-tok-' + kind;
  node.textContent = text;
  if (command.childElementCount) command.append(' ');
  command.append(node);
}
function render() {
  const path = file.value;
  const invalid = !path.trim() || /[\u0000-\u001F\u007F\u2028\u2029]/.test(path)
    || (windows && /[\u2018-\u201B]/.test(path)) || /[\\/]$/.test(path);
  file.setAttribute('aria-invalid',String(invalid));
  $('#file-tip').classList.toggle('invalid',invalid);
  $('#file-tip').textContent = invalid ? 'Enter one video path using plain quotes or apostrophes.' :
    'Enter the path without surrounding quotes.';
  copyButton.disabled = invalid;
  command.replaceChildren();
  $('#language').textContent = windows ? 'PowerShell' : 'Bash';
  if (invalid) {
    $('#mode').textContent = '[!] Check the file name';
    $('#explanation').textContent = 'Copy becomes available when the path is valid.';
    $('#usb-note').hidden = true;
    $('#effect').classList.remove('writes');
    return;
  }
  if (windows) {
    token('.\\carify.ps1','fn');
    token('-In','kw');
    token("'" + path.replaceAll("'", "''") + "'", 'str');
  } else {
    token('bash','fn');
    token('./carify','fn');
  }
  if (dry.checked) token(windows ? '-DryRun' : '--dry-run','kw');
  if (!usb.checked) token(windows ? '-NoUsb' : '--no-usb','kw');
  if (height.value !== '720') {
    token(windows ? '-MaxHeight' : '--max-height', 'kw');
    token(height.value,'num');
  }
  if (!windows) {
    token('--','kw');
    token("'" + path.replaceAll("'", "'\\''") + "'", 'str');
  }
  $('#effect').classList.toggle('writes',!dry.checked);
  $('#mode').textContent = dry.checked ? 'Preview only' : usb.checked ? 'Save and copy to USB' : 'Save locally';
  $('#explanation').textContent = dry.checked ?
    'Carify reads the tracks and prints the FFmpeg arguments. It won’t write an MP4 or copy anything.' :
    'Carify saves a new MP4 beside the original. It stops if that output file already exists.';
  $('#usb-note').hidden = !usb.checked;
}
for (const input of [file, height, dry, usb]) input.addEventListener('input', render);
function platform(id) {
  windows = id === 'ps';
  press('[data-os]', $('[data-os="' + id + '"]'));
  render();
}
for (const button of all('[data-os]')) button.addEventListener('click', () => platform(button.dataset.os));
$('#example').addEventListener('click', () => {
  stop();
  file.value = examples[selected].name;
  height.value = '720';
  usb.checked = false;
  dry.checked = true;
  render();
});
function hashPlatform() {
  const match = /^#(?:pane|tab)-(sh|ps)$/.exec(location.hash);
  if (!match) return;
  platform(match[1]);
  $('#use').scrollIntoView({block:'start'});
}
copyButton.addEventListener('click', () => copy(command, 'Command'));
platform(/Mac|Linux|X11/.test(navigator.platform) ? 'sh' : 'ps');
document.documentElement.classList.add('ready');
hashPlatform();
window.addEventListener('hashchange', hashPlatform);
window.addEventListener('pageshow', render);
})();
