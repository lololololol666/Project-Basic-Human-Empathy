#!/usr/bin/env python3
"""Slaiclind Phase 1: local, synthetic corporate simulation."""
import argparse
from contextlib import contextmanager
import hashlib
import http.server
import ipaddress
import json
import os
from pathlib import Path
import random
import secrets
import shlex
import sqlite3
import sys
import threading
import time
import webbrowser
import zipfile

ROOT = Path(__file__).resolve().parent
HOME = Path(os.environ.get('SLAICLIND_HOME', str(ROOT.parent))).expanduser()
DB = HOME / 'data' / 'world.sqlite3'
VERSION = '0.1.0'
DEPTS = ['Executive', 'Research', 'Finance', 'Operations', 'IT', 'Security']
FIRST = ['Mara','Elias','Nadia','Theo','Avery','Iris','Jules','Sana','Lena','Devon','Niko','Ari','Mina','Ravi','Rowan','Tessa','Micah','Sofia']
LAST = ['Chen','Vale','Morrow','Park','Reed','Sato','Khan','Cross','Diaz','Brooks','Novak','Shaw','Ellis','Singh','Bell','Ford']

SCHEMA = '''
CREATE TABLE IF NOT EXISTS state (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS employees (id TEXT PRIMARY KEY, name TEXT, dept TEXT, role TEXT, trait TEXT);
CREATE TABLE IF NOT EXISTS machines (id TEXT PRIMARY KEY, dept TEXT, kind TEXT, description TEXT);
CREATE TABLE IF NOT EXISTS files (id TEXT PRIMARY KEY, machine TEXT, name TEXT, content TEXT, viewed INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS mail (id INTEGER PRIMARY KEY AUTOINCREMENT, turn INTEGER, sender TEXT, recipient TEXT, subject TEXT, body TEXT, read INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS journal (id INTEGER PRIMARY KEY AUTOINCREMENT, turn INTEGER, text TEXT);
CREATE TABLE IF NOT EXISTS events (id INTEGER PRIMARY KEY AUTOINCREMENT, turn INTEGER, text TEXT);
CREATE TABLE IF NOT EXISTS history (id INTEGER PRIMARY KEY AUTOINCREMENT, turn INTEGER, command TEXT);
'''

@contextmanager
def conn():
    DB.parent.mkdir(parents=True, exist_ok=True)
    c = sqlite3.connect(DB, timeout=10)
    c.row_factory = sqlite3.Row
    c.execute('PRAGMA busy_timeout=10000')
    try:
        with c:
            yield c
    finally:
        c.close()

def get(c, k):
    r = c.execute('SELECT value FROM state WHERE key=?',(k,)).fetchone()
    return r[0] if r else None

def put(c,k,v):
    c.execute('INSERT INTO state VALUES (?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value',(k,str(v)))

def rows(c,sql,args=()):
    return [dict(r) for r in c.execute(sql,args)]

