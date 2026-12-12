import RBM.MatchingExtra
import RBM.Distance

/-!
# Repaired RBM: an unconditional pseudometric

Change from `distance.ml`: the phantom penalty is the *distance to the empty tree*
`∅ = Node []`, which works out to the **absolute leaf mass**
`mass (Leaf v) = |v|`, `mass (Node cs) = Σ mass c` (theorem `rbmR_empty`), and the
leaf–node case routes through `∅`: `d(Leaf v, Node cs) = |v| + mass (Node cs)`
(instead of `|v - ev| + |ev|`). No EV appears anywhere, so the `hEV` condition disappears.
-/

noncomputable section
open Finset

namespace RBM

mutual
/-- Absolute leaf mass = `rbmR t ∅`. -/
def mass : Tree → ℝ
  | .leaf v => |v|
  | .node cs => massL cs
def massL : List Tree → ℝ
  | [] => 0
  | c :: cs => mass c + massL cs
end

mutual
theorem mass_nonneg : ∀ t, 0 ≤ mass t
  | .leaf v => abs_nonneg v
  | .node cs => massL_nonneg cs
theorem massL_nonneg : ∀ cs, 0 ≤ massL cs
  | [] => le_rfl
  | c :: cs => add_nonneg (mass_nonneg c) (massL_nonneg cs)
end

lemma massL_eq_sum : ∀ cs : List Tree, massL cs = ∑ i : Fin cs.length, mass (cs.get i)
  | [] => by simp [massL]
  | c :: cs => by
    rw [massL, massL_eq_sum cs]
    exact (Fin.sum_univ_succ (fun i : Fin (cs.length + 1) => mass ((c :: cs).get i))).symm

lemma leafSumL_eq_sum : ∀ cs : List Tree, Tree.leafSumL cs = ∑ i : Fin cs.length, (cs.get i).leafSum
  | [] => by simp [Tree.leafSumL]
  | c :: cs => by
    rw [Tree.leafSumL, leafSumL_eq_sum cs]
    exact (Fin.sum_univ_succ (fun i : Fin (cs.length + 1) => ((c :: cs).get i).leafSum)).symm

/-- **Repaired RBM distance.** -/
def rbmR : Tree → Tree → ℝ
  | .leaf v, .leaf w => |v - w|
  | .leaf v, .node cs => |v| + mass (.node cs)
  | .node cs, .leaf v => |v| + mass (.node cs)
  | .node cs, .node ds =>
      paddedMin (fun (i : Fin cs.length) (j : Fin ds.length) => rbmR (cs.get i) (ds.get j))
        (fun i => mass (cs.get i)) (fun j => mass (ds.get j))
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds j
  omega

theorem rbmR_nonneg : ∀ t1 t2, 0 ≤ rbmR t1 t2
  | .leaf v, .leaf w => by rw [rbmR]; exact abs_nonneg _
  | .leaf v, .node cs => by rw [rbmR]; exact add_nonneg (abs_nonneg _) (mass_nonneg _)
  | .node cs, .leaf v => by rw [rbmR]; exact add_nonneg (abs_nonneg _) (mass_nonneg _)
  | .node cs, .node ds => by
      rw [rbmR]
      exact paddedMin_nonneg _ _ _ (fun i j => rbmR_nonneg (cs.get i) (ds.get j))
        (fun _ => mass_nonneg _) (fun _ => mass_nonneg _)
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds j
  omega

theorem rbmR_self : ∀ t, rbmR t t = 0
  | .leaf v => by rw [rbmR]; simp
  | .node cs => by
      rw [rbmR]
      exact paddedMin_diag_zero _ _ _ (fun i => rbmR_self (cs.get i))
        (fun i j => rbmR_nonneg _ _) (fun _ => mass_nonneg _) (fun _ => mass_nonneg _)
termination_by t => sizeOf t
decreasing_by
  have := sizeOf_get_lt cs i
  omega

