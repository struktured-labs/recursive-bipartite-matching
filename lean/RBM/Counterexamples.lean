import RBM.Distance

/-!
# What holds and what fails for the *default* configuration

`Distance.default_config` = `Ev` phantoms (`phantom_cost t = |ev t|`) and `|a-b|` leaves —
the configuration used by `Distance.compute` in all the poker experiments.

Every concrete number below was also reproduced by running Carmelo's own OCaml code
(`source-snapshot/cex.ml`):
```
d(S1,S2)=0 ev(S1)=10 ev(S2)=5
d(P1,P2)=0 d(P2,P3)=5 d(P1,P3)=10
ev(merge S1 S2)=10  |ev m - ev S2|=5  bound d/2=0
full d(Q1,Q2)=0  truncated(depth2)=5
progressive threshold=1: (5, 2)
```
-/

noncomputable section

namespace RBM

local notation "D" => Config.default

/-! ## Positive: the default config is a symmetric, reflexive, nonnegative distance -/

lemma default_leaf_nonneg : ∀ v w : ℝ, 0 ≤ Config.default.leafDist v w := fun v w => abs_nonneg _
lemma default_phantom_nonneg : ∀ t, 0 ≤ phantomCost D t := fun t => abs_nonneg _

theorem default_nonneg (t1 t2 : Tree) : 0 ≤ rbm D t1 t2 :=
  rbm_nonneg D default_leaf_nonneg default_phantom_nonneg t1 t2

theorem default_self (t : Tree) : rbm D t t = 0 :=
  rbm_self D (fun v => by simp [Config.default]) default_leaf_nonneg default_phantom_nonneg t

theorem default_symm (t1 t2 : Tree) : rbm D t1 t2 = rbm D t2 t1 :=
  rbm_symm D (fun v w => abs_sub_comm v w) t1 t2

/-! ## The witnesses -/

/-- `S1 = Node [Leaf 10]` -/
def S1 : Tree := .node [.leaf 10]
/-- `S2 = Node [Leaf 10; Node [Leaf 0]]` — `S1` plus a zero-EV "phantom-free" extra branch. -/
def S2 : Tree := .node [.leaf 10, .node [.leaf 0]]
def P1 : Tree := .node [S1]
def P2 : Tree := .node [S2]
def P3 : Tree := .node []
def Q1 : Tree := .node [.node [S1]]
def Q2 : Tree := .node [.node [S2]]

lemma ev_S1 : S1.ev = 10 := by
  simp [S1, Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]
lemma ev_S2 : S2.ev = 5 := by
  simp [S2, Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]; norm_num
lemma ev_zero_branch : (Tree.node [.leaf 0]).ev = 0 := by
  simp [Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]

lemma rbm_S1_S2 : rbm D S1 S2 = 0 := by
  refine le_antisymm ?_ (default_nonneg _ _)
  unfold S1 S2
  rw [rbm]
  refine (paddedMin_le_id _ _ _).trans (le_of_eq ?_)
  simp [Finset.sum_range_succ, padEntry, rbm, Config.default, phantomCost, ev_zero_branch]

/-- **Not a metric:** distinct trees at distance 0 (identity of indiscernibles fails). -/
theorem default_not_definite : S1 ≠ S2 ∧ rbm D S1 S2 = 0 :=
  ⟨by simp [S1, S2], rbm_S1_S2⟩

lemma rbm_P1_P2 : rbm D P1 P2 = 0 := by
  unfold P1 P2; rw [rbm, paddedMin_one_one _ _ _ rfl rfl]; exact rbm_S1_S2

lemma rbm_P1_P3 : rbm D P1 P3 = 10 := by
  unfold P1 P3; rw [rbm, paddedMin_right_empty _ _ _ rfl]
  simp [phantomCost, Config.default, ev_S1]

lemma rbm_P2_P3 : rbm D P2 P3 = 5 := by
  unfold P2 P3; rw [rbm, paddedMin_right_empty _ _ _ rfl]
  simp [phantomCost, Config.default, ev_S2]

