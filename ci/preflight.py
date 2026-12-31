import json, plistlib, xml.etree.ElementTree as ET
from pathlib import Path
def plist(f):
    return plistlib.loads(Path(f).read_bytes())
for f in ['Info.plist','PrivacyInfo.xcprivacy','OcheDarts.entitlements']: plist(f)
o = plist('OcheDarts.xcodeproj/project.pbxproj')['objects']
scheme = ET.parse('OcheDarts.xcodeproj/xcshareddata/xcschemes/OcheDarts.xcscheme')
target = o[scheme.find('.//BuildableReference').get('BlueprintIdentifier')]
files = {o[o[f]['fileRef']]['path'] for phase in target['buildPhases'] for f in o[phase]['files']}
assert files == {'Media','Assets.xcassets','PrivacyInfo.xcprivacy'} | {p.name for p in Path('.').glob('*.swift')}
assert all(Path(f).exists() for f in files)
assert all('WKWebView' not in p.read_text() for p in Path('.').glob('*.swift'))
media = Path('Media')
from itertools import product
import struct,os
catalog = json.loads((media/'assembly.json').read_text())
assert catalog['pxPerUnit']==8
parts={p['id']:p for p in catalog['parts']}
groups=[[parts[f'{k}{i:02}'] for i in range(1,n+1)] for k,n in zip('PBSF',[10,20,20,20])]
assert len(parts)==len(catalog['parts'])==70
for p in parts.values():
    assert p['file']==p['id']+'.png'
    raw=(media/p['file']).read_bytes()
    assert raw[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',raw[16:24])==(p['width'],p['height'])
    assert p['in']==[p['width']//2,0] and p['out'][0]==p['in'][0]
    assert 0<p['out'][1]<=p['height'] and len(p['radius'])==p['height']
    assert max(p['radius'])<=p['width']/2 and 1<=p['level']<=20 and len(p['bonus'])==3
    assert p['layer']==dict(P=0,B=3,S=2,F=1)[p['id'][0]]
count=0
for kit in product(*groups):
    end=0
    extent=0
    for p in kit:
        top=end-p['in'][1]
        assert top<=extent
        extent=max(extent,top+p['height'])
        end=top+p['out'][1]
    assert extent==end
    count+=1
assert count==80000
for f in ['pub.jpg','word.png','sisal.webp','pinch.png']+[f'{i:02}.webp' for i in range(27)]:
    assert (media/f).stat().st_size>0,f
# GitHub browser uploads leave obsolete assets in the repo. Keep these
# out of the disposable Codemagic build's copied resource folder.
if os.getenv('CM_BUILD_DIR') and Path(os.environ['CM_BUILD_DIR']).resolve()==Path.cwd():
    for filename in ['parts.json']+[f'wing{i}.png' for i in range(100)]:
        old=media/filename
        if old.is_file():
            archive=Path('build/obsolete-dart-assets')
            archive.mkdir(exist_ok=True,parents=True)
            old.replace(archive/filename)
print('OK: native project, 70 parts, 80000 assemblies')