theorem rbmR_symm : ∀ t1 t2, rbmR t1 t2 = rbmR t2 t1
  | .leaf v, .leaf w => by rw [rbmR, rbmR, abs_sub_comm]
  | .leaf v, .node cs => by rw [rbmR, rbmR]
  | .node cs, .leaf v => by rw [rbmR, rbmR]
  | .node cs, .node ds => by
      rw [rbmR, rbmR]
      have hW : (fun (j : Fin ds.length) (i : Fin cs.length) => rbmR (ds.get j) (cs.get i))
          = fun j i => rbmR (cs.get i) (ds.get j) := by
        funext j i; exact rbmR_symm (ds.get j) (cs.get i)
      rw [hW]
      exact (paddedMin_transpose _ _ _).symm
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  all_goals
    have := sizeOf_get_lt cs i
    have := sizeOf_get_lt ds j
    omega

/-- The phantom penalty really is the distance to the empty tree. -/
theorem rbmR_empty : ∀ t, rbmR t (.node []) = mass t
  | .leaf v => by rw [rbmR]; simp [mass, massL]
  | .node cs => by
      rw [rbmR, paddedMin_right_empty _ _ _ rfl, mass, massL_eq_sum]

/-- Phantom triangle property, proved (not assumed). -/
theorem rbmR_le_mass : ∀ s s', rbmR s s' ≤ mass s + mass s'
  | .leaf v, .leaf w => by rw [rbmR]; simp only [mass]; exact abs_sub _ _
  | .leaf v, .node cs => by rw [rbmR]; simp [mass]
  | .node cs, .leaf v => by rw [rbmR]; simp only [mass]; linarith
  | .node cs, .node ds => by
      rw [rbmR]
      have key := paddedMin_triangle (q := 0)
        (fun (i : Fin cs.length) (j : Fin 0) => j.elim0)
        (fun (j : Fin 0) (l : Fin ds.length) => j.elim0)
        (fun i l => rbmR (cs.get i) (ds.get l))
        (fun i => mass (cs.get i)) (fun j => j.elim0) (fun l => mass (ds.get l))
        (fun _ j _ => j.elim0) (fun _ j => j.elim0) (fun j _ => j.elim0)
        (fun i l => rbmR_le_mass (cs.get i) (ds.get l)) (fun j => j.elim0)
      rw [paddedMin_right_empty _ _ _ rfl, paddedMin_left_empty _ _ _ rfl] at key
      simpa only [mass, massL_eq_sum] using key
termination_by s s' => sizeOf s + sizeOf s'
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds l
  omega

/-- Phantom penalty is 1-Lipschitz, proved (not assumed). -/
theorem mass_le_rbmR_add : ∀ s s', mass s ≤ rbmR s s' + mass s'
  | .leaf v, .leaf w => by rw [rbmR]; simp only [mass]; linarith [abs_sub_abs_le_abs_sub v w]
  | .leaf v, .node cs => by rw [rbmR]; simp only [mass]; linarith [massL_nonneg cs]
  | .node cs, .leaf v => by rw [rbmR]; simp only [mass]; linarith [abs_nonneg v]
  | .node cs, .node ds => by
      rw [rbmR]
      have key := paddedMin_triangle (r := 0)
        (fun i j => rbmR (cs.get i) (ds.get j))
        (fun (j : Fin ds.length) (l : Fin 0) => l.elim0)
        (fun (i : Fin cs.length) (l : Fin 0) => l.elim0)
        (fun i => mass (cs.get i)) (fun j => mass (ds.get j)) (fun l => l.elim0)
        (fun _ _ l => l.elim0) (fun i j => mass_le_rbmR_add (cs.get i) (ds.get j))
        (fun _ l => l.elim0) (fun _ l => l.elim0) (fun _ => mass_nonneg _)
      rw [paddedMin_right_empty _ _ _ rfl, paddedMin_right_empty _ _ _ rfl] at key
      simpa only [mass, massL_eq_sum] using key
termination_by s s' => sizeOf s + sizeOf s'
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds j
  omega

