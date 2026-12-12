import RBM.MatchingMore
import RBM.Repaired

/-!
# Game values are 1-Lipschitz in `rbmR`

A **Bellman value operator** assigns each depth a node kind:
* `chance` — sum of child values (chance probabilities folded into reach-weighted payoffs,
  i.e. leaves carry counterfactual values);
* `maxP` — the mover picks the best child **or an outside option worth 0**;
* `minP` — the opponent picks the worst child or the outside option 0.

Theorem `val_lip`: for every schedule `ops`, `|V T₁ - V T₂| ≤ rbmR T₁ T₂`, on arbitrary
trees (no same-shape assumption). The outside option and the reach-weighted (sum) form are
exactly what makes the value invariant under zero-mass pruning. Plain averaging is *not*
Lipschitz (`avg_not_lipschitz`).
-/

noncomputable section
open Finset

namespace RBM

inductive Kind where
  | chance
  | maxP
  | minP

def comb : Kind → ℝ → ℝ → ℝ
  | .chance, x, y => x + y
  | .maxP, x, y => max x y
  | .minP, x, y => min x y

mutual
/-- Bellman value; `ops d` is the kind of the nodes at depth `d`. -/
def val (ops : ℕ → Kind) : ℕ → Tree → ℝ
  | _, .leaf v => v
  | d, .node cs => valL ops d (ops d) cs
def valL (ops : ℕ → Kind) (d : ℕ) (k : Kind) : List Tree → ℝ
  | [] => 0
  | c :: cs => comb k (val ops (d + 1) c) (valL ops d k cs)
end

variable (ops : ℕ → Kind)

lemma comb_abs (k : Kind) (x y : ℝ) : |comb k x y| ≤ |x| + |y| := by
  cases k
  · exact abs_add_le x y
  · exact abs_max_le_max_abs_abs.trans (max_le (by linarith [abs_nonneg y]) (by linarith [abs_nonneg x]))
  · exact abs_min_le_max_abs_abs.trans (max_le (by linarith [abs_nonneg y]) (by linarith [abs_nonneg x]))

mutual
theorem val_abs_le : ∀ d t, |val ops d t| ≤ mass t
  | _, .leaf v => le_rfl
  | d, .node cs => by simp only [val, mass]; exact valL_abs_le d (ops d) cs
theorem valL_abs_le : ∀ d k cs, |valL ops d k cs| ≤ massL cs
  | _, _, [] => by simp [valL, massL]
  | d, k, c :: cs => by
      simp only [valL, massL]
      exact (comb_abs k _ _).trans (add_le_add (val_abs_le (d + 1) c) (valL_abs_le d k cs))
end

lemma valL_chance (d : ℕ) : ∀ cs : List Tree,
    valL ops d .chance cs = ∑ i : Fin cs.length, val ops (d + 1) (cs.get i)
  | [] => by simp [valL]
  | c :: cs => by
      rw [valL, comb, valL_chance d cs]
      exact (Fin.sum_univ_succ (fun i : Fin (cs.length + 1) => val ops (d + 1) ((c :: cs).get i))).symm

lemma valL_max_nonneg (d : ℕ) : ∀ cs, 0 ≤ valL ops d .maxP cs
  | [] => le_rfl
  | c :: cs => by rw [valL, comb]; exact le_max_of_le_right (valL_max_nonneg d cs)

lemma valL_max_ge (d : ℕ) : ∀ (cs : List Tree) (i : Fin cs.length),
    val ops (d + 1) (cs.get i) ≤ valL ops d .maxP cs
  | c :: cs, ⟨0, _⟩ => by rw [valL, comb]; exact le_max_left _ _
  | c :: cs, ⟨k + 1, hk⟩ => by
      rw [valL, comb]; exact le_max_of_le_right (valL_max_ge d cs ⟨k, by simpa using hk⟩)

lemma valL_max_le (d : ℕ) (C : ℝ) (hC : 0 ≤ C) : ∀ cs : List Tree,
    (∀ i : Fin cs.length, val ops (d + 1) (cs.get i) ≤ C) → valL ops d .maxP cs ≤ C
  | [], _ => hC
  | c :: cs, h => by
      rw [valL, comb]
      exact max_le (h ⟨0, by simp⟩) (valL_max_le d C hC cs fun i => h i.succ)

