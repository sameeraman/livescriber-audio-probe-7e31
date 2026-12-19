import os, subprocess as sp, sys, time
from pathlib import Path
mode=sys.argv[1]
d=Path('results',mode).resolve()
d.mkdir(parents=True,exist_ok=True)
def wait(names, seconds):
    for _ in range(seconds):
        if any((d/n).exists() for n in names) or app.poll() is not None: return
        time.sleep(1)
with (d/'app.log').open('w') as log:
    app=sp.Popen(['build/Build/Products/Debug/livescriber.app/Contents/MacOS/livescriber',mode,str(Path('control.raw').resolve())],env=dict(os.environ,RESULTS=str(d)),stdout=log,stderr=log)
    try:
        wait(['ready','failed'], 120)
        if not (d/'ready').exists() and not (d/'failed').exists():
            sp.run(['sample',str(app.pid),'1','-file',d/'trace.txt'])
            (d/'failed').write_text('timeout')
        if mode=='native':
            start=time.monotonic()
            try:
                player=sp.Popen(['afplay','speech.mp3'])
                for second in (1,12,24):
                    time.sleep(max(0,start+second-time.monotonic()))
                    sp.run(['screencapture','-x',d/f'live-{second:02}.png'],timeout=5)
                rc=player.wait(timeout=21)
                (d/'playback').write_text(f'rc={rc} duration={time.monotonic()-start}')
            except sp.TimeoutExpired: (d/'playback').write_text('timeout')
        sp.run(['screencapture','-x',d/'screen.png'],timeout=10)
        wait(['done','failed'],65)
    finally:
        app.kill(); app.wait()
for p in d.iterdir():
    if p.suffix not in ['.png','.raw']:print(p.name,p.read_text(errors='replace')[-1500:])
if not (d/'done').exists() or not (d/'session.md').exists() or (mode=='native' and not (d/'system.raw').exists()): sys.exit(1)
