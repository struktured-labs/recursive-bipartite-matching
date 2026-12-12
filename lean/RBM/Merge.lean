import RBM.Repaired
import RBM.Counterexamples

/-!
# When is the `d/2` merge EV bound true?

`Merge.merge` aligns children by the optimal matching, recursively merges matched pairs,
averages leaves, and (default `Drop` policy) discards unmatched children.

Result: the bound holds exactly when **no child is ever left against a phantom** along the
alignment the merge uses ("same shape under the alignment"), and then for the
leaf-averaged `Tree.ev` already — it is a statement about phantoms, not about
leaf- vs child-averaging. Concretely, with `t ∈ [0,1]` weights (`t = 1/2` is `Merge.merge`):
`|ev(T*) - ev T₁| = t·|ev T₁ - ev T₂| ≤ t·align(T₁,T₂)` and symmetrically with `1-t`.
With unmatched children it fails even for the repaired metric (`rbmR_merge_bound_fails`).
-/

noncomputable section
open Finset

namespace RBM

mutual
/-- Same shape when children are paired in list order (reorder children by the optimal
matching first — the RBM distance is invariant under child permutation). -/
def sameShape : Tree → Tree → Prop
  | .leaf _, .leaf _ => True
  | .node cs, .node ds => sameShapeL cs ds
  | _, _ => False
def sameShapeL : List Tree → List Tree → Prop
  | [], [] => True
  | c :: cs, d :: ds => sameShape c d ∧ sameShapeL cs ds
  | _, _ => False
end

mutual
/-- Weighted merge along the list-order alignment: leaves become `(1-t)·v + t·w`. -/
def mergeT (t : ℝ) : Tree → Tree → Tree
  | .leaf v, .leaf w => .leaf ((1 - t) * v + t * w)
  | .node cs, .node ds => .node (mergeL t cs ds)
  | s, _ => s
def mergeL (t : ℝ) : List Tree → List Tree → List Tree
  | c :: cs, d :: ds => mergeT t c d :: mergeL t cs ds
  | _, _ => []
end

mutual
/-- Cost of the list-order alignment (= the matching cost when that alignment is optimal). -/
def align : Tree → Tree → ℝ
  | .leaf v, .leaf w => |v - w|
  | .node cs, .node ds => alignL cs ds
  | _, _ => 0
def alignL : List Tree → List Tree → ℝ
  | c :: cs, d :: ds => align c d + alignL cs ds
  | _, _ => 0
end

mutual
theorem count_eq : ∀ s s', sameShape s s' → s.leafCount = s'.leafCount
  | .leaf _, .leaf _, _ => rfl
  | .node cs, .node ds, h => by
      simp only [Tree.leafCount]; exact countL_eq cs ds h
  | .leaf _, .node _, h => h.elim
  | .node _, .leaf _, h => h.elim
theorem countL_eq : ∀ cs ds, sameShapeL cs ds → Tree.leafCountL cs = Tree.leafCountL ds
  | [], [], _ => rfl
  | c :: cs, d :: ds, h => by
      simp only [Tree.leafCountL]; rw [count_eq c d h.1, countL_eq cs ds h.2]
  | [], _ :: _, h => h.elim
  | _ :: _, [], h => h.elim
end