lemma valL_min_nonpos (d : ℕ) : ∀ cs, valL ops d .minP cs ≤ 0
  | [] => le_rfl
  | c :: cs => by rw [valL, comb]; exact min_le_of_right_le (valL_min_nonpos d cs)

lemma valL_min_le (d : ℕ) : ∀ (cs : List Tree) (i : Fin cs.length),
    valL ops d .minP cs ≤ val ops (d + 1) (cs.get i)
  | c :: cs, ⟨0, _⟩ => by rw [valL, comb]; exact min_le_left _ _
  | c :: cs, ⟨k + 1, hk⟩ => by
      rw [valL, comb]; exact min_le_of_right_le (valL_min_le d cs ⟨k, by simpa using hk⟩)

lemma valL_min_ge (d : ℕ) (C : ℝ) (hC : C ≤ 0) : ∀ cs : List Tree,
    (∀ i : Fin cs.length, C ≤ val ops (d + 1) (cs.get i)) → C ≤ valL ops d .minP cs
  | [], _ => hC
  | c :: cs, h => by
      rw [valL, comb]
      exact le_min (h ⟨0, by simp⟩) (valL_min_ge d C hC cs fun i => h i.succ)

/-- **Value Lipschitz theorem**: `|V(T₁) − V(T₂)| ≤ rbmR(T₁, T₂)` for all trees and every
chance/max/min schedule. -/
theorem val_lip : ∀ d t1 t2, |val ops d t1 - val ops d t2| ≤ rbmR t1 t2
  | _, .leaf v, .leaf w => by rw [rbmR]; rfl
  | d, .leaf v, .node cs => by
      rw [rbmR]
      have := val_abs_le ops d (.node cs)
      have h1 : |val ops d (.leaf v)| = |v| := rfl
      linarith [abs_sub (val ops d (.leaf v)) (val ops d (.node cs))]
  | d, .node cs, .leaf v => by
      rw [rbmR]
      have := val_abs_le ops d (.node cs)
      have h1 : |val ops d (.leaf v)| = |v| := rfl
      linarith [abs_sub (val ops d (.node cs)) (val ops d (.leaf v))]
  | d, .node cs, .node ds => by
      rw [rbmR]
      simp only [val]
      have IH : ∀ (i : Fin cs.length) (j : Fin ds.length),
          |val ops (d + 1) (cs.get i) - val ops (d + 1) (ds.get j)| ≤ rbmR (cs.get i) (ds.get j) :=
        fun i j => val_lip (d + 1) (cs.get i) (ds.get j)
      have A : ∀ i : Fin cs.length, |val ops (d + 1) (cs.get i)| ≤ mass (cs.get i) :=
        fun i => val_abs_le ops _ _
      have B : ∀ j : Fin ds.length, |val ops (d + 1) (ds.get j)| ≤ mass (ds.get j) :=
        fun j => val_abs_le ops _ _
      have hW : ∀ i j, 0 ≤ rbmR (cs.get i) (ds.get j) := fun _ _ => rbmR_nonneg _ _
      have ha : ∀ i : Fin cs.length, 0 ≤ mass (cs.get i) := fun _ => mass_nonneg _
      have hb : ∀ j : Fin ds.length, 0 ≤ mass (ds.get j) := fun _ => mass_nonneg _
      have hT := paddedMin_transpose (fun (i : Fin cs.length) (j : Fin ds.length) =>
        rbmR (cs.get i) (ds.get j)) (fun i => mass (cs.get i)) (fun j => mass (ds.get j))
      cases ops d with
      | chance =>
          rw [valL_chance, valL_chance]
          exact abs_sum_sub_le_paddedMin _ _ _ _ _ IH A B
      | maxP =>
          rw [abs_sub_le_iff]
          constructor
          · have := max_le_add_paddedMin _ _ _ hW ha hb _ _ _ _ IH A
              (fun C hC h => valL_max_le ops d C hC cs h) (valL_max_nonneg ops d ds)
              (valL_max_ge ops d ds)
            linarith
          · have := max_le_add_paddedMin _ _ _ (fun j i => hW i j) hb ha _ _ _ _
              (fun j i => by rw [abs_sub_comm]; exact IH i j) B
              (fun C hC h => valL_max_le ops d C hC ds h) (valL_max_nonneg ops d cs)
              (valL_max_ge ops d cs)
            rw [hT] at this
            linarith
      | minP =>
          rw [abs_sub_le_iff]
          constructor
          · have := max_le_add_paddedMin _ _ _ (fun j i => hW i j) hb ha
              (fun j => -val ops (d + 1) (ds.get j)) (fun i => -val ops (d + 1) (cs.get i))
              (-valL ops d .minP ds) (-valL ops d .minP cs)
              (fun j i => by rw [neg_sub_neg]; exact IH i j)
              (fun j => by rw [abs_neg]; exact B j)
              (fun C hC h => by
                have := valL_min_ge ops d (-C) (by linarith) ds fun j => by linarith [h j]
                linarith)
              (by linarith [valL_min_nonpos ops d cs])
              (fun i => by linarith [valL_min_le ops d cs i])
            rw [hT] at this
            linarith
          · have := max_le_add_paddedMin _ _ _ hW ha hb
              (fun i => -val ops (d + 1) (cs.get i)) (fun j => -val ops (d + 1) (ds.get j))
              (-valL ops d .minP cs) (-valL ops d .minP ds)
              (fun i j => by rw [neg_sub_neg, abs_sub_comm]; exact IH i j)
              (fun i => by rw [abs_neg]; exact A i)
              (fun C hC h => by
                have := valL_min_ge ops d (-C) (by linarith) cs fun i => by linarith [h i]
                linarith)
              (by linarith [valL_min_nonpos ops d ds])
              (fun j => by linarith [valL_min_le ops d ds j])
            linarith