def initialize(seed=None):
    with conn() as c:
        c.executescript(SCHEMA)
        c.execute('BEGIN IMMEDIATE')
        if get(c,'seed') is not None:
            return False
        seed = int(seed) if seed is not None else secrets.randbits(63)
        r = random.Random(seed)
        name = r.choice(['Meridian','Aster','Northline','Vireo','Kestrel','Cinder','Halcyon','Orchid']) + ' ' + r.choice(['Dynamics','Systems','Industries','Technologies','Group'])
        project = r.choice(['LANTERN','ORBIT','SABLE','HARBOR','MOSAIC','QUARTZ']) + '-' + str(r.randint(100,999))
        for k,v in {'seed':seed,'company':name,'project':project,'turn':0,'mission':'active','version':VERSION}.items(): put(c,k,v)
        used=set()
        for d in DEPTS:
            for i,role in enumerate(['Director','Analyst','Specialist','Coordinator']):
                n=r.choice(FIRST)+' '+r.choice(LAST)
                while n in used: n=r.choice(FIRST)+' '+r.choice(LAST)
                used.add(n)
                c.execute('INSERT INTO employees VALUES (?,?,?,?,?)',(f'E{len(used):03}',n,d,role,r.choice(['methodical','reserved','outgoing','inquisitive','pragmatic'])))
        for i,d in enumerate(DEPTS,1):
            c.execute('INSERT INTO machines VALUES (?,?,?,?)',(f'CORP-{i:02}',d,'simulated','Department file workspace (synthetic)'))
        c.execute('INSERT INTO machines VALUES (?,?,?,?)',('WIN11','Operations','external','Optional Windows 11 lab workstation; not remotely managed'))
        c.execute('INSERT INTO machines VALUES (?,?,?,?)',('MAIL-01','IT','simulated','Internal messaging archive'))
        code='SL-'+hashlib.sha256(f'{seed}:approval'.encode()).hexdigest()[:8].upper()
        docs=[('F001','CORP-01','welcome.txt',f'{name}\nInternal orientation archive. All records are fictional.\nUse mail and department workspaces to locate approved evidence.'),
              ('F002','CORP-02','project-brief.txt',f'Project {project}\nPrototype evaluation and internal review. Finance holds the approval record.'),
              ('F003','CORP-03','approval-record.txt',f'Project: {project}\nApproval reference: {code}\nStatus: APPROVED\nFictional training record.'),
              ('F004','CORP-04','handover.txt',f'Operations handover: {project} review pending. See the Research project brief for the relevant department.'),
              ('F005','CORP-05','service-register.txt','MAIL-01: internal messages\nCORP-01 through CORP-06: simulated workspaces\nWIN11: optional physical lab VM connection test only.'),
              ('F006','CORP-06','training-policy.txt','Only generated records and designated game services are in scope. No real accounts, third-party networks or personal files.'),
              ('F007','WIN11','workstation-note.txt',f'{name}\n{project}: synthetic Operations workstation note.\nThe Windows setup kit contains a matching physical copy.'),
              ('F008','MAIL-01','archive-index.txt','Use mail to list internal messages and read <message ID> to inspect one.')]
        c.executemany('INSERT INTO files(id,machine,name,content) VALUES (?,?,?,?)',docs)
        names={d:c.execute('SELECT name FROM employees WHERE dept=? AND role=?',(d,'Director')).fetchone()[0] for d in DEPTS}
        c.executemany('INSERT INTO mail(turn,sender,recipient,subject,body) VALUES (?,?,?,?,?)',[
            (0,'Training Office','Player','Case 001: approved archive review',f'Locate the approval reference for project {project}. Start with Research or Operations. You have read access to all listed synthetic archives. Read the source file, then submit the reference with submit <reference>.'),
            (0,names['Research'],names['Finance'],f'{project} review','The project brief is ready. Please archive the signed approval record in Finance.'),
            (0,names['Operations'],names['Research'],'Handover','We need the approval reference for the handover. The Research brief identifies the record owner.'),
            (0,names['Security'],'All departments','Training environment','Only simulated records are in scope. The security log tracks archive access and case activity.')])
        c.execute('INSERT INTO events(turn,text) VALUES (0,?)',('Corporate simulation initialized.',))
        return True

HELP = '''SLAICLIND FIELD MANUAL | PHASE 1
help                     Show this manual
status / company         Case progress and company identity
departments              List corporate departments
employees [department]   List simulated employees
machines                 List workstations and workspaces
mail                     List internal messages
read <message ID>        Read a message (example: read 1)
files [machine ID]       List synthetic files (example: files CORP-02)
view <file ID>           Read a file (example: view F002)
mission                  Current case objective
submit <reference>       Submit the approval reference from your evidence
advance [1-5]            Advance the corporate clock (one hour per turn)
logs                     View in-game activity log
journal                  Review your notes
note <text>              Save a case note
history                  Recent commands
save                     Confirm saved state (automatic after each command)
clear                    Clear terminal display only
exit                     Leave the terminal (CLI only)

All commands operate on generated game data, not the host shell.
Phase 1: archive investigation and clock simulation. No exploitation or real network scanning.'''

def fmt(records, fields):
    if not records: return '(no records)'
    widths=[max(len(label),*(len(str(row[k])) for row in records)) for k,label in fields]
    return '  '.join(label.ljust(w) for (_,label),w in zip(fields,widths))+'\n'+'  '.join('-'*w for w in widths)+'\n'+'\n'.join('  '.join(str(row[k]).ljust(w) for (k,_),w in zip(fields,widths)).rstrip() for row in records)

