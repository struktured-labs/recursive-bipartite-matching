import RBM.MatchingMore
import RBM.Repaired

/-!
# Definiteness of `rbmR` up to child permutation and zero-mass pruning

For `v ≠ 0`, `Leaf v` and `Node [Leaf v]` are already `2|v|` apart (`leaf_vs_singleton`), so
leaves and nodes never collapse. Only zero-mass structure is invisible.
The main theorem `rbmR_eq_zero_iff` says:
  `rbmR t₁ t₂ = 0 ↔ TreeIso (normalize t₁) (normalize t₂)`,
where `normalize` recursively drops zero-mass children and sends a zero-mass tree to
`Node []`. So `rbmR` is a **true metric** on unordered trees modulo zero-mass pruning.
-/

noncomputable section
open Finset

namespace RBM

mutual
/-- Recursively drop children of zero mass. -/
def pruneZero : Tree → Tree
  | .leaf v => .leaf v
  | .node cs => .node (pruneL cs)
def pruneL : List Tree → List Tree
  | [] => []
  | c :: cs => if mass c = 0 then pruneL cs else pruneZero c :: pruneL cs
end

/-- Canonical representative: zero-mass trees go to `Node []`. -/
def normalize (t : Tree) : Tree := if mass t = 0 then .node [] else pruneZero t

/-- Unordered tree isomorphism: children related by a bijection. -/
inductive TreeIso : Tree → Tree → Prop where
  | leaf (v : ℝ) : TreeIso (.leaf v) (.leaf v)
  | node {cs ds : List Tree} (e : Fin cs.length ≃ Fin ds.length)
      (h : ∀ i, TreeIso (cs.get i) (ds.get (e i))) : TreeIso (.node cs) (.node ds)

mutual
/-- Every child (recursively) has strictly positive mass. -/
def Pruned : Tree → Prop
  | .leaf _ => True
  | .node cs => PrunedL cs
def PrunedL : List Tree → Prop
  | [] => True
  | c :: cs => 0 < mass c ∧ Pruned c ∧ PrunedL cs
end

theorem leaf_vs_singleton (v : ℝ) : rbmR (.leaf v) (.node [.leaf v]) = 2 * |v| := by
  rw [rbmR]; simp [mass, massL]; ring

mutual
theorem mass_prune : ∀ t, mass (pruneZero t) = mass t
  | .leaf _ => rfl
  | .node cs => by simp only [pruneZero, mass]; exact massL_pruneL cs
theorem massL_pruneL : ∀ cs, massL (pruneL cs) = massL cs
  | [] => rfl
  | c :: cs => by
      simp only [pruneL]
      split_ifs with h
      · rw [massL_pruneL cs, massL, h, zero_add]
      · rw [massL, massL, mass_prune c, massL_pruneL cs]
end

mutual
theorem pruned_prune : ∀ t, Pruned (pruneZero t)
  | .leaf _ => trivial
  | .node cs => by simp only [pruneZero, Pruned]; exact prunedL_pruneL cs
theorem prunedL_pruneL : ∀ cs, PrunedL (pruneL cs)
  | [] => trivial
  | c :: cs => by
      simp only [pruneL]
      split_ifs with h
      · exact prunedL_pruneL cs
      · refine ⟨?_, pruned_prune c, prunedL_pruneL cs⟩
        rw [mass_prune]; exact lt_of_le_of_ne (mass_nonneg c) (Ne.symm h)
end

lemma prunedL_get : ∀ (cs : List Tree), PrunedL cs → ∀ i : Fin cs.length,
    0 < mass (cs.get i) ∧ Pruned (cs.get i)
  | c :: _, h, ⟨0, _⟩ => ⟨h.1, h.2.1⟩
  | _ :: cs, h, ⟨k + 1, hk⟩ => prunedL_get cs h.2.2 ⟨k, by simpa using hk⟩

/-! ## Pruning is invisible -/