/-- **Unconditional triangle inequality for the repaired RBM.** -/
theorem rbmR_triangle : ∀ t1 t2 t3, rbmR t1 t3 ≤ rbmR t1 t2 + rbmR t2 t3
  | .leaf v, .leaf w, .leaf u => by simp only [rbmR]; exact abs_sub_le v w u
  | .leaf v, .leaf w, .node es => by
      simp only [rbmR]; linarith [abs_sub_abs_le_abs_sub v w]
  | .leaf v, .node ds, .leaf u => by
      simp only [rbmR]; linarith [abs_sub v u, mass_nonneg (.node ds)]
  | .leaf v, .node ds, .node es => by
      rw [rbmR, rbmR]
      have := mass_le_rbmR_add (.node es) (.node ds)
      rw [rbmR_symm (.node es)] at this
      linarith
  | .node cs, .leaf w, .leaf u => by
      simp only [rbmR]; linarith [abs_sub_abs_le_abs_sub u w, abs_sub_comm u w]
  | .node cs, .leaf w, .node es => by
      have e1 : rbmR (.node cs) (.leaf w) = |w| + mass (.node cs) := by rw [rbmR]
      have e2 : rbmR (.leaf w) (.node es) = |w| + mass (.node es) := by rw [rbmR]
      rw [e1, e2]
      linarith [rbmR_le_mass (.node cs) (.node es), abs_nonneg w]
  | .node cs, .node ds, .leaf u => by
      have e1 : rbmR (.node cs) (.leaf u) = |u| + mass (.node cs) := by rw [rbmR]
      have e2 : rbmR (.node ds) (.leaf u) = |u| + mass (.node ds) := by rw [rbmR]
      rw [e1, e2]
      linarith [mass_le_rbmR_add (.node cs) (.node ds)]
  | .node cs, .node ds, .node es => by
      rw [rbmR, rbmR, rbmR]
      exact paddedMin_triangle _ _ _ _ _ _
        (fun i j l => rbmR_triangle (cs.get i) (ds.get j) (es.get l))
        (fun i j => mass_le_rbmR_add _ _)
        (fun j l => by rw [rbmR_symm (ds.get j)]; linarith [mass_le_rbmR_add (es.get l) (ds.get j)])
        (fun i l => rbmR_le_mass _ _)
        (fun _ => mass_nonneg _)
termination_by t1 t2 t3 => sizeOf t1 + sizeOf t2 + sizeOf t3
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds j
  have := sizeOf_get_lt es l
  omega

/-- Bundled: the repaired RBM is a pseudometric (nonneg, reflexive, symmetric, triangle). -/
theorem rbmR_pseudometric :
    (∀ t1 t2, 0 ≤ rbmR t1 t2) ∧ (∀ t, rbmR t t = 0) ∧ (∀ t1 t2, rbmR t1 t2 = rbmR t2 t1) ∧
    (∀ t1 t2 t3, rbmR t1 t3 ≤ rbmR t1 t2 + rbmR t2 t3) :=
  ⟨rbmR_nonneg, rbmR_self, rbmR_symm, rbmR_triangle⟩

/-! ## Definiteness: zero-mass structure still collapses -/

/-- `Leaf 0` and the empty node are at distance 0. -/
theorem rbmR_leaf0_empty : rbmR (.leaf 0) (.node []) = 0 := by
  rw [rbmR_empty]; simp [mass]

/-- Adding a zero-valued leaf as an extra child is free: not definite. -/
theorem rbmR_not_definite :
    (Tree.node [.leaf 1] ≠ Tree.node [.leaf 1, .leaf 0]) ∧
    rbmR (.node [.leaf 1]) (.node [.leaf 1, .leaf 0]) = 0 := by
  refine ⟨by simp, le_antisymm ?_ (rbmR_nonneg _ _)⟩
  rw [rbmR]
  refine (paddedMin_le_id _ _ _).trans (le_of_eq ?_)
  simp [Finset.sum_range_succ, padEntry, rbmR, mass]

/-! ## Sound truncation -/

mutual
theorem leafSum_abs_le_mass : ∀ t, |t.leafSum| ≤ mass t
  | .leaf v => by simp [Tree.leafSum, mass]
  | .node cs => by simp only [Tree.leafSum, mass]; exact leafSumL_abs_le_massL cs