def snapshot(c):
    turn=int(get(c,'turn'))
    return {'company':get(c,'company'),'project':get(c,'project'),'turn':turn,'clock':f'Day {turn//24+1} / {turn%24:02}:00','mission':get(c,'mission'),'employees':c.execute('SELECT COUNT(*) FROM employees').fetchone()[0],'machines':c.execute('SELECT COUNT(*) FROM machines').fetchone()[0],'unread':c.execute('SELECT COUNT(*) FROM mail WHERE read=0').fetchone()[0],'evidence':c.execute('SELECT COUNT(*) FROM files WHERE viewed=1').fetchone()[0],'events':rows(c,'SELECT turn,text FROM events ORDER BY id DESC LIMIT 8'),'version':VERSION}

def mission(c):
    if get(c,'mission')=='complete': return 'CASE 001 COMPLETE | Approval reference verified. Continue exploring or advance the clock.'
    return f'CASE 001 | Approved archive review\nLocate the approval reference for {get(c,"project")}. Read the source document and use submit <reference>. Begin with mail.'

def advance(c,n):
    turn=int(get(c,'turn'))
    for t in range(turn+1,turn+n+1):
        r=random.Random(f'{get(c,"seed")}:{t}')
        staff=rows(c,'SELECT name,dept FROM employees ORDER BY id')
        a,b=r.sample(staff,2)
        topic,body=r.choice([('Review scheduling','Please confirm the next internal review window.'),('Archive maintenance','The synthetic departmental archive has been indexed.'),('Handover update','The handover checklist is ready for the next shift.'),('Policy reminder','Please keep the training records within the designated workspace.'),('Project update',f'The {get(c,"project")} review is continuing as scheduled.')])
        c.execute('INSERT INTO mail(turn,sender,recipient,subject,body) VALUES (?,?,?,?,?)',(t,a['name'],b['name'],topic,body))
        c.execute('INSERT INTO events(turn,text) VALUES (?,?)',(t,f'{a["dept"]}: internal message generated ({topic}).'))
    put(c,'turn',turn+n)
    return f'Advanced {n} hour(s). {n} new internal message(s).'

def command(line):
    if not isinstance(line,str) or len(line)>1000: return 'Command exceeds 1,000 characters.'
    try: parts=shlex.split(line)
    except ValueError: return 'Invalid quotation. Use help for examples.'
    if not parts: return ''
    op=parts[0].lower(); arg=' '.join(parts[1:]);
    with conn() as c:
        c.execute('BEGIN IMMEDIATE')
        turn=int(get(c,'turn'))
        if op not in ('history','clear','exit'): c.execute('INSERT INTO history(turn,command) VALUES (?,?)',(turn,line))
        if op=='help': return HELP
        if op in ('status','company'):
            s=snapshot(c); return f'{s["company"]}\nProject: {s["project"]}\nClock: {s["clock"]}\nCase: {s["mission"]}\nEmployees: {s["employees"]} | Machines: {s["machines"]} | Unread mail: {s["unread"]} | Evidence read: {s["evidence"]}'
        if op=='departments': return '\n'.join(DEPTS)
        if op=='employees':
            if arg and arg.lower() not in [d.lower() for d in DEPTS]: return 'Unknown department. Use departments.'
            return fmt(rows(c,'SELECT * FROM employees WHERE (?="" OR lower(dept)=lower(?)) ORDER BY id',(arg,arg)), [('id','ID'),('name','NAME'),('dept','DEPT'),('role','ROLE'),('trait','TRAIT')])
        if op=='machines': return fmt(rows(c,'SELECT * FROM machines ORDER BY id'),[('id','ID'),('dept','DEPT'),('kind','TYPE'),('description','DESCRIPTION')])
        if op=='mail': return fmt(rows(c,'SELECT id,turn,sender,subject,CASE read WHEN 0 THEN "NEW" ELSE "READ" END AS state FROM mail ORDER BY id DESC LIMIT 40'),[('id','ID'),('turn','HOUR'),('state','STATE'),('sender','FROM'),('subject','SUBJECT')])
        if op=='read':
            m=c.execute('SELECT * FROM mail WHERE id=?',(arg,)).fetchone()
            if not m: return 'Message not found. Use mail.'
            c.execute('UPDATE mail SET read=1 WHERE id=?',(m['id'],)); return f'FROM: {m["sender"]}\nTO: {m["recipient"]}\nSUBJECT: {m["subject"]}\n\n{m["body"]}'
        if op=='files':
            return fmt(rows(c,'SELECT id,machine,name,CASE viewed WHEN 0 THEN "NEW" ELSE "READ" END AS state FROM files WHERE (?="" OR machine=upper(?)) ORDER BY id',(arg,arg)),[('id','ID'),('machine','MACHINE'),('name','FILE'),('state','STATE')])
        if op=='view':
            f=c.execute('SELECT * FROM files WHERE id=upper(?)',(arg,)).fetchone()
            if not f: return 'File not found. Use files.'
            c.execute('UPDATE files SET viewed=1 WHERE id=?',(f['id'],)); c.execute('INSERT INTO events(turn,text) VALUES (?,?)',(turn,f'Archive access: {f["id"]} ({f["machine"]}).'))
            return f'{f["machine"]}/{f["name"]}\n\n{f["content"]}'
        if op=='mission': return mission(c)
        if op=='submit':
            if get(c,'mission')=='complete': return 'Case already completed.'
            f=c.execute('SELECT content,viewed FROM files WHERE id="F003"').fetchone()
            expected=f['content'].split('Approval reference: ')[1].split('\n')[0]
            if not f['viewed']: return 'Read the source document before submitting evidence.'
            if arg.upper()!=expected: return 'Reference not verified. Check your source document.'
            put(c,'mission','complete'); c.execute('INSERT INTO events(turn,text) VALUES (?,?)',(turn,'Case 001 completed: evidence verified.')); return 'CASE COMPLETE | Evidence verified. Your progress is saved.'
        if op=='advance':
            try: n=int(arg or '1')
            except ValueError: return 'Use advance followed by 1-5.'
            if not 1<=n<=5: return 'Choose 1-5 hours.'
            return advance(c,n)
        if op=='logs': return fmt(rows(c,'SELECT turn,text FROM events ORDER BY id DESC LIMIT 40'),[('turn','HOUR'),('text','EVENT')])
        if op=='journal': return fmt(rows(c,'SELECT turn,text FROM journal ORDER BY id DESC LIMIT 40'),[('turn','HOUR'),('text','NOTE')])
        if op=='note':
            if not arg: return 'Use note <text>.'
            c.execute('INSERT INTO journal(turn,text) VALUES (?,?)',(turn,arg)); return 'Note saved.'
        if op=='history': return fmt(rows(c,'SELECT turn,command FROM history ORDER BY id DESC LIMIT 25'),[('turn','HOUR'),('command','COMMAND')])
        if op=='save': return 'Progress is saved automatically in the local database.'
        if op=='clear': return ''
        if op=='exit': return 'Close this browser tab or type exit in the standalone terminal.'
        return 'Unknown game command. Type help. Host shell commands are not executed.'

