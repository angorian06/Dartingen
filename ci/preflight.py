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
parts = json.loads((media/'parts.json').read_text())
assert {k:len(v) for k,v in parts.items()} == dict(tip=20,body=30,wing=100)
for group in parts.values():
    for item in group:
        assert len(item['bonus'])==3 and 1<=item['level']<=20
        for row in item['segments']:
            assert len(row)==5 and row[4] in range(4) and row[1]>row[0]
for f in ['pub.jpg','word.png','sisal.webp','pinch.png']+[f'wing{i}.png' for i in range(100)]+[f'{i:02}.webp' for i in range(27)]:
    assert (media/f).stat().st_size>0,f
print('OK: plist, scheme, native sources, 150 parts, 131 images')
