import subprocess, shutil, sys
p='.github/workflows/ci.yml'
bak='/private/tmp/claude-501/-Users-nguyenanhkiet-Playground-flutter-starter/ba9282fc-d36b-4d84-bc84-7771dc4b1bcd/scratchpad/ci.yml.bak'
shutil.copy(p,bak)
orig=open(p).read()
muts={
 'continue-on-error on analyze': ("      - name: Analyze code\n        if:", "      - name: Analyze code\n        continue-on-error: true\n        if:"),
 'continue-on-error on test': ("      - name: Run tests (random order)\n        if:", "      - name: Run tests (random order)\n        continue-on-error: true\n        if:"),
 "analyze gated on run == 'false'": ("      - name: Analyze code\n        if: steps.scope.outputs.run == 'true'", "      - name: Analyze code\n        if: steps.scope.outputs.run == 'false'"),
 'format without --set-exit-if-changed': ("dart format --output=none --set-exit-if-changed lib", "dart format --output=none lib"),
 'flutter analyze || true': ("        run: flutter analyze\n", "        run: flutter analyze || true\n"),
 'lib/.* in the inert-path regex': ("grep -Ev '^(docs/.*|.*\\.md)$'", "grep -Ev '^(docs/.*|lib/.*|.*\\.md)$'"),
}
out=[]
try:
  for name,(a,b) in muts.items():
    assert orig.count(a)==1, name
    open(p,'w').write(orig.replace(a,b))
    r=subprocess.run(['flutter','test','test/tooling/ci_gate_steps_enforced_test.dart'],capture_output=True,text=True)
    fails=[l.strip() for l in r.stdout.splitlines() if l.strip().startswith('/') and 'ci_gate_steps_enforced_test.dart:' in l]
    verdict='KILLED' if r.returncode!=0 else 'SURVIVED'
    out.append(f'== {name}: {verdict} (exit {r.returncode})')
    out += ['   '+f.split('.dart: ',1)[1] for f in fails]
finally:
  shutil.copy(bak,p)
print('\n'.join(out))