def export_windows():
    with conn() as c:
        payload={'company':get(c,'company'),'project':get(c,'project'),'files':rows(c,'SELECT name,content FROM files WHERE machine="WIN11"')}
    out=HOME/'Windows-Setup.zip'; tmp=out.with_suffix('.tmp')
    with zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED) as z:
        for p in sorted((ROOT.parent/'windows').iterdir()):
            if p.is_file(): z.write(p,p.name)
        z.writestr('corporate.json',json.dumps(payload,indent=2,ensure_ascii=True))
    tmp.replace(out)
    return out

class Server(http.server.ThreadingHTTPServer):
    daemon_threads=True
    allow_reuse_address=True

class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def send_bytes(self,status,content,ctype):
        self.send_response(status); self.send_header('Content-Type',ctype); self.send_header('Content-Length',str(len(content))); self.send_header('Cache-Control','no-store'); self.send_header('X-Content-Type-Options','nosniff'); self.send_header('Content-Security-Policy',"default-src 'self'; script-src 'self'; style-src 'self'; connect-src 'self'; frame-ancestors 'none'"); self.end_headers(); self.wfile.write(content)
    def j(self,body,status=200): self.send_bytes(status,json.dumps(body).encode(),'application/json; charset=utf-8')
    def valid_host(self): return self.headers.get('Host')==f'127.0.0.1:{self.server.server_port}'
    def do_GET(self):
        if not self.valid_host(): return self.j({'error':'Invalid host'},403)
        if self.path=='/api/state':
            with conn() as c: return self.j(snapshot(c))
        static={'/':('index.html','text/html; charset=utf-8'),'/style.css':('style.css','text/css; charset=utf-8'),'/app.js':('app.js','text/javascript; charset=utf-8')}
        if self.path not in static: return self.j({'error':'Not found'},404)
        file,kind=static[self.path]; self.send_bytes(200,(ROOT/'web'/file).read_bytes(),kind)
    def do_POST(self):
        if not self.valid_host() or self.headers.get('Origin')!=f'http://127.0.0.1:{self.server.server_port}': return self.j({'error':'Local dashboard only'},403)
        if self.path!='/api/command': return self.j({'error':'Not found'},404)
        try:
            length=int(self.headers.get('Content-Length','0'))
            if not 0<length<=4096: return self.j({'error':'Invalid request size'},400)
            data=json.loads(self.rfile.read(length)); line=data['command']
            if not isinstance(line,str): raise ValueError()
        except (ValueError,KeyError,TypeError): return self.j({'error':'Invalid command'},400)
        try:
            result=command(line)
            with conn() as c: state=snapshot(c)
            self.j({'output':result,'state':state})
        except sqlite3.Error: self.j({'error':'Database busy or unavailable. Retry.'},503)

