import jiwer,re,json
from pathlib import Path
def norm(s):
    return ' '.join(re.findall('[a-z0-9]+',s.lower().replace('’','').replace("'",'').replace('mr.', 'mister ')))
actual=re.sub('^## .*$', '',Path('results/native/session.md').read_text().split('---')[1],flags=re.M).strip()
assert actual and Path('results/native/playback').read_text().startswith('rc=0 ')
m=jiwer.process_words(norm(Path('reference.txt').read_text()),norm(actual))
print(json.dumps(dict(accuracy=round(max(0,100-100*m.wer),2),WER=m.wer,hits=m.hits,substitutions=m.substitutions,deletions=m.deletions,insertions=m.insertions)))