lemma rbmR_cons_cons (c d : Tree) (cs ds : List Tree) :
    rbmR (.node (c :: cs)) (.node (d :: ds)) ≤ rbmR c d + rbmR (.node cs) (.node ds) := by
  have e1 : rbmR (.node (c :: cs)) (.node (d :: ds)) = paddedMin
      (fun (i : Fin (c :: cs).length) (j : Fin (d :: ds).length) => rbmR ((c :: cs).get i) ((d :: ds).get j))
      (fun i => mass ((c :: cs).get i)) (fun j => mass ((d :: ds).get j)) := by rw [rbmR]
  have e2 : rbmR (.node cs) (.node ds) = paddedMin
      (fun (i : Fin cs.length) (j : Fin ds.length) => rbmR (cs.get i) (ds.get j))
      (fun i => mass (cs.get i)) (fun j => mass (ds.get j)) := by rw [rbmR]
  rw [e1, e2]
  exact paddedMin_cons_le _ _ _

lemma rbmR_cons_left (c : Tree) (cs ds : List Tree) :
    rbmR (.node (c :: cs)) (.node ds) ≤ mass c + rbmR (.node cs) (.node ds) := by
  have e1 : rbmR (.node (c :: cs)) (.node ds) = paddedMin
      (fun (i : Fin (c :: cs).length) (j : Fin ds.length) => rbmR ((c :: cs).get i) (ds.get j))
      (fun i => mass ((c :: cs).get i)) (fun j => mass (ds.get j)) := by rw [rbmR]
  have e2 : rbmR (.node cs) (.node ds) = paddedMin
      (fun (i : Fin cs.length) (j : Fin ds.length) => rbmR (cs.get i) (ds.get j))
      (fun i => mass (cs.get i)) (fun j => mass (ds.get j)) := by rw [rbmR]
  rw [e1, e2]
  exact paddedMin_cons_row_le _ _ _ fun i j => rbmR_le_mass _ _

mutual
theorem rbmR_prune : ∀ t, rbmR t (pruneZero t) = 0
  | .leaf v => rbmR_self _
  | .node cs => by simp only [pruneZero]; exact rbmR_pruneL cs
theorem rbmR_pruneL : ∀ cs, rbmR (.node cs) (.node (pruneL cs)) = 0
  | [] => rbmR_self _
  | c :: cs => by
      refine le_antisymm ?_ (rbmR_nonneg _ _)
      simp only [pruneL]
      split_ifs with h
      · have := rbmR_cons_left c cs (pruneL cs)
        rw [h, rbmR_pruneL cs] at this; linarith
      · have := rbmR_cons_cons c (pruneZero c) cs (pruneL cs)
        rw [rbmR_prune c, rbmR_pruneL cs] at this; linarith
end

theorem rbmR_normalize (t : Tree) : rbmR t (normalize t) = 0 := by
  unfold normalize
  split_ifs with h
  · rw [rbmR_empty, h]
  · exact rbmR_prune t

lemma normalize_pruned (t : Tree) : Pruned (normalize t) := by
  unfold normalize; split_ifs
  · exact (trivial : PrunedL [])
  · exact pruned_prune t

lemma normalize_ne_leaf0 (t : Tree) : normalize t ≠ .leaf 0 := by
  unfold normalize; split_ifs with h
  · simp
  · cases t with
    | leaf v =>
        simp only [pruneZero]; intro e; injection e with e; subst e; simp [mass] at h
    | node cs => simp [pruneZero]

/-! ## Definiteness -/

