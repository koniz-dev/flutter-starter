import subprocess, shutil, os
S='/private/tmp/claude-501/-Users-nguyenanhkiet-Playground-flutter-starter/ba9282fc-d36b-4d84-bc84-7771dc4b1bcd/scratchpad'
new='test/tooling/claude_md_checks_table_test.dart'
old='test/tooling/claude_md_checks_table_old_test.dart'
# The pre-change test, from origin/main.
open(old,'w').write(subprocess.run(['git','show','origin/main:'+new],capture_output=True,text=True).stdout)
def run(t):
  r=subprocess.run(['flutter','test',t],capture_output=True,text=True)
  last=[l for l in r.stdout.splitlines() if l.strip()][-1]
  return r.returncode, last.split(': ',1)[-1] if ': ' in last else last
muts=[]
def m_inline():
  open('.github/workflows/zz_mutant.yml','w').write('name: Mutant\non: [push, pull_request]\njobs:\n  a:\n    name: Mutant\n    runs-on: ubuntu-latest\n    steps:\n      - run: true\n')
  return lambda: os.remove('.github/workflows/zz_mutant.yml')
def m_rename():
  p='.github/workflows/ci.yml'; shutil.copy(p,S+'/ci.bak'); s=open(p).read()
  open(p,'w').write(s.replace('    name: Quality gate\n','    name: Quality checks\n',1))
  return lambda: shutil.copy(S+'/ci.bak',p)
def m_heading():
  p='CLAUDE.md'; shutil.copy(p,S+'/claude.bak'); s=open(p).read()
  open(p,'w').write(s.replace('### Which checks a PR gets','### Checks on a PR',1))
  return lambda: shutil.copy(S+'/claude.bak',p)
out=[]
try:
  for name,m in [('PR workflow with inline on: [push, pull_request]',m_inline),('job renamed from Quality gate',m_rename),('section heading renamed',m_heading)]:
    undo=m()
    try:
      oc,ol=run(old); nc,nl=run(new)
    finally:
      undo()
    out.append(f'== {name}\n   before (origin/main test): exit {oc} - {ol}\n   after  (this branch):      exit {nc} - {nl}')
finally:
  os.remove(old)
print('\n'.join(out))
