"""python3 tools/publish_test.py"""
import json, os, sys, tempfile, unittest
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import publish as P


class Site(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.site = self.tmp.name + '/site'; os.mkdir(self.site)

    def build(self, text):
        d = f'{self.tmp.name}/d-{text}'; os.makedirs(d); P.write(d + '/index.html', f'<html><head><title>x</title></head>{text}</html>'); P.write(d + '/game.js', text); return d

    def candidate(self, text, id, why=()):
        smooth = f'{self.tmp.name}/s.json'; P.write(smooth, {'why': list(why)}); P.candidate(self.site, self.build(text), id, smooth)

    def live(self):
        html = open(self.site + '/index.html').read(); id = html.split('<base href="b/')[1].split('/')[0]
        return open(f'{self.site}/b/{id}/game.js').read()

    def test_a_candidate_never_touches_the_live_link(self):
        self.candidate('one', 'aaa'); self.candidate('two', 'bbb')
        self.assertEqual(self.live(), 'one'); self.assertIn('../b/bbb/', open(self.site + '/thu/index.html').read())

    def test_release_is_the_build_that_was_tried_and_rollback_undoes_it(self):
        self.candidate('one', 'aaa'); self.candidate('two', 'bbb')
        P.release(self.site, '0.19.0', 'bbb'); self.assertEqual(self.live(), 'two')
        P.rollback(self.site); self.assertEqual(self.live(), 'one')
        P.rollback(self.site, '0.19.0'); self.assertEqual(self.live(), 'two')

    def test_old_builds_go_but_live_and_the_last_three_stay(self):
        for i in range(7): self.candidate(f'v{i}', f'id{i}'); P.release(self.site, f'0.{20 + i}.0', f'id{i}')
        self.assertEqual(sorted(os.listdir(self.site + '/b')), ['id4', 'id5', 'id6'])
        with self.assertRaises(SystemExit): P.rollback(self.site, '0.20.0')

    def test_same_number_twice_and_odd_numbers_are_refused(self):
        self.candidate('one', 'aaa'); P.release(self.site, '0.19.0', 'aaa')
        for bad in ('0.19.0', '1', 'v2.0.0'):
            with self.assertRaises(SystemExit): P.release(self.site, bad, 'aaa')

    def test_a_rough_or_unmeasured_build_can_be_tried_but_not_released(self):
        self.candidate('one', 'aaa'); self.candidate('two', 'bbb', ['giật']); self.assertEqual(self.live(), 'one')
        with self.assertRaises(SystemExit): P.release(self.site, '0.19.0', 'bbb')
        P.candidate(self.site, self.build('three'), 'ccc')
        with self.assertRaises(SystemExit): P.release(self.site, '0.19.0', 'ccc')

    def test_one_yes_covers_the_pictures_it_was_given_for_and_no_other_build(self):
        self.candidate('one', 'aaa'); owed = f'{self.tmp.name}/owed.json'; P.write(owed, {'why': ['cây như tấm ván']}); fine = f'{self.tmp.name}/s.json'; P.write(fine, {'why': []})
        P.candidate(self.site, self.build('seen'), 'bbb', fine, owed); self.assertEqual(json.load(open(self.site + '/thu/ban.json'))['owed'], ['cây như tấm ván'])
        P.candidate(self.site, f'{self.tmp.name}/d-seen', 'b2b', fine, owed); self.assertEqual(json.load(open(self.site + '/thu/ban.json'))['id'], 'bbb')  # same game, newer notes
        P.candidate(self.site, self.build('changed after the yes'), 'ccc', fine, owed)
        with self.assertRaises(SystemExit): P.release(self.site, '0.19.0', 'bbb')
        self.assertEqual(self.live(), 'one'); P.release(self.site, '0.19.0', 'ccc'); self.assertEqual(self.live(), 'changed after the yes')

    def test_a_patch_goes_live_past_a_rough_try_out_and_no_build_with_the_hole_is_left(self):
        self.candidate('hole', 'aaa'); self.candidate('new look with the hole', 'bbb', ['chưa duyệt'])
        P.patch(self.site, self.build('fixed'), 'ccc', '0.18.1')
        self.assertEqual(self.live(), 'fixed'); self.assertEqual(os.listdir(self.site + '/b'), ['ccc'])
        self.assertIn('../b/ccc/', open(self.site + '/thu/index.html').read())
        for call in (lambda: P.rollback(self.site), lambda: P.release(self.site, '0.19.0', 'ccc'), lambda: P.patch(self.site, '', 'ddd', '0.18.1')):
            with self.assertRaises(SystemExit): call()
        self.candidate('next', 'eee'); P.release(self.site, '0.19.0', 'eee'); self.assertEqual(self.live(), 'next')
        P.rollback(self.site); self.assertEqual(self.live(), 'fixed')

    def test_the_game_that_lay_loose_becomes_the_first_release(self):
        P.write(self.site + '/index.html', '<head></head>{"serviceWorker":"index.service.worker.js"}'); P.write(self.site + '/game.js', 'loose'); P.write(self.site + '/index.service.worker.js', 'old')
        self.candidate('two', 'bbb')
        self.assertEqual(self.live(), 'loose'); self.assertIn('unregister', open(self.site + '/index.service.worker.js').read())
        self.assertEqual(json.load(open(self.site + '/ban.json'))['version'], '0.18.0')


unittest.main()