def dashboard(port,open_browser):
    try: server=Server(('127.0.0.1',port),Handler)
    except OSError as e: print(f'Cannot start dashboard: {e}. Try another port with --port.'); return 1
    url=f'http://127.0.0.1:{server.server_port}/'
    print(f'Slaiclind dashboard: {url}\nKeep this terminal open. Ctrl+C stops the dashboard.',flush=True)
    if open_browser: threading.Thread(target=lambda:webbrowser.open(url),daemon=True).start()
    try: server.serve_forever()
    except KeyboardInterrupt: pass
    finally: server.server_close()
    return 0

def terminal():
    print('SLAICLIND | PHASE 1\nType help for commands. Type exit to leave.\n'+command('mission'))
    while True:
        try: line=input('slaiclind> ')
        except (EOFError,KeyboardInterrupt): print(); return 0
        if line.strip().lower()=='exit': return 0
        if line.strip().lower()=='clear': print('\033[2J\033[H',end=''); continue
        print(command(line))

def link_test(ip,port):
    try:
        addr=ipaddress.IPv4Address(ip)
        if addr not in ipaddress.IPv4Network('26.0.0.0/8'): raise ValueError()
    except ValueError: print('Enter the Bazzite Radmin IPv4 address (26.x.x.x).'); return 1
    token=secrets.token_hex(16); received=threading.Event()
    class LinkHandler(http.server.BaseHTTPRequestHandler):
        def log_message(self,*args): pass
        def do_GET(self):
            if not secrets.compare_digest(self.path,'/link/'+token): self.send_error(404); return
            body=b'SLAICLIND LINK OK\n'; self.send_response(200); self.send_header('Content-Type','text/plain'); self.send_header('Content-Length',str(len(body))); self.end_headers(); self.wfile.write(body); received.set()
    try: server=Server((str(addr),port),LinkHandler)
    except OSError as e: print(f'Cannot bind Radmin address: {e}. No network settings changed.'); return 1
    server.timeout=0.5
    print(f'Windows link test (5-minute limit)\nBazzite Radmin IP: {addr}\nPort: {server.server_port}\nToken: {token}\nRun Test-Link.bat in the Windows kit. Do not share the token outside your lab.',flush=True)
    deadline=time.monotonic()+300
    try:
        while not received.is_set() and time.monotonic()<deadline: server.handle_request(); received.wait(0.1)
    except KeyboardInterrupt: pass
    finally: server.server_close()
    if received.is_set(): print('PASS: Windows reached the fixed test endpoint. Listener closed.'); return 0
    print('No successful test received. Listener closed. No firewall or network settings changed.'); return 1

def main():
    p=argparse.ArgumentParser(); sub=p.add_subparsers(dest='mode',required=True)
    i=sub.add_parser('init'); i.add_argument('--seed',type=int)
    d=sub.add_parser('dashboard'); d.add_argument('--port',type=int,default=8766); d.add_argument('--no-browser',action='store_true')
    sub.add_parser('terminal'); sub.add_parser('export-windows'); sub.add_parser('status')
    l=sub.add_parser('link-test'); l.add_argument('--ip',required=True); l.add_argument('--port',type=int,default=8767)
    a=p.parse_args()
    if a.mode=='link-test': return link_test(a.ip,a.port)
    created=initialize(getattr(a,'seed',None))
    if a.mode=='init': print('New world created.' if created else 'Existing world preserved.'); print(command('status')); return 0
    if a.mode=='export-windows': print(export_windows()); return 0
    if a.mode=='status': print(command('status')); return 0
    if a.mode=='terminal': return terminal()
    if a.mode=='dashboard': return dashboard(a.port,not a.no_browser)

if __name__=='__main__': sys.exit(main())
