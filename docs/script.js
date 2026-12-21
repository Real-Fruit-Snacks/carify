(() => {
'use strict';

const $ = selector => document.querySelector(selector);
const all = selector => [...document.querySelectorAll(selector)];
const root = document.documentElement;
const themeButton = $('#theme');
const reduced = matchMedia('(prefers-reduced-motion: reduce)');

// Match both grid edges on systems where the scrollbar takes up space.
const header = $('.site-header');
const scrollRegion = $('#page-scroll');
function alignHeader() {
  const gutter = scrollRegion.offsetWidth - scrollRegion.clientWidth;
  header.style.paddingInlineEnd = gutter + 'px';
}
alignHeader();
if ('ResizeObserver' in window) new ResizeObserver(alignHeader).observe(scrollRegion);

function setTheme(name) {
  root.classList.add('theme-change');
  root.dataset.theme = name;
  $('[name=color-scheme]').content = name;
  $('[name=theme-color]').content = name === 'light' ? '#F5F7F9' : '#050507';
  themeButton.ariaLabel = themeButton.title = name === 'light' ? 'Use dark theme' : 'Use light theme';
  root.getBoundingClientRect();
  root.classList.remove('theme-change');
}

let requestedTheme = root.dataset.theme;
let switchingTheme = false;
async function switchTheme(name) {
  requestedTheme = name;
  if (switchingTheme) return;
  switchingTheme = true;
  try {
    while (root.dataset.theme !== requestedTheme) {
      const next = requestedTheme;
      if (reduced.matches || !document.startViewTransition) {
        setTheme(next);
        continue;
      }
      const rect = themeButton.getBoundingClientRect();
      const x = rect.left + rect.width / 2, y = rect.top + rect.height / 2;
      const radius = Math.ceil(Math.hypot(Math.max(x, innerWidth-x), Math.max(y, innerHeight-y)));
      try {
        const transition = document.startViewTransition(() => setTheme(next));
        await transition.ready;
        root.animate({clipPath: [0,radius].map(r => 'circle(' + r + 'px at ' + x + 'px ' + y + 'px)')},
          {duration: 440, easing: 'ease-out', pseudoElement: '::view-transition-new(root)'});
        await transition.finished;
      } catch { setTheme(next); }
    }
  } finally { switchingTheme = false; }
}
themeButton.addEventListener('click', () => {
  const next = requestedTheme === 'dark' ? 'light' : 'dark';
  try {
    localStorage.setItem('rfs-theme', next);
    localStorage.setItem('color-scheme', next);
  } catch {}
  switchTheme(next);
});
window.addEventListener('storage', e => {
  if (['rfs-theme','color-scheme'].includes(e.key) && ['light','dark'].includes(e.newValue)) switchTheme(e.newValue);
});
setTheme(requestedTheme);

// Measure every possible label in the same grid cell. Only the live value is
// readable, selectable or in the accessibility tree, even when it wraps.
function reserve(element, labels) {
  const slot = document.createElement('span');
  slot.className = 'rfs-label-slot';
  const value = document.createElement('span');
  slot.append(value);
  for (const label of new Set(labels)) {
    const measure = document.createElement('span');
    measure.dataset.measure = label;
    measure.setAttribute('aria-hidden','true');
    slot.append(measure);
  }
  element.replaceChildren(slot);
  return text => { if (text !== value.textContent) value.textContent = text; };
}

function choice(selector, apply) {
  const buttons = all(selector);
  function choose(button) {
    for (const item of buttons) item.setAttribute('aria-pressed', String(item === button));
    apply(button);
  }
  for (const [i, button] of buttons.entries()) {
    button.addEventListener('click', () => choose(button));
    button.addEventListener('keydown', event => {
      if (event.ctrlKey || event.altKey || event.metaKey || event.shiftKey) return;
      const target = {
        ArrowLeft:i-1, ArrowUp:i-1, ArrowRight:i+1, ArrowDown:i+1,
        Home:0, End:buttons.length-1
      }[event.key];
      if (target === undefined) return;
      event.preventDefault();
      const next = buttons[(target + buttons.length) % buttons.length];
      next.focus();
      choose(next);
    });
  }
  return choose;
}

function description(run) {
  const keep = run.plan.map(line => line.startsWith('[ok]'));
  if (keep[0] && keep[1]) return ['Keep both tracks', 'Both tracks fit. Carify puts them in an MP4 without re-encoding.'];
  if (keep[0]) return ['Convert audio only', 'Carify keeps the H.264 video and mixes six audio channels down to two.'];
  if (keep[1]) return ['Resize the video', 'Carify scales the upright picture to 720 pixels high and keeps the AAC track.'];
  return ['Convert both tracks', 'Carify scales down the picture, converts HEVC to H.264 and mixes the audio to stereo.'];
}
const dimensions = stream => stream.width + ' × ' + stream.height;
function details(stream, file, side) {
  const format = stream.video === 'hevc' ? 'HEVC' : 'H.264';
  const audio = stream.audio === 'ac3' ? 'AC-3' : 'AAC';
  return {
    ['video-' + side]: format + ' · ' + stream.depth + '-bit',
    ['size-' + side]: dimensions(stream),
    ['audio-' + side]: audio + (stream.channels === 2 ? ' · stereo' : ' · 5.1'),
    ['file-' + side]: file
  };
}
const examples = window.carifyRuns.map(run => {
  const [verdict, summary] = description(run);
  const messages = [...run.plan.map(line => line.replace(/^\[\w+\]\s+\w+\s+/,'')),
    'Saved ' + run.output + ' and verified the copy in a temporary folder.'];
  const steps = messages.map((line, i) => (i+1) + ' of ' + messages.length + ' · ' + line);
  const fields = {verdict, pixels:dimensions(run.after),
    ...details(run.before,run.name,'from'), ...details(run.after,run.output,'to')};
  return {name:run.name, portrait:run.after.width < run.after.height, fields, summary, steps};
});
const cells = Object.keys(examples[0].fields).map(id => {
  const node = $('#' + id);
  const set = reserve(node, examples.map(run => run.fields[id]));
  if (node.tagName === 'TD') {
    const label = document.createElement('span');
    label.className = 'column-name';
    label.setAttribute('aria-hidden','true');
    label.textContent = id.endsWith('-from') ? 'Source' : 'Output MP4';
    node.prepend(label);
  }
  return run => set(run.fields[id]);
});
const replay = $('#replay');
const setReplay = reserve(replay.querySelector('span'), ['Replay','Stop','Next step','Reset']);
const setSummary = reserve($('#summary'), examples.flatMap(run => [run.summary, ...run.steps]));
const replayIcon = replay.querySelector('use');
const stopIcon = replay.querySelector('rect');
const rows = all('[data-step]');
let selected = examples[0], step = -1, timer;
function updateStep(index) {
  clearTimeout(timer);
  step = index;
  for (const row of rows) row.classList.toggle('active', Number(row.dataset.step) === step);
  setSummary(step < 0 ? selected.summary : selected.steps[step]);
  const manual = reduced.matches;
  const reset = manual && step === selected.steps.length-1;
  setReplay(manual ? (reset ? 'Reset' : 'Next step') : (step < 0 ? 'Replay' : 'Stop'));
  const playing = !manual && step >= 0;
  const icon = manual ? (reset ? 'refresh' : 'arrow-right') : 'play';
  replayIcon.setAttribute('href', 'rfs-icons.svg#rfs-i-' + icon);
  replayIcon.toggleAttribute('hidden', playing);
  stopIcon.toggleAttribute('hidden', !playing);
  if (playing) timer = setTimeout(advance, 2400);
}
function advance() {
  updateStep(step + 1 < selected.steps.length ? step + 1 : -1);
}
const showExample = choice('[data-clip]', button => {
  selected = examples[Number(button.dataset.clip)];
  $('.clip-art').dataset.active = button.dataset.clip;
  $('#sample-frame').classList.toggle('portrait', selected.portrait);
  for (const show of cells) show(selected);
  updateStep(-1);
});
showExample($('[data-clip]'));
replay.addEventListener('click', () => {
  if (reduced.matches || step < 0) advance();
  else updateStep(-1);
});
reduced.addEventListener('change', () => updateStep(-1));
document.addEventListener('visibilitychange', () => { if (document.hidden) updateStep(-1); });

const file = $('#file'), height = $('#limit'), dry = $('#dry'), usb = $('#usb');
const command = $('#command'), output = command.parentElement, copyButton = $('#copy');
const tips = [
  'Use a full path for a video outside the Carify folder.',
  'Enter a video file name or path.',
  'Use a single line of plain text.',
  'Enter a file name after the folder.',
  'Leave off the outer quotes.',
  'Use a straight apostrophe in PowerShell.'
];
const effects = {
  check: ['Check the file name', 'Edit the path to build a command. Nothing will be copied.'],
  dry: ['Preview only', 'Carify reads the tracks and prints a plan. It won’t write an MP4 or copy anything.'],
  local: ['Save locally', 'Carify saves a new MP4 beside the original. It stops if the output already exists.'],
  drive: ['Save and copy to USB', 'Carify saves the MP4 locally, then copies it if it finds the destination.']
};
const notices = {
  local: 'The MP4 stays on this device. No USB drive is needed.',
  drive: 'A real run replaces a matching file on MOVIES or in the CARIFY_USB_DIR folder.',
  dry: 'Check the plan before turning off Dry run.',
  check: 'Choose a video file, then check the preview before running it.'
};
const showTip = reserve($('#file-tip'),tips);
const showMode = reserve($('#mode'),Object.values(effects).map(pair => pair[0]));
const explain = reserve($('#explanation'),Object.values(effects).map(pair => pair[1]));
const note = reserve($('#usb-note'), Object.values(notices));
const language = reserve($('#language'), ['PowerShell','Bash']);
const copyStates = ['Copy command', 'Copying…', 'Copied', 'Text selected'];
const showCopy = reserve(copyButton.querySelector('span'), copyStates);
let windows = true, revision = 0, copyTimer;

function copyStatus(index, message = '') {
  showCopy(copyStates[index]);
  copyButton.classList.toggle('copied', index === 2);
  copyButton.classList.toggle('manual', index === 3);
  const icon = index === 2 ? 'check' : 'copy';
  copyButton.querySelector('use').setAttribute('href', 'rfs-icons.svg#rfs-i-' + icon);
  $('#copy-state').textContent = message;
}
function resetCopy() {
  ++revision;
  clearTimeout(copyTimer);
  copyStatus(0);
}
copyButton.addEventListener('click', async () => {
  const text = command.textContent;
  if (!text) return;
  clearTimeout(copyTimer);
  const request = ++revision;
  copyStatus(1);
  try {
    await navigator.clipboard.writeText(text);
    if (revision !== request) return;
    copyStatus(2, 'Command copied.');
  } catch {
    if (revision !== request) return;
    output.focus({preventScroll:true});
    window.getSelection().selectAllChildren(command);
    copyStatus(3, 'Command selected. Use the browser’s Copy action.');
  }
  copyTimer = setTimeout(resetCopy, 4500);
});

function token(text,kind) {
  const node = document.createElement('span');
  node.className = 'rfs-tok-' + kind;
  node.textContent = text;
  if (command.childElementCount) command.append(' ');
  command.append(node);
}
function pathIssue(path) {
  if (!path.trim()) return 1;
  if (/[\u0000-\u001f\u007f\u2028\u2029]/.test(path)) return 2;
  if (/[\\/]$/.test(path)) return 3;
  if (/^(['"]).*\1$/.test(path)) return 4;
  if (windows && /[\u2018-\u201b]/.test(path)) return 5;
  return 0;
}
function render() {
  const path = file.value;
  const issue = pathIssue(path);
  file.setAttribute('aria-invalid', String(!!issue));
  $('#file-tip').classList.toggle('invalid',!!issue);
  showTip(tips[issue]);
  copyButton.disabled = !!issue;
  resetCopy();
  command.replaceChildren();
  output.scrollTop = 0;
  language(windows ? 'PowerShell' : 'Bash');
  const mode = issue ? 'check' : dry.checked ? 'dry' : usb.checked ? 'drive' : 'local';
  showMode(effects[mode][0]);
  explain(effects[mode][1]);
  note(notices[!issue && usb.checked ? 'drive' : mode]);
  $('#effect').classList.toggle('writes',!issue && !dry.checked);
  $('#usb-note').classList.toggle('warn',!issue && usb.checked);
  if (issue) return;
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
}
for (const input of [file, height, dry, usb]) input.addEventListener('input', render);
const platform = choice('[data-os]', button => {
  windows = button.dataset.os === 'ps';
  render();
});
$('#example').addEventListener('click', () => {
  updateStep(-1);
  file.value = selected.name;
  height.value = '720';
  usb.checked = false;
  dry.checked = true;
  render();
});
function hashPlatform() {
  const match = /^#(?:pane|tab)-(sh|ps)$/.exec(location.hash);
  if (!match) return;
  platform($('#tab-' + match[1]));
  $('#use').scrollIntoView({block:'start'});
}
platform($(/Mac|Linux|X11/.test(navigator.platform) ? '#tab-sh' : '#tab-ps'));
root.classList.add('ready');
hashPlatform();
window.addEventListener('hashchange', hashPlatform);
window.addEventListener('pageshow', render);
})();
