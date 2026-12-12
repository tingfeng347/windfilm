"""Package just the portable source, audio and documentation."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from hashlib import sha256

root=Path(__file__).resolve().parent
parts=['.gitignore','README.md','Makefile','*.hpp','*.h','*.mm','*.metal','*.sh','*.py','zh.srt',
       'audio/.gitignore','audio/*.py','audio/*.mm','audio/*.md','audio/*.txt','audio/*.wav',
       'audio/stems/*.wav','out/cover.jpg','out/checks.json']
archive=root/'out'/'日出维修员-源码与分轨.zip'
members=sorted({p for pattern in parts for p in root.glob(pattern) if p.is_file()})
files={Path('sunrise-mechanic',p.relative_to(root)).as_posix():p for p in members}
assert all('sunrise-mechanic/'+name in files for name in ['main.mm','render.sh','still.sh','audio/mix.wav',
            'audio/dialogue.wav','audio/sigh.wav','verify.py','out/checks.json','out/cover.jpg'])
temp=archive.with_suffix('.part.zip')
with ZipFile(temp,'w',ZIP_DEFLATED,compresslevel=8) as output:
    for info,path in files.items():
        output.write(path,info)
with ZipFile(temp) as source:
    assert source.testzip() is None
    assert set(source.namelist())==set(files)
    for member,path in files.items():
        assert sha256(source.read(member)).digest()==sha256(path.read_bytes()).digest()
temp.replace(archive)
print(archive.name,len(members),'files',archive.stat().st_size,'bytes')
