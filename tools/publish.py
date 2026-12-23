#!/usr/bin/env python3
"""Puts a build on the site (a checkout of the gh-pages branch) without ever changing one that is already there.
The same file in both repos; standard library only.

  publish.py candidate <site> <dist> <id> [x.json ...]   a build that passed: the try-out link (/thu/) points at it
  publish.py release   <site> <version> <id>  the live link points at the very build that is on the try-out link; <id> is
                                              the build whose pictures the owner said yes to, any other is refused.
                                              Refused too while something measured is wrong (not smooth, a blocked view).
                                              What the owner once turned down (owed.json) is listed: the yes covers it
  publish.py patch     <site> <dist> <id> <version>   a security fix with the same look goes live at once, and every build
                                              without the fix leaves the site (tools/site.sh checks that it may)
  publish.py rollback  <site> [version]       the live link points back at an earlier release (default: the one before,
                                              but never past a security fix unless the number is given)

Every build lives in b/<id>/ and never changes. A link is a small index.html whose <base> names one build, so a player
gets all files of one build or all files of another, never a mix, and nothing has to be rebuilt to go back.
phien-ban.json lists the releases, newest last. The last KEEP releases stay on the site; older ones are in GitHub Releases.
"""
import json, os, re, shutil, sys, time

KEEP = 3
# An earlier Godot build left a service worker in players' browsers that opens the old game first: this one removes it.
GOODBYE = """self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(caches.keys().then((k) => Promise.all(k.map((n) => caches.delete(n)))).then(() => self.registration.unregister())));
"""


def read(path, default=None):
    return json.load(open(path, encoding='utf-8')) if os.path.exists(path) else default


def write(path, data):
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f: f.write(data if isinstance(data, str) else json.dumps(data, ensure_ascii=False, indent=1) + '\n')


def point(site, folder, id, label):
    """<site>/<folder>/index.html opens build <id>."""
    html = open(f'{site}/b/{id}/index.html', encoding='utf-8').read()
    base = ('../' if folder else '') + f'b/{id}/'
    html, n = re.subn(r'<head[^>]*>', lambda m: f'{m[0]}\n<base href="{base}">\n<meta name="ban" content="{label}">', html, count=1)
    if n != 1: sys.exit('index.html không có <head>')
    write(os.path.join(site, folder, 'index.html'), html)


def go_live(site, entry):
    point(site, '', entry['id'], f"{entry['version']} ({entry['id']})")
    write(f'{site}/ban.json', entry)
    if os.path.isdir(f"{site}/b/{entry['id']}/tai-ve"): shutil.copytree(f"{site}/b/{entry['id']}/tai-ve", f'{site}/tai-ve', dirs_exist_ok=True)


def prune(site):
    log = read(f'{site}/phien-ban.json', []); live, trial = read(f'{site}/ban.json', {}), read(f'{site}/thu/ban.json', {})
    keep = {live.get('id'), trial.get('id')} | {e['id'] for e in log[-KEEP:]}
    for d in os.listdir(f'{site}/b'):
        if d not in keep: shutil.rmtree(f'{site}/b/{d}')


def adopt(site, version='0.18.0'):
    """First time only: the game that lies loose at the top of the site becomes the first numbered release."""
    if os.path.exists(f'{site}/ban.json') or not os.path.exists(f'{site}/index.html'): return
    id = 'cu'; os.makedirs(f'{site}/b/{id}')
    for f in os.listdir(site):
        if f not in ('.git', '.nojekyll', 'b', 'thu', 'index.service.worker.js'): shutil.move(f'{site}/{f}', f'{site}/b/{id}/{f}')
    page = f'{site}/b/{id}/index.html'; html = open(page, encoding='utf-8').read()
    write(page, re.sub(r'"serviceWorker":"[^"]*"', '"serviceWorker":""', html))
    if os.path.exists(f'{site}/index.service.worker.js'): write(f'{site}/index.service.worker.js', GOODBYE)
    entry = {'version': version, 'id': id, 'date': time.strftime('%Y-%m-%d')}
    write(f'{site}/phien-ban.json', [entry]); go_live(site, entry)


def files(d):
    return {os.path.relpath(os.path.join(r, f), d): open(os.path.join(r, f), 'rb').read() for r, _, fs in os.walk(d) for f in fs}