theorem leafSumL_abs_le_massL : ∀ cs, |Tree.leafSumL cs| ≤ massL cs
  | [] => by simp [Tree.leafSumL, massL]
  | c :: cs => by
      simp only [Tree.leafSumL, massL]
      exact (abs_add_le _ _).trans (add_le_add (leafSum_abs_le_mass c) (leafSumL_abs_le_massL cs))
end

/-- Leaf *sum* (not mean) is 1-Lipschitz for the repaired distance. -/
theorem leafSum_lip : ∀ s s', |s.leafSum - s'.leafSum| ≤ rbmR s s'
  | .leaf v, .leaf w => by rw [rbmR]; simp [Tree.leafSum]
  | .leaf v, .node cs => by
      rw [rbmR]
      have h := leafSum_abs_le_mass (.node cs)
      have h2 := abs_sub v (Tree.node cs).leafSum
      simp only [Tree.leafSum] at h h2 ⊢
      linarith
  | .node cs, .leaf v => by
      rw [rbmR]
      have h := leafSum_abs_le_mass (.node cs)
      have h2 := abs_sub (Tree.node cs).leafSum v
      simp only [Tree.leafSum] at h h2 ⊢
      linarith
  | .node cs, .node ds => by
      rw [rbmR]
      simp only [Tree.leafSum]
      rw [leafSumL_eq_sum, leafSumL_eq_sum]
      exact abs_sum_sub_le_paddedMin _ _ _ _ _
        (fun i j => leafSum_lip (cs.get i) (ds.get j))
        (fun i => leafSum_abs_le_mass _) (fun j => leafSum_abs_le_mass _)
termination_by s s' => sizeOf s + sizeOf s'
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds j
  omega

/-- **Sound truncated distance**: same as `compute_truncated` except the depth cut-off
compares *leaf sums* `|Σ leaves₁ - Σ leaves₂|` instead of leaf means `|EV₁ - EV₂|`
(and it truncates the repaired distance). -/
def rbmRTrunc : ℕ → Tree → Tree → ℝ
  | 0, t1, t2 => |t1.leafSum - t2.leafSum|
  | _ + 1, .leaf v, .leaf w => |v - w|
  | _ + 1, .leaf v, .node cs => |v| + mass (.node cs)
  | _ + 1, .node cs, .leaf v => |v| + mass (.node cs)
  | k + 1, .node cs, .node ds =>
      paddedMin (fun (i : Fin cs.length) (j : Fin ds.length) => rbmRTrunc k (cs.get i) (ds.get j))
        (fun i => mass (cs.get i)) (fun j => mass (ds.get j))

/-- **Truncation is a genuine lower bound** at every depth, so progressive early exit
(`if trunc > threshold then far`) is sound for the repaired distance. -/
theorem rbmRTrunc_le : ∀ k t1 t2, rbmRTrunc k t1 t2 ≤ rbmR t1 t2
  | 0, t1, t2 => by rw [rbmRTrunc]; exact leafSum_lip t1 t2
  | _ + 1, .leaf v, .leaf w => by rw [rbmRTrunc, rbmR]
  | _ + 1, .leaf v, .node cs => by rw [rbmRTrunc, rbmR]
  | _ + 1, .node cs, .leaf v => by rw [rbmRTrunc, rbmR]
  | k + 1, .node cs, .node ds => by
      rw [rbmRTrunc, rbmR]
      exact paddedMin_mono _ _ _ _ fun i j => rbmRTrunc_le k (cs.get i) (ds.get j)

/-- Generic principle behind the fix: any cut-off value `b` with `b ≤ d` gives a sound
truncation; the mean-based cut-off fails exactly because `|ev₁ - ev₂| ≤ d` is false. -/
theorem progressive_exit_sound (k : ℕ) (t1 t2 : Tree) (θ : ℝ) (h : θ < rbmRTrunc k t1 t2) :
    θ < rbmR t1 t2 :=
  lt_of_lt_of_le h (rbmRTrunc_le k t1 t2)

end RBM