termination_by d t1 t2 => sizeOf t1 + sizeOf t2
decreasing_by
  all_goals
    have := sizeOf_get_lt cs i
    have := sizeOf_get_lt ds j
    omega

/-- **Abstraction / merge value error.** If every state of a cluster is within `ε` of the
representative `R` (e.g. the cluster has `rbmR`-radius `ε`), then using `V(R)` for every
member misvalues each state by at most `ε`. -/
theorem abstraction_value_error (R : Tree) (cluster : List Tree) (ε : ℝ)
    (h : ∀ T ∈ cluster, rbmR R T ≤ ε) (d : ℕ) :
    ∀ T ∈ cluster, |val ops d R - val ops d T| ≤ ε :=
  fun T hT => (val_lip ops d R T).trans (h T hT)

/-- Merging two states at distance `ε` and valuing both by either one: error ≤ `ε`;
valuing by any representative at the midpoint (distance ≤ ε/2 to both): error ≤ `ε/2`. -/
theorem merge_value_error (T1 T2 R : Tree) (ε : ℝ) (h1 : rbmR R T1 ≤ ε / 2)
    (h2 : rbmR R T2 ≤ ε / 2) (d : ℕ) :
    |val ops d R - val ops d T1| ≤ ε / 2 ∧ |val ops d R - val ops d T2| ≤ ε / 2 :=
  ⟨(val_lip ops d R T1).trans h1, (val_lip ops d R T2).trans h2⟩

/-- The value respects the zero-distance quotient: `rbmR T₁ T₂ = 0 ⇒ V T₁ = V T₂`. -/
theorem val_eq_of_rbmR_zero (d : ℕ) (T1 T2 : Tree) (h : rbmR T1 T2 = 0) :
    val ops d T1 = val ops d T2 := by
  have := val_lip ops d T1 T2
  rw [h] at this
  exact sub_eq_zero.mp (abs_nonpos_iff.mp this)

/-- **Plain averaging is not Lipschitz in `rbmR`**: a zero-valued extra branch is free for
`rbmR` but halves the average. -/
theorem avg_not_lipschitz :
    rbmR (.node [.leaf 1]) (.node [.leaf 1, .leaf 0]) = 0 ∧
    (Tree.node [.leaf 1]).ev = 1 ∧ (Tree.node [.leaf 1, .leaf 0]).ev = 1 / 2 := by
  refine ⟨rbmR_not_definite.2, ?_, ?_⟩
  · simp [Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]
  · simp [Tree.ev, Tree.leafSum, Tree.leafSumL, Tree.leafCount, Tree.leafCountL]

end RBM