/-- **Definiteness on pruned trees.** -/
theorem iso_of_rbmR_eq_zero : ∀ t1 t2, Pruned t1 → Pruned t2 → t1 ≠ .leaf 0 → t2 ≠ .leaf 0 →
    rbmR t1 t2 = 0 → TreeIso t1 t2
  | .leaf v, .leaf w, _, _, _, _, h => by
      rw [rbmR, abs_eq_zero, sub_eq_zero] at h; subst h; exact .leaf v
  | .leaf v, .node cs, _, _, h1, _, h => by
      rw [rbmR] at h
      have := mass_nonneg (.node cs)
      have hv : |v| = 0 := by linarith [abs_nonneg v]
      rw [abs_eq_zero] at hv; subst hv; exact absurd rfl h1
  | .node cs, .leaf v, _, _, _, h2, h => by
      rw [rbmR] at h
      have := mass_nonneg (.node cs)
      have hv : |v| = 0 := by linarith [abs_nonneg v]
      rw [abs_eq_zero] at hv; subst hv; exact absurd rfl h2
  | .node cs, .node ds, p1, p2, _, _, h => by
      rw [rbmR] at h
      have g1 := prunedL_get cs p1
      have g2 := prunedL_get ds p2
      obtain ⟨e, he⟩ := paddedMin_eq_zero_extract _ _ _ (fun i j => rbmR_nonneg _ _)
        (fun i => (g1 i).1) (fun j => (g2 j).1) h
      refine .node e fun i => iso_of_rbmR_eq_zero (cs.get i) (ds.get (e i))
        (g1 i).2 (g2 (e i)).2 ?_ ?_ (he i)
      · intro c; have := (g1 i).1; rw [c] at this; simp [mass] at this
      · intro c; have := (g2 (e i)).1; rw [c] at this; simp [mass] at this
termination_by t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  have := sizeOf_get_lt cs i
  have := sizeOf_get_lt ds (e i)
  omega

/-- Isomorphic trees are at distance 0. -/
theorem rbmR_eq_zero_of_iso {t1 t2 : Tree} (h : TreeIso t1 t2) : rbmR t1 t2 = 0 := by
  induction h with
  | leaf v => exact rbmR_self _
  | node e _ ih =>
      rw [rbmR]
      refine le_antisymm ((paddedMin_le_of_equiv _ _ _ e).trans (le_of_eq ?_))
        (paddedMin_nonneg _ _ _ (fun _ _ => rbmR_nonneg _ _) (fun _ => mass_nonneg _)
          (fun _ => mass_nonneg _))
      exact sum_eq_zero fun i _ => ih i

/-- **Main theorem: `rbmR` is a true metric on unordered trees modulo zero-mass pruning.** -/
theorem rbmR_eq_zero_iff (t1 t2 : Tree) :
    rbmR t1 t2 = 0 ↔ TreeIso (normalize t1) (normalize t2) := by
  have n1 := rbmR_normalize t1
  have n2 := rbmR_normalize t2
  constructor
  · intro h
    refine iso_of_rbmR_eq_zero _ _ (normalize_pruned t1) (normalize_pruned t2)
      (normalize_ne_leaf0 t1) (normalize_ne_leaf0 t2) (le_antisymm ?_ (rbmR_nonneg _ _))
    have a := rbmR_triangle (normalize t1) t1 (normalize t2)
    have b := rbmR_triangle t1 t2 (normalize t2)
    rw [rbmR_symm (normalize t1) t1, n1] at a
    rw [h, n2] at b
    linarith
  · intro h
    have z := rbmR_eq_zero_of_iso h
    refine le_antisymm ?_ (rbmR_nonneg _ _)
    have a := rbmR_triangle t1 (normalize t1) t2
    have b := rbmR_triangle (normalize t1) (normalize t2) t2
    rw [rbmR_symm (normalize t2) t2, n2] at b
    rw [n1] at a
    linarith

/-- Zero distance is an equivalence relation (so the quotient metric space exists). -/
theorem rbmR_zero_equivalence : Equivalence (fun t1 t2 => rbmR t1 t2 = 0) where
  refl t := rbmR_self t
  symm h := by rw [rbmR_symm]; exact h
  trans {x y z} h1 h2 := le_antisymm (by have := rbmR_triangle x y z; linarith) (rbmR_nonneg _ _)

end RBM
