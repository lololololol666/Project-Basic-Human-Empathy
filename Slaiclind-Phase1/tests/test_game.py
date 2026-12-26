import importlib.util
import json
import os
from pathlib import Path
import re
import tempfile
import threading
import unittest
import urllib.request
import urllib.error
import zipfile

spec=importlib.util.spec_from_file_location('game',Path(__file__).resolve().parents[1]/'app'/'game.py')
game=importlib.util.module_from_spec(spec); spec.loader.exec_module(game)

class Phase1(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(); game.HOME=Path(self.temp.name); game.DB=game.HOME/'data'/'world.sqlite3'; self.assertTrue(game.initialize(12345))
    def tearDown(self): self.temp.cleanup()
    def test_world_and_persistence(self):
        with game.conn() as c: start=game.snapshot(c)
        self.assertEqual((start['employees'],start['machines']), (24,8)); self.assertEqual(start['unread'],4)
        self.assertIn('3 new',game.command('advance 3')); self.assertIn('saved',game.command('note follow up'))
        self.assertFalse(game.initialize(2))
        with game.conn() as c: final=game.snapshot(c)
        self.assertEqual(start['company'],final['company']); self.assertEqual(final['turn'],3); self.assertEqual(final['unread'],7)
        self.assertIn('follow up',game.command('journal'))
    def test_case(self):
        self.assertIn('Read the source',game.command('submit INVALID'))
        self.assertIn('Research',game.command('read 1')); self.assertIn('Finance',game.command('view F002'))
        ref=re.search(r'Approval reference: (SL-[A-F0-9]+)',game.command('view F003')).group(1)
        self.assertIn('not verified',game.command('submit WRONG'))
        self.assertIn('CASE COMPLETE',game.command('submit '+ref)); self.assertIn('COMPLETE',game.command('mission'))
        self.assertFalse(game.initialize(1)); self.assertIn('COMPLETE',game.command('mission'))
    def test_scope_and_validation(self):
        self.assertIn('not executed',game.command('touch /tmp/slaiclind-test'))
        self.assertIn('not found',game.command('view ../../etc/passwd'))
        self.assertIn('Choose',game.command('advance 1000')); self.assertIn('Unknown department',game.command('employees wrong'))
        self.assertIn('Invalid quotation',game.command('note "'))
    def test_windows_export(self):
        out=game.export_windows()
        with zipfile.ZipFile(out) as z:
            self.assertEqual(set(z.namelist()),{'Setup-Corporate.bat','Setup-Corporate.ps1','Test-Link.bat','Test-Link.ps1','corporate.json'})
            d=json.loads(z.read('corporate.json')); self.assertEqual(d['files'][0]['name'],'workstation-note.txt')
            with game.conn() as c: self.assertEqual(d['company'],game.get(c,'company'))
    def test_dashboard(self):
        server=game.Server(('127.0.0.1',0),game.Handler); thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        url=f'http://127.0.0.1:{server.server_port}'
        try:
            with urllib.request.urlopen(url) as r: self.assertIn(b'SLAICLIND',r.read())
            for path in ['/style.css','/app.js','/api/state']:
                with urllib.request.urlopen(url+path) as r: self.assertEqual(r.status,200)
            req=urllib.request.Request(url+'/api/command',data=b'{"command":"advance 2"}',headers={'Content-Type':'application/json','Origin':url})
            with urllib.request.urlopen(req) as r: self.assertEqual(json.load(r)['state']['turn'],2)
            req=urllib.request.Request(url+'/api/command',data=b'{"command":"advance 2"}',headers={'Origin':'https://example.org'})
            with self.assertRaises(urllib.error.HTTPError) as e: urllib.request.urlopen(req)
            self.assertEqual(e.exception.code,403)
            with self.assertRaises(urllib.error.HTTPError) as e: urllib.request.urlopen(url+'/../game.py')
            self.assertEqual(e.exception.code,404)
        finally: server.shutdown();server.server_close();thread.join()
if __name__=='__main__': unittest.main(verbosity=2)