def candidate(site, dist, id, *found):
    """found: what smooth.mjs and the scan measured, and owed.json. A rough build may be tried, never released."""
    why = lambda files: [w for f in files for w in read(f, {}).get('why', [f'thiếu kết quả đo {os.path.basename(f)}'])]
    owed = [f for f in found if os.path.basename(f) == 'owed.json']
    os.makedirs(f'{site}/b', exist_ok=True); open(f'{site}/.nojekyll', 'w').close(); adopt(site)
    was = read(f'{site}/thu/ban.json', {}).get('id')
    if was and os.path.isdir(f'{site}/b/{was}') and files(f'{site}/b/{was}') == files(dist): id = was  # only notes or tests changed: the same game, so a yes to its pictures still holds
    if os.path.exists(f'{site}/b/{id}'): shutil.rmtree(f'{site}/b/{id}')
    shutil.copytree(dist, f'{site}/b/{id}')
    point(site, 'thu', id, f'bản thử {id}'); write(f'{site}/thu/ban.json', {'id': id, 'date': time.strftime('%Y-%m-%d %H:%M UTC', time.gmtime()), 'rough': why([f for f in found if f not in owed] or ['']), 'owed': why(owed)})
    if not os.path.exists(f'{site}/ban.json'): first = {'version': '0.18.0', 'id': id, 'date': time.strftime('%Y-%m-%d')}; write(f'{site}/phien-ban.json', [first]); go_live(site, first)  # a new site has no live build yet
    prune(site)


def release(site, version, seen):
    if not re.fullmatch(r'\d+\.\d+\.\d+', version): sys.exit('Số phiên bản có dạng 0.19.0')
    log, trial = read(f'{site}/phien-ban.json', []), read(f'{site}/thu/ban.json')
    if not trial: sys.exit('Chưa có bản thử nào')
    if trial['id'] != seen: sys.exit(f"Chủ dự án đồng ý với ảnh của bản {seen}, nhưng link thử đang là bản {trial['id']}: gửi ảnh của bản này rồi hỏi lại")
    if trial.get('rough'): sys.exit('Bản thử chưa đủ mượt để phát hành: ' + '; '.join(trial['rough']))
    if any(e['version'] == version for e in log): sys.exit(f'Phiên bản {version} đã phát hành rồi, chọn số khác')
    entry = {'version': version, 'id': trial['id'], 'date': time.strftime('%Y-%m-%d')}
    write(f'{site}/phien-ban.json', log + [entry]); go_live(site, entry); prune(site)
    return entry


def patch(site, dist, id, version):
    """An old build stays reachable at b/<id>/ and keeps the hole open for whoever knows the address, so all of them go."""
    log = read(f'{site}/phien-ban.json', [])
    if not re.fullmatch(r'\d+\.\d+\.\d+', version): sys.exit('Số phiên bản có dạng 0.18.1')
    if any(e['version'] == version for e in log): sys.exit(f'Phiên bản {version} đã phát hành rồi, chọn số khác')
    shutil.rmtree(f'{site}/b'); shutil.rmtree(f'{site}/thu', ignore_errors=True); shutil.copytree(dist, f'{site}/b/{id}')
    entry = {'version': version, 'id': id, 'date': time.strftime('%Y-%m-%d'), 'patch': True}
    write(f'{site}/phien-ban.json', log + [entry]); go_live(site, entry)
    point(site, 'thu', id, f'bản vá {id}'); write(f'{site}/thu/ban.json', {'id': id, 'date': entry['date'], 'rough': ['bản vá đang ở link chính rồi, chờ bản thử mới từ main']})
    return entry


def rollback(site, version=None):
    log, live = read(f'{site}/phien-ban.json', []), read(f'{site}/ban.json', {})
    at = next((i for i, e in enumerate(log) if e['version'] == live.get('version')), len(log))
    entry = next((e for e in log if e['version'] == version), None) if version else (log[at - 1] if at > 0 else None)
    if not version and live.get('patch'): sys.exit(f"Bản {live['version']} vá một lỗ hổng, quay lại là mở lại nó. Sửa tiếp bằng một bản vá mới; vẫn muốn quay lại thì nhập rõ số phiên bản")
    if not entry: sys.exit(f'Không có bản {version or "trước đó"} để quay lại')
    if not os.path.isdir(f"{site}/b/{entry['id']}"): sys.exit(f"Bản {entry['version']} không còn trên trang: giải nén gói từ Releases vào b/{entry['id']}/ rồi chạy lại")
    go_live(site, entry)
    return entry


if __name__ == '__main__':
    cmd, args = sys.argv[1], sys.argv[2:]
    done = {'candidate': candidate, 'release': release, 'patch': patch, 'rollback': rollback}[cmd](*args)
    print(json.dumps(done or read(f'{args[0]}/thu/ban.json'), ensure_ascii=False))
