# Self-QA before closing

PASS: all3criteria have named artifacts. Owning session inspected before4FAIL/2PASS, focused8PASS, fresh actual11PASS, full-local/CI results and raw Windows/Mason/manual/Strip excerpts. The generated-provider overlap tests fail against the old provider and preserve existing session cases; a new disposal case passes. Three emitted providers/tests match.

PASS: all7current-head PR checksSUCCESS; merge/review trees identical; normal commit hooks pass. Postmerge acceptance5143PASS/14SKIP in10:52,format/analyzer/tests exit0. Independent premerge and G3 reviews read in full, no actionable findings. G2refs/deliverable/epic logs pass. Changelog1a9735ef184 pushed; main tracked tree clean.

LIMIT retained: overall manual smokeFAIL from pre-existing title grep, independently confirmed and filed1472. Actual changed Windows/Mason/manual generation paths and generated tests passed before that later assertion. Post-strip analyzer/tests did not run in the Mason job. No wider smoke PASS is asserted; fixing1472 is next, then1469. No untried criterion is sent to tier3.

PASS: issue rereadOPEN,onlykoniz-dev assigned,exactlystatus:in-progress. All JSON parses; actualzeroPNGs with--no-goldens, no standing-golden or text-screenshot claim. Final credential-pattern scan0matches; artifact-inspection.json records hashes/parse inventory. Evidence must be committed/pushed before closing, retaining status label. Unrelated evidence audit folder untouched.
