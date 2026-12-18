import Tests

open LeanCents.Tests in
def main : IO UInt32 := do
  let mut failed := 0
  for (name, ok) in cases do
    if ok then
      IO.println s!"PASS {name}"
    else
      IO.println s!"FAIL {name}"
      failed := failed + 1
  IO.println s!"{cases.length - failed}/{cases.length} runtime cases passed"
  IO.println "compile-time checks (Static, TypeErrors, Axioms) passed during build"
  return (if failed == 0 then 0 else 1)
