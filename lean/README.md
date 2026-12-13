# RBM in Lean 4: Recursive Bipartite Matching as a Strategic Metric

Machine-checked formalization of Carmelo Piccione's *recursive bipartite matching* (RBM) tree
distance. RBM compares unordered game trees: it pads both child lists to the same length with
phantom children and recursively solves an optimal min-cost assignment. All proofs are
`sorry`-free and depend only on `propext`, `Classical.choice`, and `Quot.sound`.
`axioms.txt` records 83 theorems of the repaired distance. `RBM/Hausdorff.lean` adds the
node-labeled Hausdorff distance `rbmH` (41 `theorem` declarations; 29 names in
`axioms-hausdorff.txt`). `RBM/Wasserstein.lean` adds the recursive Wasserstein–Hausdorff
distance `rbmW` (66 `theorem` declarations; 48 names in `axioms-wasserstein.txt`).
The earlier modules declare 91 `theorem`s, so the library now declares 198. The two axiom
dumps were produced by `AxiomCheckHausdorff.lean` and `AxiomCheckWasserstein.lean`.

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
| 12 | **`rbmH`:** on node-labeled trees, chance nodes use padded matching and decision nodes use Hausdorff distance against an outside option of 0. Unconditional pseudometric; Bellman values are 1-Lipschitz; duplicating an action costs 0 (while `rbmR` charges `k` for `k+1` copies of `Leaf 1`) | `rbmH_pseudometric`, `rbmH_val_lip`, `rbmH_vs_rbmR_dup` |
| 13 | **Depth 3 for `rbmH`:** the same `U1, U2` pair, with values 4 vs 2 and `rbmH ≥ 4` | `depth3_separation_rbmH` |
| 14 | **`rbmW`:** exact Kantorovich `W₁` on normalized chance weights, nonempty Hausdorff at `maxN`, Dirac/singleton lifting for mixed pairs (`rbmW_eq_WL`, `rbmW_eq_HL`). Pseudometric on valid trees with no alternation hypothesis; the triangle inequality is the discrete gluing lemma `w1_triangle` | `rbmW_pseudometric`, `w1_triangle` |
| 15 | Values are 1-Lipschitz, an ε-cover loses at most ε, a constant-leaf tree collapses to that leaf, duplicating a max action is free, splitting a chance atom is free, and bound pruning of a strictly dominated action preserves the node's value | `rbmW_val_lip`, `rbmW_abstraction_value_error`, `rbmW_sure_val_collapse`, `rbmW_max_dup_zero`, `rbmW_chance_split_zero`, `rbmW_boundprune_sound` |
| 16 | **Depth 3 for `rbmW`:** the normalized uniform-weight pair has values 1 vs 0 and `rbmW ≥ 1` | `depth3_separation_rbmW` |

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

## Node-labeled distances

`rbmH` (`RBM/Hausdorff.lean`) labels each node `leaf`, `chance`, or `maxN`. Chance nodes
still use the padded assignment, with phantom cost `normH`. Decision nodes are compared as
sets: the Hausdorff distance of the children after each side is augmented with the outside
option `leaf 0`. `rbmH_vs_rbmR_dup` is the duplicate-action gap. `k + 1` copies of `Leaf 1`
are at distance 0 from one copy under `rbmH`, and at distance `k` under `rbmR`.

`rbmW` (`RBM/Wasserstein.lean`) is stated on `PTree.Valid` trees: chance weights are a
probability vector, and a decision node is nonempty. Chance nodes are compared by exact
Kantorovich `W₁` (`w1`), so mass splits instead of paying a phantom. Decision nodes use the
plain Hausdorff distance, with no outside option. A non-chance node lifts to a Dirac mass
(`rbmW_eq_WL`); a leaf lifts to a singleton option set (`rbmW_eq_HL`). The triangle
inequality holds on valid trees for every mix of leaf, chance, and max nodes. The
proof is the discrete gluing lemma `w1_triangle`.

Mini-Bridge (MB12, MB16) is the measurement in the white paper, not a Lean theorem.
`rbmR` and `rbmH` are negatively correlated with `|ΔV|` there, because one-to-one phantom
matching at chance nodes inflates sure wins. `rbmW` turns that correlation positive
(Spearman `0.323` / `0.183`). `rbmW-bellman`, which needs exact subtree values, reaches
`0.952` / `0.954`, with `0` false zeros, `0` value-Lipschitz violations, and median
`|ΔV|/d = 1.000`. Solve-free bound pruning (`rbmW-bp-pimc-d2`) reaches Spearman `0.841` on
MB12 (`k = 20` mean error `0.016`) and `0.587` on MB16 (fusion Spearman `0.326`). The
tables and the sources of every figure are in `docs/paper.tex`.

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
- `Hausdorff`: node-labeled `rbmH` (41 theorems). Padded matching at `chance`, augmented Hausdorff at `maxN`, duplicate-action comparison with `rbmR`
- `Wasserstein`: `rbmW` (66 theorems). Exact `W₁` at `chance`, nonempty Hausdorff at `maxN`, Dirac/singleton lifting, gluing lemma, bound-pruning soundness
