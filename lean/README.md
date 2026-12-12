# RBM in Lean 4: Recursive Bipartite Matching as a Strategic Metric

Machine-checked formalization of Carmelo Piccione's *recursive bipartite matching* (RBM) tree
distance. RBM compares unordered game trees: it pads both child lists to the same length with
phantom children and recursively solves an optimal min-cost assignment. All proofs are
`sorry`-free and depend only on `propext`, `Classical.choice`, and `Quot.sound` (see `axioms.txt`,
83 theorems checked).

Lean `v4.35.0` + Mathlib (pinned in `lake-manifest.json`). Build: `lake exe cache get && lake build`.

## Headline results

| # | Claim | Lean |
|---|-------|------|
| 1 | The original RBM (`Config.default`, phantom cost = abs(EV)) is symmetric and nonnegative but **not** a pseudometric: the triangle inequality fails and the merge bound fails | `default_triangle_fails`, `default_not_pseudometric`, `rbmR_merge_bound_fails` |
| 2 | The **repaired** RBM `rbmR` (phantom cost = absolute leaf mass, which is the distance to `Node []`) is a pseudometric | `rbmR_pseudometric` |
| 3 | **Definiteness:** `rbmR t1 t2 = 0 ↔ TreeIso (normalize t1) (normalize t2)`, where `normalize` prunes zero-mass subtrees. So `rbmR` is a true metric on trees modulo isomorphism and zero-mass pruning | `rbmR_eq_zero_iff`, `rbmR_prune`, `rbmR_zero_equivalence` |
| 4 | **Value Lipschitz:** for every Bellman operator mixing chance (reach-weighted sum), max-player and min-player nodes (outside option 0), at every depth, `abs(V T1 - V T2) ≤ rbmR T1 T2` | `val_lip` |
| 5 | **Abstraction error:** if every tree in a cluster is within ε of its representative, the representative's value is within ε of each member's value. A merge at radius ε/2 costs at most ε/2 | `abstraction_value_error`, `merge_value_error` |
| 6 | Uniform averaging of EV is **not** `rbmR`-Lipschitz, so the value operators must be weighted by reach | `avg_not_lipschitz` |
| 7 | **The equal-weight merge EV bound is ≤ d/2** for alignments of same-shape trees | `merge_ev_bound` |
| 8 | **Sound truncation:** depth-k `rbmRTrunc ≤ rbmR`, so early exit by threshold is sound | `rbmRTrunc_le`, `progressive_exit_sound` |
| 9 | On flat trees (one level of leaves), RBM = n · EMD, and the EV gap ≤ EMD | `rbm_flat_eq_n_emd`, `ev_gap_le_emd` |
| 10 | **Depth 2:** trees with terminal EMD 0 and equal EV but different values, where RBM > 0 | `emd_blind_rbm_separates` |
| 11 | **Depth 3:** trees `U1, U2` with terminal EMD 0 **and** 1-step potential-aware EMD 0, where `rbmR, rbm ≥ 8`. Their Bellman values (chance→chance→max) are 4 vs 2, so any merge misvalues one of them by ≥ 1 | `depth3_separation`, `U_merged_value_error` |

## Hierarchy (white-paper framing)

A k-step potential-aware summary (EMD over EV distributions k levels down) is blind at depth k+2.
The Lean witnesses are k=0 (`T1,T2`) and k=1 (`U1,U2`, built by nesting once more). The 2-step
summary separates `U1,U2` (`U_paEMD2_pos`), and each additional nesting moves the blind spot
down one level. `rbmR` compares every level at once and bounds Bellman value error for every
operator schedule (#4). Only the k=0,1 cases are machine-checked; the general-k statement is a
proof sketch.

## Honest poker verdict

Carmelo's own experiments (repo history) find RBM and potential-aware EMD empirically
near-equivalent on real poker abstractions (Spearman ρ ≈ 0.98–0.998). Earlier large margins over EMD came
from a potential-blind EMD baseline, and the out-of-sample crypto test was null. The
theorems above show *where* RBM can matter:
- (A) scalar EV or one-step potential is insufficient (deep structure);
- (B) leaf units are decision-aligned (so mass/EV are meaningful);
- (C) action subtrees are structurally distinct.

Poker hand-strength abstraction mostly violates (A), which matches the empirical null. The proved
value is a sound metric with a value-error guarantee for abstraction.

## Modules

- `Matching`, `MatchingExtra`, `MatchingMore`: padded assignment (`paddedMin`): triangle, monotonicity, row bounds, zero-extraction
- `Distance`: trees, EV, configurable RBM, truncation
- `Counterexamples`: failures of the original RBM
- `Repaired`: mass-based `rbmR` pseudometric, truncation soundness
- `Merge`: merge/alignment EV bounds
- `Definiteness`: `pruneZero`, `normalize`, `TreeIso`, zero-distance characterization
- `ValueBound`: Bellman operator `val`, Lipschitz and abstraction bounds
- `VsEMD`: EMD (assignment form), flat case, depth-2 separation
- `Hierarchy`: potential-aware EMD, depth-3 separation