mutual
theorem count_merge (t : ℝ) : ∀ s s', sameShape s s' → (mergeT t s s').leafCount = s.leafCount
  | .leaf _, .leaf _, _ => rfl
  | .node cs, .node ds, h => by
      simp only [mergeT, Tree.leafCount]; exact countL_merge t cs ds h
  | .leaf _, .node _, h => h.elim
  | .node _, .leaf _, h => h.elim
theorem countL_merge (t : ℝ) : ∀ cs ds, sameShapeL cs ds →
    Tree.leafCountL (mergeL t cs ds) = Tree.leafCountL cs
  | [], [], _ => rfl
  | c :: cs, d :: ds, h => by
      simp only [mergeL, Tree.leafCountL]; rw [count_merge t c d h.1, countL_merge t cs ds h.2]
  | [], _ :: _, h => h.elim
  | _ :: _, [], h => h.elim
end

mutual
theorem sum_merge (t : ℝ) : ∀ s s', sameShape s s' →
    (mergeT t s s').leafSum = (1 - t) * s.leafSum + t * s'.leafSum
  | .leaf _, .leaf _, _ => rfl
  | .node cs, .node ds, h => by
      simp only [mergeT, Tree.leafSum]; exact sumL_merge t cs ds h
  | .leaf _, .node _, h => h.elim
  | .node _, .leaf _, h => h.elim
theorem sumL_merge (t : ℝ) : ∀ cs ds, sameShapeL cs ds →
    Tree.leafSumL (mergeL t cs ds) = (1 - t) * Tree.leafSumL cs + t * Tree.leafSumL ds
  | [], [], _ => by simp [mergeL, Tree.leafSumL]
  | c :: cs, d :: ds, h => by
      simp only [mergeL, Tree.leafSumL]; rw [sum_merge t c d h.1, sumL_merge t cs ds h.2]; ring
  | [], _ :: _, h => h.elim
  | _ :: _, [], h => h.elim
end

mutual
theorem sum_align : ∀ s s', sameShape s s' → |s.leafSum - s'.leafSum| ≤ align s s'
  | .leaf _, .leaf _, _ => by simp [Tree.leafSum, align]
  | .node cs, .node ds, h => by
      simp only [Tree.leafSum, align]; exact sumL_align cs ds h
  | .leaf _, .node _, h => h.elim
  | .node _, .leaf _, h => h.elim
theorem sumL_align : ∀ cs ds, sameShapeL cs ds →
    |Tree.leafSumL cs - Tree.leafSumL ds| ≤ alignL cs ds
  | [], [], _ => by simp [Tree.leafSumL, alignL]
  | c :: cs, d :: ds, h => by
      simp only [Tree.leafSumL, alignL]
      have h1 := sum_align c d h.1
      have h2 := sumL_align cs ds h.2
      calc |c.leafSum + Tree.leafSumL cs - (d.leafSum + Tree.leafSumL ds)|
          = |(c.leafSum - d.leafSum) + (Tree.leafSumL cs - Tree.leafSumL ds)| := by ring_nf
        _ ≤ _ := (abs_add_le _ _).trans (add_le_add h1 h2)
  | [], _ :: _, h => h.elim
  | _ :: _, [], h => h.elim
end

/-- Under same shape, the merged EV is exactly the weighted average of the two EVs
(for the leaf-averaged `Tree.ev` used by Carmelo's code). -/
theorem ev_merge (t : ℝ) (s s' : Tree) (h : sameShape s s') :
    (mergeT t s s').ev = (1 - t) * s.ev + t * s'.ev := by
  have hc := count_eq s s' h
  have hm := count_merge t s s' h
  have hs := sum_merge t s s' h
  unfold Tree.ev
  rw [hm, ← hc, hs]
  split_ifs with h0
  · simp
  · field_simp

/-- EV is 1-Lipschitz w.r.t. the alignment cost (in fact `≤ align / #leaves`). -/
theorem ev_lip (s s' : Tree) (h : sameShape s s') : |s.ev - s'.ev| ≤ align s s' := by
  have hc := count_eq s s' h
  have ha := sum_align s s' h
  unfold Tree.ev
  rw [← hc]
  split_ifs with h0
  · simpa using (abs_nonneg _).trans ha
  · have hpos : (1 : ℝ) ≤ (s.leafCount : ℝ) := by exact_mod_cast Nat.one_le_iff_ne_zero.mpr h0
    rw [← sub_div, abs_div, abs_of_pos (a := (s.leafCount : ℝ)) (by linarith)]
    exact (div_le_self (abs_nonneg _) hpos).trans ha

/-- **Weighted merge bound** (WRITEUP `10.2 corollary), valid under `sameShape`. -/
theorem merge_ev_bound_weighted (t : ℝ) (ht0 : 0 ≤ t) (ht1 : t ≤ 1) (s s' : Tree)
    (h : sameShape s s') :
    |(mergeT t s s').ev - s.ev| ≤ t * align s s' ∧
    |(mergeT t s s').ev - s'.ev| ≤ (1 - t) * align s s' := by
  rw [ev_merge t s s' h]
  have hl := ev_lip s s' h
  constructor
  · have : (1 - t) * s.ev + t * s'.ev - s.ev = t * (s'.ev - s.ev) := by ring
    rw [this, abs_mul, abs_of_nonneg ht0, abs_sub_comm]
    exact mul_le_mul_of_nonneg_left hl ht0
  · have : (1 - t) * s.ev + t * s'.ev - s'.ev = (1 - t) * (s.ev - s'.ev) := by ring
    rw [this, abs_mul, abs_of_nonneg (by linarith)]
    exact mul_le_mul_of_nonneg_left hl (by linarith)

/-- **The sound `d/2` bound.** If the merge's alignment never leaves a child unmatched
(`sameShape`) and its cost is the distance `d` (i.e. that alignment is the optimal
matching at every level), then the equal-weight merge is within `d/2` of both EVs. -/
theorem merge_ev_bound (s s' : Tree) (h : sameShape s s') (d : ℝ) (hd : align s s' = d) :
    |(mergeT (1/2) s s').ev - s.ev| ≤ d / 2 ∧ |(mergeT (1/2) s s').ev - s'.ev| ≤ d / 2 := by
  have := merge_ev_bound_weighted (1/2) (by norm_num) (by norm_num) s s' h
  rw [hd] at this
  constructor <;> linarith [this.1, this.2]

/-- Unmatched (phantom) children break the bound even for the repaired metric:
`rbmR S1 S2 = 0` (the extra branch has zero mass) but the EVs differ by 5. -/
theorem rbmR_S1_S2 : rbmR S1 S2 = 0 := by
  refine le_antisymm ?_ (rbmR_nonneg _ _)
  unfold S1 S2
  rw [rbmR]
  refine (paddedMin_le_id _ _ _).trans (le_of_eq ?_)
  simp [Finset.sum_range_succ, padEntry, rbmR, mass, massL]

theorem rbmR_merge_bound_fails (x : ℝ) :
    ¬ (|x - S1.ev| ≤ rbmR S1 S2 / 2 ∧ |x - S2.ev| ≤ rbmR S1 S2 / 2) := by
  rintro ⟨h1, h2⟩
  rw [rbmR_S1_S2, ev_S1] at h1
  rw [rbmR_S1_S2, ev_S2] at h2
  have a := abs_nonneg (x - 10)
  have b := abs_nonneg (x - 5)
  have e1 : x - 10 = 0 := abs_eq_zero.mp (by linarith)
  have e2 : x - 5 = 0 := abs_eq_zero.mp (by linarith)
  linarith

end RBM