/-- **The triangle inequality fails for `Distance.compute`** (default config):
`d(P1,P3) = 10 > 0 + 5 = d(P1,P2) + d(P2,P3)`. So WRITEUP `10.1 ("RBM is a metric when the
leaf distance is a metric") does not apply to the implemented `Ev` phantom. -/
theorem default_triangle_fails :
    rbm D P1 P3 > rbm D P1 P2 + rbm D P2 P3 := by
  rw [rbm_P1_P3, rbm_P1_P2, rbm_P2_P3]; norm_num

theorem default_not_pseudometric :
    ¬ ∀ t1 t2 t3, rbm D t1 t3 ≤ rbm D t1 t2 + rbm D t2 t3 := fun h =>
  absurd (h P1 P2 P3) (not_le.mpr default_triangle_fails)

/-- The root cause: `|ev|` is not 1-Lipschitz w.r.t. the RBM distance, i.e. hypothesis
`hLip` of `rbm_triangle` is violated. -/
theorem default_phantom_not_lipschitz :
    ¬ ∀ s s', phantomCost D s ≤ rbm D s s' + phantomCost D s' := by
  intro h
  have := h S1 S2
  rw [rbm_S1_S2] at this
  simp [phantomCost, Config.default, ev_S1, ev_S2] at this
  norm_num at this

/-- **WRITEUP `10.2 (merge EV bound) fails for the default config, for *any* merge**:
no value `x` (in particular no merged tree's EV) can be within `d/2` of both EVs, because
`d(S1,S2) = 0` while `ev S1 = 10 ≠ 5 = ev S2`. (Carmelo's `Merge.merge` returns a tree with
EV 10, off by 5 from `ev S2`.) -/
theorem default_merge_bound_fails (x : ℝ) :
    ¬ (|x - S1.ev| ≤ rbm D S1 S2 / 2 ∧ |x - S2.ev| ≤ rbm D S1 S2 / 2) := by
  rintro ⟨h1, h2⟩
  rw [rbm_S1_S2, ev_S1] at h1
  rw [rbm_S1_S2, ev_S2] at h2
  have := abs_sub_abs_le_abs_sub (x - 5) (x - 10)
  have h3 : |x - 10| ≤ 0 := by simpa using h1
  have h4 : |x - 5| ≤ 0 := by simpa using h2
  have e1 : x = 10 := by have := abs_nonneg (x - 10); linarith [abs_eq_zero.mp (le_antisymm h3 (abs_nonneg _))]
  have e2 : x = 5 := by linarith [abs_eq_zero.mp (le_antisymm h4 (abs_nonneg _))]
  linarith

/-- **`compute_truncated` is not a lower bound** (contrary to its docstring in `distance.mli`):
at `max_depth = 2` it reports 5 for a pair whose true distance is 0. Hence
`compute_progressive ~threshold:1` early-exits with `(5, 2)` and declares the trees far apart. -/
theorem truncated_not_lower_bound :
    rbmTrunc D 2 Q1 Q2 = 5 ∧ rbm D Q1 Q2 = 0 := by
  constructor
  · unfold Q1 Q2
    rw [rbmTrunc, paddedMin_one_one _ _ _ rfl rfl]
    simp only [List.get]
    rw [rbmTrunc, paddedMin_one_one _ _ _ rfl rfl]
    simp only [List.get]
    rw [rbmTrunc, ev_S1, ev_S2]; norm_num
  · unfold Q1 Q2
    rw [rbm, paddedMin_one_one _ _ _ rfl rfl]
    simp only [List.get]
    exact rbm_P1_P2

theorem truncated_exceeds_full : rbmTrunc D 2 Q1 Q2 > rbm D Q1 Q2 := by
  rw [truncated_not_lower_bound.1, truncated_not_lower_bound.2]; norm_num

end RBM
