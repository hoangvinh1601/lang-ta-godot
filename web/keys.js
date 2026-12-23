// Vietnamese typing tools (UniKey, EVKey, OpenKey) take a key press away and send the letter it makes, with no key position:
// in Telex the W key never arrives, only "ư" does. Games go by position, so W did nothing. This gives the letter its key back.
// Shared by both builds: lang-ta-godot carries a copy in its page head.
(function () {
  var MARK = { '\u0301': 'S', '\u0300': 'F', '\u0309': 'R', '\u0303': 'X', '\u0323': 'J', '\u0306': 'W', '\u031b': 'W' }, held = '', on = null, last = '', timer = 0;
  // the key that made this letter: ư, ă, ơ: W; á, ứ: S; đ: D; â, ê: its own letter once more; a plain letter: itself
  function keyOf(ch) {
    if (/đ/i.test(ch)) return 'KeyD';
    var p = ch.normalize('NFD'), marks = p.slice(1).split(''), was = last.normalize('NFD'), fresh = marks.filter(function (m) { return was.indexOf(m) < 0; });
    return 'Key' + (MARK[(fresh.length ? fresh : marks).pop()] || p[0].toUpperCase());
  }
  function send(type, key, repeat) { on.dispatchEvent(new KeyboardEvent(type, { code: held, key: key, repeat: repeat, bubbles: true, cancelable: true })); }
  function release() { clearTimeout(timer); if (held) send('keyup', last); held = ''; }
  function letter(e) { return e.isTrusted && !e.code && !/^(INPUT|TEXTAREA)$/.test(e.target.tagName); } // a text field of the page keeps the letter
  function press(e) {
    if (!letter(e) || !/^[a-zà-ỹđ]$/i.test(e.key)) return;
    e.preventDefault(); e.stopImmediatePropagation();
    var code = keyOf(e.key), again = code === held; if (!again) release();
    held = code; on = e.target; last = e.key; send('keydown', e.key, again);
    clearTimeout(timer); timer = setTimeout(release, 700); // held down, the letter comes again and again, the first time after half a second
  }
  addEventListener('keydown', function (e) { if (letter(e) && e.key === 'Unidentified') e.stopImmediatePropagation(); else press(e); }, true); // some browsers give the letter only in the keypress that follows
  addEventListener('keypress', press, true);
  addEventListener('keyup', function (e) { if (letter(e)) e.stopImmediatePropagation(); else if (e.isTrusted && e.code === held) { clearTimeout(timer); held = ''; } }, true); // letting go of the real key does arrive
})();
